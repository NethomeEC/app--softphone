#!/usr/bin/env bash
# Compila OpenSSL, Opus, libre y baresip (estáticos) para Linux, en la arquitectura del host.
# Flutter no compila Linux de forma cruzada: cada arquitectura se compila en su máquina (CI: ubuntu-22.04 y
# ubuntu-22.04-arm, ver .github/workflows/linux.yml).
#
#   scripts/build-deps-linux.sh
#
# Resultado: third_party/build/linux-<x86_64|arm64>/{include,lib}
# Necesita (Debian/Ubuntu): build-essential cmake pkg-config perl libpulse-dev. No instalar libssl-dev ni
# libopus-dev: se enlazan las versiones fijadas en versions.env.
source "$(dirname "$0")/lib-deps.sh"
"$ROOT/scripts/fetch-sources.sh"

case "$(uname -m)" in
  x86_64)        DEST=linux-x86_64; OSSL_TARGET=linux-x86_64 ;;
  aarch64|arm64) DEST=linux-arm64;  OSSL_TARGET=linux-aarch64 ;;
  *) echo "arquitectura no soportada: $(uname -m)" >&2; exit 1 ;;
esac
PREFIX="$ROOT/third_party/build/$DEST"
WORK="$ROOT/third_party/work/$DEST"
rm -rf "$WORK" "$PREFIX" && mkdir -p "$WORK" "$PREFIX"
echo "==> $DEST -> $PREFIX"
CMAKE_ARGS=()
# El módulo pulse necesita libpulse del sistema (se enlaza dinámicamente: está en todas las distros).
EXTRA_PKG_CONFIG_LIBDIR="$(pkg-config --variable pc_path pkg-config)"
pkg-config --exists libpulse || { echo "falta libpulse-dev" >&2; exit 1; }

build_openssl "$OSSL_TARGET"
build_opus
build_re
# pulse: PulseAudio o PipeWire (pipewire-pulse); lista y selecciona dispositivos.
build_baresip pulse

rm -rf "$WORK"
echo "    ok: $(ls "$PREFIX/lib"/*.a | xargs -n1 basename | tr '\n' ' ')"
