#!/usr/bin/env bash
# Compila OpenSSL, Opus, libre y baresip (estáticos) para Android.
#
#   scripts/build-deps-android.sh [abi...]     # por defecto: arm64-v8a armeabi-v7a x86_64 x86
#
# Resultado: third_party/build/android-<abi>/{include,lib}
# Requiere: Android NDK (versión en versions.env), CMake, make, perl.
source "$(dirname "$0")/lib-deps.sh"

NDK="${ANDROID_NDK_ROOT:-$HOME/Library/Android/sdk/ndk/$ANDROID_NDK_VERSION}"
[[ -d "$NDK" ]] || { echo "NDK no encontrado en $NDK (define ANDROID_NDK_ROOT)" >&2; exit 1; }
case "$(uname -s)" in
  Darwin) HOST_TAG=darwin-x86_64 ;;   # el NDK usa este nombre también en Apple Silicon
  Linux)  HOST_TAG=linux-x86_64 ;;
  *) echo "host no soportado" >&2; exit 1 ;;
esac
TOOLCHAIN="$NDK/toolchains/llvm/prebuilt/$HOST_TAG"
"$ROOT/scripts/fetch-sources.sh"

ABIS=("$@")
[[ ${#ABIS[@]} -gt 0 ]] || ABIS=(arm64-v8a armeabi-v7a x86_64 x86)

for ABI in "${ABIS[@]}"; do
  case "$ABI" in
    arm64-v8a)   OSSL_TARGET=android-arm64 ;;
    armeabi-v7a) OSSL_TARGET=android-arm ;;
    x86_64)      OSSL_TARGET=android-x86_64 ;;
    x86)         OSSL_TARGET=android-x86 ;;
    *) echo "ABI desconocida: $ABI" >&2; exit 1 ;;
  esac
  PREFIX="$ROOT/third_party/build/android-$ABI"
  WORK="$ROOT/third_party/work/android-$ABI"
  rm -rf "$WORK" "$PREFIX" && mkdir -p "$WORK" "$PREFIX"
  echo "==> Android $ABI -> $PREFIX"
  CMAKE_ARGS=(-DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake"
    -DANDROID_ABI="$ABI" -DANDROID_PLATFORM="android-$ANDROID_MIN_API")

  ANDROID_NDK_ROOT="$NDK" PATH="$TOOLCHAIN/bin:$PATH" \
    build_openssl "$OSSL_TARGET" "-D__ANDROID_API__=$ANDROID_MIN_API"
  build_opus
  build_re
  # aaudio: API 28+, preset de voz (cancelación de eco del sistema).
  build_baresip aaudio

  rm -rf "$WORK"
  echo "    ok: $(ls "$PREFIX/lib"/*.a | xargs -n1 basename | tr '\n' ' ')"
done
