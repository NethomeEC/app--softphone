#!/usr/bin/env bash
# Compila OpenSSL, Opus y pjproject (estáticos) para Android.
#
#   scripts/build-deps-android.sh [abi...]     # por defecto: arm64-v8a armeabi-v7a x86_64 x86
#
# Resultado: third_party/build/android-<abi>/{include,lib}
# Requiere: Android NDK (versión en versions.env), CMake, make, perl.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/scripts/versions.env"

NDK="${ANDROID_NDK_ROOT:-$HOME/Library/Android/sdk/ndk/$ANDROID_NDK_VERSION}"
[[ -d "$NDK" ]] || { echo "NDK no encontrado en $NDK (define ANDROID_NDK_ROOT)" >&2; exit 1; }
case "$(uname -s)" in
  Darwin) HOST_TAG=darwin-x86_64 ;;   # el NDK usa este nombre también en Apple Silicon
  Linux)  HOST_TAG=linux-x86_64 ;;
  *) echo "host no soportado" >&2; exit 1 ;;
esac
TOOLCHAIN="$NDK/toolchains/llvm/prebuilt/$HOST_TAG"
JOBS="$(getconf _NPROCESSORS_ONLN)"

"$ROOT/scripts/fetch-pjproject.sh"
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
  rm -rf "$WORK" && mkdir -p "$WORK" "$PREFIX"
  echo "==> Android $ABI -> $PREFIX"

  # --- OpenSSL ---
  (
    mkdir -p "$WORK/openssl" && cd "$WORK/openssl"
    export ANDROID_NDK_ROOT="$NDK" PATH="$TOOLCHAIN/bin:$PATH"
    "$ROOT/third_party/src/openssl/Configure" "$OSSL_TARGET" "-D__ANDROID_API__=$ANDROID_MIN_API" \
      no-shared no-tests no-apps no-docs no-ui-console no-engine \
      --prefix="$PREFIX" --libdir=lib >/dev/null
    make -j"$JOBS" build_libs >/dev/null
    make install_dev >/dev/null
  )

  # --- Opus ---
  cmake -S "$ROOT/third_party/src/opus" -B "$WORK/opus" -G "Unix Makefiles" \
    -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$ABI" -DANDROID_PLATFORM="android-$ANDROID_MIN_API" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
    -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF -DBUILD_SHARED_LIBS=OFF >/dev/null
  cmake --build "$WORK/opus" -j"$JOBS" >/dev/null
  cmake --install "$WORK/opus" >/dev/null

  # --- pjproject (copia del árbol: su build no admite compilar fuera del árbol) ---
  rsync -a --exclude .git "$ROOT/third_party/pjproject/" "$WORK/pjproject/"
  cp "$ROOT/scripts/config_site.h" "$WORK/pjproject/pjlib/include/pj/config_site.h"
  (
    cd "$WORK/pjproject"
    export ANDROID_NDK_ROOT="$NDK" APP_PLATFORM="android-$ANDROID_MIN_API" TARGET_ABI="$ABI"
    ./configure-android --use-ndk-cflags \
      --prefix="$PREFIX" --with-ssl="$PREFIX" --with-opus="$PREFIX" \
      --disable-video --disable-sdl --disable-ffmpeg --disable-v4l2 \
      --disable-openh264 --disable-libyuv --disable-libwebrtc --disable-android-mediacodec \
      >"$WORK/pjproject-configure.log"
    # TLS y Opus son obligatorios: abortar si pjproject no los detectó.
    grep -q "SSL support enabled" "$WORK/pjproject-configure.log" || { echo "pjproject sin TLS para $ABI" >&2; exit 1; }
    grep -q "OPUS support enabled" "$WORK/pjproject-configure.log" || { echo "pjproject sin Opus para $ABI" >&2; exit 1; }
    make dep >/dev/null
    make -j"$JOBS" lib >/dev/null 2>"$WORK/pjproject-make.log" || { tail -30 "$WORK/pjproject-make.log"; exit 1; }
    make install >/dev/null
  )

  rm -rf "$WORK"
  echo "    ok: $(ls "$PREFIX/lib" | wc -l | tr -d ' ') librerías"
done
