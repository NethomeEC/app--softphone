#!/usr/bin/env bash
# Prueba de regresión contra un registrar SIP local sobre TLS (sin PBX real):
#  1. la cuenta se registra (401 -> 200) y la app responde 200 a los OPTIONS;
#  2. una llamada entrante suena (180) y al rechazarla se responde 486.
#
#   scripts/test-registration.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
PORT=5071
trap 'kill "${SRV:-0}" 2>/dev/null || true; rm -rf "$TMP"' EXIT

openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" 2>/dev/null
python3 -I "$ROOT/scripts/testing/fake_registrar.py" "$TMP/cert.pem" "$TMP/key.pem" "$PORT" --invite \
  > "$TMP/srv.log" 2>&1 &
SRV=$!
disown "$SRV"
sleep 1

(cd "$ROOT/core" && cargo build -q -p softphone-cli)
# La llamada de prueba llega 3 s después del registro; se rechaza a los 7 s.
(sleep 7; printf 'reject\n'; sleep 2; printf 'quit\n') | SOFTPHONE_SECRET=test \
  "$ROOT/core/target/debug/softphone-cli" --host localhost --port "$PORT" --transport tls \
  --srtp off --ext 207 --ca-file "$TMP/cert.pem" --log-level 2 > "$TMP/cli.log" 2>&1 || true

ok=1
check() { grep -q "$2" "$3" || { echo "FALLO: $1"; ok=0; }; }
check "no se registró" "registro: Registered" "$TMP/cli.log"
check "OPTIONS sin 200" "OPTIONS-REPLY 200" "$TMP/srv.log"
check "la llamada entrante no llegó a la app" "llamada 1: Incoming" "$TMP/cli.log"
check "sin 180 Ringing" "INVITE-REPLY 180" "$TMP/srv.log"
check "el rechazo no respondió 486" "INVITE-REPLY 486" "$TMP/srv.log"
if [[ $ok == 1 ]]; then
  echo "OK: registro TLS, OPTIONS y llamada entrante"
else
  cat "$TMP/cli.log" "$TMP/srv.log"
  exit 1
fi
