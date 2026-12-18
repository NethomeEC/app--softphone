#!/usr/bin/env bash
# Compila OpenSSL, Opus, libre y baresip (estáticos) para Windows con MSVC, en la arquitectura del host.
# Se ejecuta en Git Bash con el entorno de Visual Studio cargado (vcvars; en el CI, ilammy/msvc-dev-cmd).
#
#   scripts/build-deps-windows.sh
#
# Resultado: third_party/build/windows-<x86_64|arm64>/{include,lib}
# Necesita: Visual Studio 2022 (C++), CMake y Ninja (vienen con Visual Studio), Perl nativo (Strawberry,
# para OpenSSL) y Python 3.
source "$(dirname "$0")/lib-deps.sh"
"$ROOT/scripts/fetch-sources.sh"

command -v cl >/dev/null || { echo "falta cl.exe: carga el entorno de Visual Studio (vcvars)" >&2; exit 1; }
# Git Bash trae su propio link.exe (coreutils) en /usr/bin: el de MSVC está junto a cl.exe.
PATH="$(dirname "$(command -v cl)"):$PATH"

case "${VSCMD_ARG_TGT_ARCH:-x64}" in
  x64)   DEST=windows-x86_64; OSSL_TARGET=VC-WIN64A ;;
  arm64) DEST=windows-arm64;  OSSL_TARGET=VC-WIN64-ARM ;;
  *) echo "arquitectura no soportada: $VSCMD_ARG_TGT_ARCH" >&2; exit 1 ;;
esac
PREFIX="$ROOT/third_party/build/$DEST"
WORK="$ROOT/third_party/work/$DEST"
rm -rf "$WORK" "$PREFIX" && mkdir -p "$WORK" "$PREFIX"
echo "==> $DEST -> $PREFIX"

export OSSL_WINDOWS=1
OSSL_PERL="${OSSL_PERL:-$(command -v C:/Strawberry/perl/bin/perl.exe || command -v perl)}"
PYTHON="${PYTHON:-$(command -v python3 || command -v python)}"
CMAKE_GENERATOR_NAME=Ninja
# Mismo runtime de C que Rust en MSVC (/MD).
CMAKE_ARGS=(-DCMAKE_C_COMPILER=cl -DCMAKE_CXX_COMPILER=cl -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL)

# no-asm: sin NASM; el coste de rendimiento no importa para SIP/TLS de una sola cuenta.
build_openssl "$OSSL_TARGET" no-asm
build_opus
build_re
# wasapi: audio de Windows; lista y selecciona dispositivos.
build_baresip wasapi

rm -rf "$WORK"
echo "    ok: $(ls "$PREFIX/lib"/*.lib | xargs -n1 basename | tr '\n' ' ')"
