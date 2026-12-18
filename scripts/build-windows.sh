#!/usr/bin/env bash
# Build completo de Windows en la arquitectura del host: dependencias nativas (si faltan), tests del núcleo,
# app Flutter en release y un .zip portable. Es lo que ejecuta el CI (.github/workflows/windows.yml).
# Git Bash con el entorno de Visual Studio cargado (ver build-deps-windows.sh), Rust y Flutter.
#
#   scripts/build-windows.sh [carpeta de salida]     # por defecto: app/build/dist/windows
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if command -v cygpath >/dev/null 2>&1; then ROOT="$(cygpath -m "$ROOT")"; fi
OUT="${1:-$ROOT/app/build/dist/windows}"
case "${VSCMD_ARG_TGT_ARCH:-x64}" in
  x64)   DEST=windows-x86_64; ARCH=x64 ;;
  arm64) DEST=windows-arm64;  ARCH=arm64 ;;
esac

command -v cl >/dev/null || { echo "falta cl.exe: carga el entorno de Visual Studio (vcvars)" >&2; exit 1; }
# Git Bash trae su propio link.exe (coreutils) en /usr/bin: Rust y CMake deben usar el de MSVC, junto a cl.exe.
export PATH="$(dirname "$(command -v cl)"):$PATH"

[[ -f "$ROOT/third_party/build/$DEST/lib/baresip.lib" ]] || "$ROOT/scripts/build-deps-windows.sh"

echo "==> Núcleo Rust"
(cd "$ROOT/core" && cargo test --workspace --quiet)

echo "==> App Flutter (release)"
cd "$ROOT/app"
flutter build windows --release

VERSION="$(sed -nE 's/^version: *([^+ ]+).*/\1/p' "$ROOT/app/pubspec.yaml")"
RELEASE="$ROOT/app/build/windows/$ARCH/runner/Release"
[[ -f "$RELEASE/librevoice.exe" ]] || { echo "no se generó librevoice.exe en $RELEASE" >&2; ls "$RELEASE" >&2; exit 1; }

echo "==> .zip"
mkdir -p "$OUT"
NAME="LibreVoice-$VERSION-windows-$ARCH.zip"
rm -f "$OUT/$NAME"
STAGE="$(mktemp -d)"
cp -R "$RELEASE" "$STAGE/LibreVoice"
(cd "$STAGE" && powershell -NoProfile -Command "Compress-Archive -Path LibreVoice -DestinationPath '$(cygpath -w "$OUT/$NAME" 2>/dev/null || echo "$OUT/$NAME")'")
rm -rf "$STAGE"
echo "ok: $OUT/$NAME"
