#!/usr/bin/env bash
# Compila pjproject (estático) para macOS en third_party/build/macos-<arch>.
# Requiere: Xcode, Homebrew openssl@3 y opus.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="${ARCH:-$(uname -m)}"   # arm64 | x86_64
SRC="$ROOT/third_party/pjproject"
PREFIX="$ROOT/third_party/build/macos-$ARCH"
OPENSSL="$(brew --prefix openssl@3)"
OPUS="$(brew --prefix opus)"

"$ROOT/scripts/fetch-pjproject.sh"
cp "$ROOT/scripts/config_site.h" "$SRC/pjlib/include/pj/config_site.h"

cd "$SRC"
export CFLAGS="-arch $ARCH -mmacosx-version-min=12.0 -O2 -fPIC"
export LDFLAGS="-arch $ARCH"
./configure \
  --prefix="$PREFIX" \
  --host="$ARCH-apple-darwin" \
  --with-ssl="$OPENSSL" \
  --with-opus="$OPUS" \
  --disable-video --disable-sdl --disable-ffmpeg --disable-v4l2 \
  --disable-openh264 --disable-libyuv --disable-libwebrtc \
  --disable-resample-dll --disable-shared
make dep
make -j"$(sysctl -n hw.ncpu)"
make install

# Copiamos OpenSSL y Opus estáticos junto a pjproject para enlazar todo estático desde Rust.
cp "$OPENSSL/lib/libssl.a" "$OPENSSL/lib/libcrypto.a" "$OPUS/lib/libopus.a" "$PREFIX/lib/"
echo "pjproject instalado en $PREFIX"
