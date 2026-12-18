#!/usr/bin/env bash
# Prueba de la transferencia ciega (REFER) contra el registrar local sobre TLS:
#  1. se contesta una llamada entrante;
#  2. transferir a "404" falla (NOTIFY 404) y la llamada sigue;
#  3. transferir a "1003" sale bien (NOTIFY 200) y la llamada termina.
#
#   scripts/test-transfer.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
PORT=5072
trap 'kill "${SRV:-0}" 2>/dev/null || true; rm -rf "$TMP"' EXIT

openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" 2>/dev/null
python3 -I "$ROOT/scripts/testing/fake_registrar.py" "$TMP/cert.pem" "$TMP/key.pem" "$PORT" \
  --invite --bye-after 30 > "$TMP/srv.log" 2>&1 &
SRV=$!
disown "$SRV"
sleep 1

(cd "$ROOT/core" && cargo build -q -p softphone-cli)
# La llamada llega 3 s después del registro.
(sleep 6; printf 'answer\n'; sleep 2; printf 'transfer 404\n'; sleep 2; printf 'transfer 1003\n'
 sleep 3; printf 'quit\n') | SOFTPHONE_SECRET=test \
  "$ROOT/core/target/debug/softphone-cli" --host localhost --port "$PORT" --transport tls \
  --srtp off --ext 207 --ca-file "$TMP/cert.pem" --log-level 2 > "$TMP/cli.log" 2>&1 || true

ok=1
check() { grep -q "$2" "$3" || { echo "FALLO: $1"; ok=0; }; }
check "no se contestó" "INVITE-REPLY 200" "$TMP/srv.log"
check "no se envió el REFER a 404" "REFER-TO sip:404@localhost" "$TMP/srv.log"
check "el fallo de la transferencia no llegó" "transferencia fallida (1): 404" "$TMP/cli.log"
check "no se envió el REFER a 1003" "REFER-TO sip:1003@localhost" "$TMP/srv.log"
check "la llamada no terminó tras transferir" "llamada 1: Disconnected" "$TMP/cli.log"
if [[ $ok == 1 ]]; then
  echo "OK: transferencia ciega (fallida y correcta)"
else
  cat "$TMP/cli.log" "$TMP/srv.log"
  exit 1
fi
