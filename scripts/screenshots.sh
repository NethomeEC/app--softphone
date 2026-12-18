#!/usr/bin/env bash
# Capturas de todas las pantallas con datos de ejemplo, contra el registrar local (sin PBX real).
# Sirven para revisar el diseño y para las fichas de las tiendas.
#
#   scripts/screenshots.sh <dispositivo> [carpeta]
#     dispositivo: id de Android (emulator-5554) o "macos".
#     carpeta: por defecto app/build/screenshots/<dispositivo>.
#
# Android: idioma de la app con LOCALE (es-ES por defecto; Android 13+). macOS: el del sistema; la ventana se captura por su id
# (sólo la de la app de prueba, nunca otras ventanas).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:?uso: scripts/screenshots.sh <dispositivo> [carpeta]}"
OUT="${2:-$ROOT/app/build/screenshots/$DEVICE}"
PORT=5074
LOCALE="${LOCALE:-es-ES}"
TMP="$(mktemp -d)"
mkdir -p "$OUT"
cleanup() {
  kill "${SRV:-0}" "${WATCH:-0}" 2>/dev/null || true
  [[ $DEVICE != macos ]] && adb -s "$DEVICE" reverse --remove tcp:$PORT >/dev/null 2>&1 || true
  rm -rf "$TMP"
}
trap cleanup EXIT

openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" 2>/dev/null
# La llamada entrante llega cuando ya se han capturado las demás pantallas.
python3 -I "$ROOT/scripts/testing/fake_registrar.py" "$TMP/cert.pem" "$TMP/key.pem" "$PORT" \
  --invite --invite-after 45 --bye-after 120 --invite-user 207 > "$TMP/srv.log" 2>&1 &
SRV=$!
disown "$SRV"

if [[ $DEVICE != macos ]]; then
  adb -s "$DEVICE" reverse tcp:$PORT tcp:$PORT >/dev/null
  # Permisos concedidos en cuanto flutter instala la app (no hay quien pulse "Permitir").
  (
    for _ in $(seq 1 600); do
      if adb -s "$DEVICE" shell pm path ec.nethome.librevoice >/dev/null 2>&1; then
        for p in POST_NOTIFICATIONS RECORD_AUDIO; do
          adb -s "$DEVICE" shell pm grant ec.nethome.librevoice android.permission.$p 2>/dev/null || true
        done
        # Idioma por app: la app lo aplica en caliente aunque ya haya arrancado.
        adb -s "$DEVICE" shell cmd locale set-app-locales ec.nethome.librevoice \
          --locales "$LOCALE" 2>/dev/null || true
        break
      fi
      sleep 0.5
    done
  ) &
  WATCH=$!
  disown "$WATCH"
fi

# Ventana de la app de prueba: la de LibreVoice del proceso más reciente.
mac_window() {
  swift -e 'import CoreGraphics
let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
let w = l.filter { ($0["kCGWindowOwnerName"] as? String) == "LibreVoice" && ($0["kCGWindowLayer"] as? Int) == 0 }
  .max { ($0["kCGWindowOwnerPID"] as! Int) < ($1["kCGWindowOwnerPID"] as! Int) }
if let w { print(w["kCGWindowNumber"]!) }' 2>/dev/null
}

capture() {
  local file="$OUT/$1.png"
  if [[ $DEVICE == macos ]]; then
    local wid
    wid="$(mac_window)"
    [[ -n $wid ]] && screencapture -x -o -l "$wid" "$file"
  else
    adb -s "$DEVICE" exec-out screencap -p > "$file"
  fi
  echo "captura: $file"
}

cd "$ROOT/app"
flutter test integration_test/screenshots_test.dart -d "$DEVICE" \
  --dart-define=FAKE_PBX_CA="$(base64 < "$TMP/cert.pem" | tr -d '\n')" \
  --dart-define=FAKE_PBX_PORT=$PORT 2>&1 | while IFS= read -r line; do
  echo "$line" >> "$TMP/test.log"
  if [[ $line =~ LIBREVOICE-SHOT\ ([a-z0-9-]+) ]]; then
    capture "${BASH_REMATCH[1]}"
  fi
done

if grep -q "All tests passed" "$TMP/test.log"; then
  echo "OK: capturas en $OUT"
else
  cp "$TMP/test.log" "$OUT/test.log"
  grep -E "Expected|Actual|Error|error|══" "$TMP/test.log" | head -30
  echo "log completo: $OUT/test.log"
  exit 1
fi
