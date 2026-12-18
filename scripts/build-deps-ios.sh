#!/usr/bin/env bash
# Compila OpenSSL, Opus y pjproject (estáticos) para iOS / iPadOS.
#
#   scripts/build-deps-ios.sh [destino...]   # por defecto: ios-arm64 iossim-arm64 iossim-x86_64
#     ios-arm64       iPhone/iPad reales
#     iossim-arm64    simulador en Mac Apple Silicon
#     iossim-x86_64   simulador en Mac Intel
#
# Resultado: third_party/build/<destino>/{include,lib}
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/scripts/versions.env"
JOBS="$(sysctl -n hw.ncpu)"
DEVELOPER="$(xcode-select -p)"

"$ROOT/scripts/fetch-pjproject.sh"
"$ROOT/scripts/fetch-sources.sh"

DESTS=("$@")
[[ ${#DESTS[@]} -gt 0 ]] || DESTS=(ios-arm64 iossim-arm64 iossim-x86_64)

for DEST in "${DESTS[@]}"; do
  case "$DEST" in
    ios-arm64)
      SDK=iphoneos; ARCH=arm64; OSSL_TARGET=ios64-xcrun
      MINFLAG="-miphoneos-version-min=$IOS_MIN_VERSION"; PLATFORM=iPhoneOS ;;
    iossim-arm64)
      SDK=iphonesimulator; ARCH=arm64; OSSL_TARGET=iossimulator-arm64-xcrun
      MINFLAG="-mios-simulator-version-min=$IOS_MIN_VERSION"; PLATFORM=iPhoneSimulator ;;
    iossim-x86_64)
      SDK=iphonesimulator; ARCH=x86_64; OSSL_TARGET=iossimulator-xcrun
      # iossimulator-xcrun no fija arquitectura: sin -arch compila para la del host (arm64).
      OSSL_EXTRA="no-asm"; OSSL_CFLAGS="-arch x86_64"
      MINFLAG="-mios-simulator-version-min=$IOS_MIN_VERSION"; PLATFORM=iPhoneSimulator ;;
    *) echo "destino desconocido: $DEST" >&2; exit 1 ;;
  esac
  OSSL_EXTRA="${OSSL_EXTRA:-}"; OSSL_CFLAGS="${OSSL_CFLAGS:-}"
  SDKPATH="$(xcrun --sdk "$SDK" --show-sdk-path)"
  PREFIX="$ROOT/third_party/build/$DEST"
  WORK="$ROOT/third_party/work/$DEST"
  rm -rf "$WORK" && mkdir -p "$WORK" "$PREFIX"
  echo "==> $DEST -> $PREFIX"

  # --- OpenSSL ---
  (
    mkdir -p "$WORK/openssl" && cd "$WORK/openssl"
    # shellcheck disable=SC2086
    CFLAGS="$OSSL_CFLAGS" "$ROOT/third_party/src/openssl/Configure" "$OSSL_TARGET" "$MINFLAG" $OSSL_EXTRA \
      no-shared no-tests no-apps no-docs no-ui-console no-engine \
      --prefix="$PREFIX" --libdir=lib >/dev/null
    make -j"$JOBS" build_libs >/dev/null 2>&1
    make install_dev >/dev/null
  )

  # --- Opus ---
  cmake -S "$ROOT/third_party/src/opus" -B "$WORK/opus" -G "Unix Makefiles" \
    -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$SDK" -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_MIN_VERSION" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
    -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF -DBUILD_SHARED_LIBS=OFF >/dev/null
  cmake --build "$WORK/opus" -j"$JOBS" >/dev/null
  cmake --install "$WORK/opus" >/dev/null

  # --- pjproject ---
  rsync -a --exclude .git "$ROOT/third_party/pjproject/" "$WORK/pjproject/"
  cp "$ROOT/scripts/config_site.h" "$WORK/pjproject/pjlib/include/pj/config_site.h"
  (
    cd "$WORK/pjproject"
    export DEVPATH="$DEVELOPER/Platforms/$PLATFORM.platform/Developer"
    export IPHONESDK="$SDKPATH" ARCH="-arch $ARCH" MIN_IOS="$MINFLAG"
    export CFLAGS="-O2" LDFLAGS=""
    ./configure-iphone \
      --prefix="$PREFIX" --with-ssl="$PREFIX" --with-opus="$PREFIX" \
      --disable-video --disable-sdl --disable-ffmpeg --disable-v4l2 \
      --disable-openh264 --disable-libyuv --disable-libwebrtc \
      >"$WORK/pjproject-configure.log" 2>&1 || { tail -30 "$WORK/pjproject-configure.log"; exit 1; }
    # TLS y Opus son obligatorios: abortar si pjproject no los detectó.
    grep -q "SSL support enabled" "$WORK/pjproject-configure.log" || { echo "pjproject sin TLS para $DEST" >&2; exit 1; }
    grep -q "OPUS support enabled" "$WORK/pjproject-configure.log" || { echo "pjproject sin Opus para $DEST" >&2; exit 1; }
    make dep >/dev/null 2>&1
    make -j"$JOBS" lib >/dev/null 2>"$WORK/pjproject-make.log" || { tail -30 "$WORK/pjproject-make.log"; exit 1; }
    make install >/dev/null
  )

  rm -rf "$WORK"
  unset OSSL_EXTRA OSSL_CFLAGS
  echo "    ok: $(ls "$PREFIX/lib" | wc -l | tr -d ' ') librerías"
done
