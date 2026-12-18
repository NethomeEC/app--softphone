#!/usr/bin/env bash
# Compila OpenSSL, Opus, libre y baresip (estáticos) para macOS.
#
#   scripts/build-deps-macos.sh [destino...]   # por defecto: macos-arm64 macos-x86_64
#
# Resultado: third_party/build/<destino>/{include,lib}
# Mínimo: MACOS_MIN_VERSION (versions.env); necesario para publicar fuera de esta máquina.
source "$(dirname "$0")/lib-deps.sh"
"$ROOT/scripts/fetch-sources.sh"

DESTS=("$@")
[[ ${#DESTS[@]} -gt 0 ]] || DESTS=(macos-arm64 macos-x86_64)

for DEST in "${DESTS[@]}"; do
  case "$DEST" in
    macos-arm64)  ARCH=arm64;  OSSL_TARGET=darwin64-arm64-cc ;;
    macos-x86_64) ARCH=x86_64; OSSL_TARGET=darwin64-x86_64-cc ;;
    *) echo "destino desconocido: $DEST" >&2; exit 1 ;;
  esac
  PREFIX="$ROOT/third_party/build/$DEST"
  WORK="$ROOT/third_party/work/$DEST"
  rm -rf "$WORK" "$PREFIX" && mkdir -p "$WORK" "$PREFIX"
  echo "==> $DEST -> $PREFIX"
  CMAKE_ARGS=(-DCMAKE_OSX_ARCHITECTURES="$ARCH" -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN_VERSION")

  build_openssl "$OSSL_TARGET" "-mmacosx-version-min=$MACOS_MIN_VERSION"
  build_opus
  build_re
  # coreaudio: lista y selecciona dispositivos de entrada/salida.
  build_baresip coreaudio

  rm -rf "$WORK"
  echo "    ok: $(ls "$PREFIX/lib"/*.a | xargs -n1 basename | tr '\n' ' ')"
done
