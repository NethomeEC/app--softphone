#!/usr/bin/env bash
# Prueba de regresión: al encenderse, el motor ya acepta cuentas, y reiniciarlo no se queda
# esperando. Usa la biblioteca real desde `flutter test`: sin ventana, cuentas ni red.
# En macOS y Linux.
#
#   scripts/test-engine-start.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${CARGO_TARGET_DIR:-$ROOT/app/rust/target}"
(cd "$ROOT/app/rust" && cargo build -q)
if [[ "$(uname)" == Darwin ]]; then EXT=dylib; else EXT=so; fi
cd "$ROOT/app"
SOFTPHONE_LIB="$TARGET/debug/libsoftphone_ffi.$EXT" flutter test test/engine_start_test.dart
