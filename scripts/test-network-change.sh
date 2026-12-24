#!/usr/bin/env bash
# Prueba de regresión: tras un cambio de red sin reiniciar la app, las llamadas siguen entrando.
# El motor arranca con una dirección local que ya no sirve (scripts/testing/fake_network.c):
#  1. se registra, pero la entrante falla (500): así se veía el fallo;
#  2. al volver la dirección de verdad, el motor lo nota solo, se registra de nuevo y la entrante
#     suena (180).
# En macOS y Linux; no cambia la red del equipo. Necesita una red con IPv4.
#
#   scripts/test-network-change.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
PORT="${PORT:-5073}"
trap 'kill "${SRV:-0}" 2>/dev/null || true; rm -rf "$TMP"' EXIT

openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" 2>/dev/null
if [[ "$(uname)" == Darwin ]]; then
  LIB="$TMP/fake.dylib" VAR=DYLD_INSERT_LIBRARIES
  cc -dynamiclib -o "$LIB" "$ROOT/scripts/testing/fake_network.c"
else
  LIB="$TMP/fake.so" VAR=LD_PRELOAD
  cc -shared -fPIC -o "$LIB" "$ROOT/scripts/testing/fake_network.c" -ldl
fi
(cd "$ROOT/core" && cargo build -q -p softphone-cli)
python3 -I "$ROOT/scripts/testing/fake_registrar.py" "$TMP/cert.pem" "$TMP/key.pem" "$PORT" --invite \
  --invite-after 1 > "$TMP/srv.log" 2>&1 &
SRV=$!
disown "$SRV"
sleep 1

touch "$TMP/otra-red"
(sleep 2.5; rm "$TMP/otra-red"; sleep 11; printf 'quit\n') | (
  export SOFTPHONE_SECRET=test FAKE_NETWORK_FILE="$TMP/otra-red" "$VAR=$LIB"
  exec "$ROOT/core/target/debug/softphone-cli" --host localhost --port "$PORT" --transport tls \
    --srtp off --ext 207 --ca-file "$TMP/cert.pem" --log-level 3
) > "$TMP/cli.log" 2>&1 || true

ok=1
check() { grep -q "$2" "$TMP/srv.log" || { echo "FALLO: $1"; ok=0; }; }
check "con la dirección vieja, la entrante no falló: la prueba no reproduce el cambio" "INVITE-REPLY 500"
check "tras el cambio de red, la entrante no sonó" "INVITE-REPLY 180"
if [[ $ok == 1 ]]; then echo "OK: las llamadas entran tras un cambio de red"; else
  grep -E "REPLY|REGISTER" "$TMP/srv.log" || true; tail -15 "$TMP/cli.log"; exit 1; fi
