#!/usr/bin/env bash
# Prueba en Android (emulador o dispositivo conectado): registro TLS con una CA importada,
# llamada entrante vista por Telecom (ConnectionService) con notificación, y rechazo.
#
#   scripts/test-android-incoming.sh [id-dispositivo] [reject|answer]
#     reject (por defecto): suena y se rechaza.
#     answer: se contesta, se cambia al altavoz y la centralita cuelga.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-emulator-5554}"
MODE="${2:-reject}"
PORT=5073
TMP="$(mktemp -d)"
ADB=(adb -s "$DEVICE")
trap 'kill "${SRV:-0}" "${WATCH:-0}" 2>/dev/null || true; "${ADB[@]}" reverse --remove tcp:$PORT >/dev/null 2>&1 || true; cp "$TMP"/*.txt "$ROOT/app/build/" 2>/dev/null; rm -rf "$TMP"' EXIT

openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" 2>/dev/null
python3 -I "$ROOT/scripts/testing/fake_registrar.py" "$TMP/cert.pem" "$TMP/key.pem" "$PORT" --invite \
  > "$TMP/srv.log" 2>&1 &
SRV=$!
disown "$SRV"
"${ADB[@]}" reverse tcp:$PORT tcp:$PORT >/dev/null

# Concede notificaciones y micrófono en cuanto flutter instala la app (no hay quien pulse
# "Permitir" en el emulador) y, mientras suena, guarda el estado de Telecom y notificaciones.
(
  granted=0
  for _ in $(seq 1 600); do
    if [[ $granted == 0 ]] && "${ADB[@]}" shell pm path ec.nethome.librevoice >/dev/null 2>&1; then
      "${ADB[@]}" shell pm grant ec.nethome.librevoice android.permission.POST_NOTIFICATIONS 2>/dev/null || true
      "${ADB[@]}" shell pm grant ec.nethome.librevoice android.permission.RECORD_AUDIO 2>/dev/null || true
      granted=1
    fi
    if grep -q "LIBREVOICE-RINGING" "$TMP/test.log" 2>/dev/null; then
      "${ADB[@]}" shell dumpsys telecom > "$TMP/telecom.txt" 2>/dev/null
      "${ADB[@]}" shell dumpsys notification --noredact > "$TMP/notif.txt" 2>/dev/null
      sleep 2
      "${ADB[@]}" exec-out screencap -p > "$ROOT/app/build/screenshot-android-incoming.png" 2>/dev/null || true
      break
    fi
    sleep 0.5
  done
) &
WATCH=$!
disown "$WATCH"

cd "$ROOT/app"
flutter test integration_test/incoming_call_test.dart -d "$DEVICE" \
  --dart-define=FAKE_PBX_CA="$(base64 < "$TMP/cert.pem" | tr -d '\n')" \
  --dart-define=FAKE_PBX_PORT=$PORT --dart-define=FAKE_PBX_ANSWER=$([[ $MODE == answer ]] && echo true || echo false) 2>&1 | tee "$TMP/test.log" | grep -E "All tests|Some tests|Expected|Actual" || true
sleep 1

ok=1
check() { grep -q "$2" "$3" 2>/dev/null || { echo "FALLO: $1"; ok=0; }; }
check "test de integración" "All tests passed" "$TMP/test.log"
check "sin 180 Ringing" "INVITE-REPLY 180" "$TMP/srv.log"
if [[ $MODE == answer ]]; then
  check "no contestó (200)" "INVITE-REPLY 200" "$TMP/srv.log"
  check "no se cambió al altavoz" "LIBREVOICE-SPEAKER" "$TMP/test.log"
  check "el BYE remoto no se respondió" "BYE-REPLY 200" "$TMP/srv.log"
else
  check "el rechazo no respondió 486" "INVITE-REPLY 486" "$TMP/srv.log"
fi
check "Telecom no registró la llamada" "ec.nethome.librevoice" "$TMP/telecom.txt"
grep -q "NotificationRecord.*pkg=ec.nethome.librevoice.*incoming_calls\|NotificationRecord(.*ec.nethome.librevoice" "$TMP/notif.txt" \
  && grep -A12 "NotificationRecord.*ec.nethome.librevoice" "$TMP/notif.txt" | grep -q "incoming_calls" \
  || { echo "FALLO: sin notificación de llamada entrante"; ok=0; }
if [[ $ok == 1 ]]; then echo "OK ($MODE): llamada entrante en Android (Telecom + notificación)"; grep -h "LIBREVOICE-ROUTES" "$TMP/test.log" || true; else
  grep -E "\[sip\] \[[123]\]|ERROR|dns|DNS" "$TMP/test.log" | head -40; tail -20 "$TMP/test.log"; cat "$TMP/srv.log"; exit 1; fi
