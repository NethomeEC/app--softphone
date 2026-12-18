#!/usr/bin/env bash
# Build completo de macOS: dependencias nativas (si faltan), tests del núcleo, app universal
# (arm64 + x86_64) en release y .dmg. Es lo que ejecuta el CI (.github/workflows/macos.yml) y sirve
# igual en un Mac con Xcode, Rust (targets aarch64/x86_64-apple-darwin), Flutter y CocoaPods.
#
#   scripts/build-macos.sh [carpeta de salida]     # por defecto: app/build/dist/macos
#
# Firma con Developer ID si MACOS_SIGN_IDENTITY ("Developer ID Application: …") y DEVELOPMENT_TEAM están
# definidos y la identidad está en el llavero; si no, el .dmg sale sin firmar ("-unsigned": Gatekeeper lo
# bloquea; sólo para probar). Notariza si además están NOTARY_KEY_PATH (clave .p8 de la API de App Store
# Connect), NOTARY_KEY_ID y NOTARY_ISSUER_ID.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/app/build/dist/macos}"
export LANG="${LANG:-en_US.UTF-8}" LC_ALL="${LC_ALL:-en_US.UTF-8}" # CocoaPods falla sin locale UTF-8

for dest in macos-arm64 macos-x86_64; do
  [[ -f "$ROOT/third_party/build/$dest/lib/libbaresip.a" ]] || { "$ROOT/scripts/build-deps-macos.sh"; break; }
done

echo "==> Núcleo Rust"
(cd "$ROOT/core" && cargo test --workspace --quiet)

VERSION="$(sed -nE 's/^version: *([^+ ]+).*/\1/p' "$ROOT/app/pubspec.yaml")"
SIGNING="$ROOT/app/macos/Runner/Configs/Signing.local.xcconfig"
signed=""
if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  : "${DEVELOPMENT_TEAM:?falta DEVELOPMENT_TEAM para firmar}"
  # La firma de equipo entra por el xcconfig local opcional (ver Signing.local.xcconfig.example): se
  # guarda el que haya y se restaura al terminar.
  if [[ -e "$SIGNING" ]]; then cp -p "$SIGNING" "$SIGNING.bak"; fi
  trap 'if [[ -e "$SIGNING.bak" ]]; then mv "$SIGNING.bak" "$SIGNING"; else rm -f "$SIGNING"; fi' EXIT
  cat > "$SIGNING" <<EOF
CODE_SIGN_STYLE = Manual
CODE_SIGN_IDENTITY = $MACOS_SIGN_IDENTITY
DEVELOPMENT_TEAM = $DEVELOPMENT_TEAM
PROVISIONING_PROFILE_SPECIFIER =
ENABLE_HARDENED_RUNTIME = YES
OTHER_CODE_SIGN_FLAGS = --timestamp
EOF
  signed=1
fi

echo "==> App Flutter (release, universal)"
cd "$ROOT/app"
flutter build macos --release
APP="$ROOT/app/build/macos/Build/Products/Release/LibreVoice.app"
lipo -archs "$APP/Contents/MacOS/LibreVoice"
codesign --verify --deep --strict "$APP"
codesign -dv "$APP" 2>&1 | grep -E "^(Authority|TeamIdentifier|Signature)=" || true

echo "==> .dmg"
if [[ -n "$signed" ]]; then NAME="LibreVoice-$VERSION.dmg"; else NAME="LibreVoice-$VERSION-unsigned.dmg"; fi
mkdir -p "$OUT"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$OUT/$NAME"
hdiutil create -volname "LibreVoice" -srcfolder "$STAGE" -ov -format UDZO "$OUT/$NAME" >/dev/null
rm -rf "$STAGE"

if [[ -n "$signed" ]]; then
  codesign --sign "$MACOS_SIGN_IDENTITY" --timestamp "$OUT/$NAME"
  if [[ -n "${NOTARY_KEY_PATH:-}" && -n "${NOTARY_KEY_ID:-}" && -n "${NOTARY_ISSUER_ID:-}" ]]; then
    echo "==> Notarización"
    xcrun notarytool submit "$OUT/$NAME" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" \
      --issuer "$NOTARY_ISSUER_ID" --wait
    xcrun stapler staple "$OUT/$NAME"
    spctl --assess --type open --context context:primary-signature --verbose "$OUT/$NAME"
  else
    echo "aviso: firmado pero sin notarizar (faltan NOTARY_KEY_PATH, NOTARY_KEY_ID o NOTARY_ISSUER_ID)" >&2
  fi
fi
echo "ok: $OUT/$NAME"
