#!/usr/bin/env bash
# Build completo de Linux en la arquitectura del host: dependencias nativas (si faltan), tests del núcleo,
# app Flutter en release y paquetes .deb/.rpm. Es lo que ejecuta el CI (.github/workflows/linux.yml) y sirve
# igual en una máquina o VM con Ubuntu 22.04.
#
#   scripts/build-linux.sh [carpeta de salida]     # por defecto: app/build/dist/linux
#
# Paquetes (Ubuntu 22.04): build-essential clang cmake ninja-build pkg-config perl libgtk-3-dev liblzma-dev
#   libstdc++-12-dev libpulse-dev libsecret-1-dev dpkg-dev rpm, más Rust (rustup) y Flutter (FLUTTER_VERSION).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
case "$(uname -m)" in
  x86_64) DEST=linux-x86_64 ;;
  aarch64|arm64) DEST=linux-arm64 ;;
  *) echo "arquitectura no soportada: $(uname -m)" >&2; exit 1 ;;
esac

[[ -f "$ROOT/third_party/build/$DEST/lib/libbaresip.a" ]] || "$ROOT/scripts/build-deps-linux.sh"

echo "==> Núcleo Rust"
(cd "$ROOT/core" && cargo test --workspace --quiet)

echo "==> App Flutter (release)"
cd "$ROOT/app"
flutter build linux --release

echo "==> Paquetes"
"$ROOT/scripts/package-linux.sh" "${1:-$ROOT/app/build/dist/linux}"
