#!/usr/bin/env bash
# Compila OpenSSL, Opus, libre y baresip (estáticos) para iOS / iPadOS.
#
#   scripts/build-deps-ios.sh [destino...]   # por defecto: ios-arm64 iossim-arm64 iossim-x86_64
#     ios-arm64       iPhone/iPad reales
#     iossim-arm64    simulador en Mac Apple Silicon
#     iossim-x86_64   simulador en Mac Intel (cargokit lo compila siempre)
#
# Resultado: third_party/build/<destino>/{include,lib}
source "$(dirname "$0")/lib-deps.sh"
"$ROOT/scripts/fetch-sources.sh"

DESTS=("$@")
[[ ${#DESTS[@]} -gt 0 ]] || DESTS=(ios-arm64 iossim-arm64 iossim-x86_64)

for DEST in "${DESTS[@]}"; do
  OSSL_EXTRA=(); OSSL_CFLAGS=""
  case "$DEST" in
    ios-arm64)
      SDK=iphoneos; ARCH=arm64; OSSL_TARGET=ios64-xcrun
      MINFLAG="-miphoneos-version-min=$IOS_MIN_VERSION" ;;
    iossim-arm64)
      SDK=iphonesimulator; ARCH=arm64; OSSL_TARGET=iossimulator-arm64-xcrun
      MINFLAG="-mios-simulator-version-min=$IOS_MIN_VERSION" ;;
    iossim-x86_64)
      SDK=iphonesimulator; ARCH=x86_64; OSSL_TARGET=iossimulator-xcrun
      # iossimulator-xcrun no fija arquitectura: sin -arch compila para la del host (arm64).
      OSSL_EXTRA=(no-asm); OSSL_CFLAGS="-arch x86_64"
      MINFLAG="-mios-simulator-version-min=$IOS_MIN_VERSION" ;;
    *) echo "destino desconocido: $DEST" >&2; exit 1 ;;
  esac
  PREFIX="$ROOT/third_party/build/$DEST"
  WORK="$ROOT/third_party/work/$DEST"
  rm -rf "$WORK" "$PREFIX" && mkdir -p "$WORK" "$PREFIX"
  echo "==> $DEST -> $PREFIX"
  CMAKE_ARGS=(-DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$SDK" -DCMAKE_OSX_ARCHITECTURES="$ARCH"
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_MIN_VERSION")

  build_openssl "$OSSL_TARGET" "$MINFLAG" ${OSSL_EXTRA[@]+"${OSSL_EXTRA[@]}"}
  build_opus
  build_re
  # audiounit: VoiceProcessingIO (cancelación de eco del sistema).
  build_baresip audiounit

  rm -rf "$WORK"
  echo "    ok: $(ls "$PREFIX/lib"/*.a | xargs -n1 basename | tr '\n' ' ')"
done
