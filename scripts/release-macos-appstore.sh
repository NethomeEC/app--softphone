#!/usr/bin/env bash
# Build de la Mac App Store: archiva la app (universal arm64 + x86_64), comprueba lo que revisa Apple y exporta el .pkg
# firmado para App Store Connect. Ver docs/adr/0002-desktop-distribution.md.
#
#   scripts/release-macos-appstore.sh [--build-number N] [--archive-only] [--allow-provisioning] [--upload]
#
#   --build-number N       CFBundleVersion (debe crecer en cada subida). Por defecto, el de pubspec.yaml.
#   --archive-only         sólo archiva y comprueba (firma de desarrollo; no necesita perfiles de distribución).
#   --allow-provisioning   deja que Xcode cree/descargue certificados y perfiles del equipo en la cuenta de Apple
#                          (-allowProvisioningUpdates). Hace falta la primera vez que se exporta.
#   --upload               sube el build a App Store Connect en vez de dejar el .pkg en disco. Pide confirmación
#                          (o CONFIRM_UPLOAD=1). Publicar siempre con confirmación explícita.
#
# Requisitos: Xcode con la cuenta del equipo (Xcode › Settings › Accounts) y las dependencias nativas de macOS
# (scripts/build-deps-macos.sh). Salida: app/build/macos/appstore/.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/app"
TEAM="${APPLE_TEAM_ID:-3CUPB28TD8}"
OUT="$APP_DIR/build/macos/appstore"
ARCHIVE="$OUT/LibreVoice.xcarchive"
BUILD_NUMBER=""
ARCHIVE_ONLY=0
PROVISIONING=()
UPLOAD=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build-number) BUILD_NUMBER="${2:?falta el número}"; shift 2 ;;
    --archive-only) ARCHIVE_ONLY=1; shift ;;
    --allow-provisioning) PROVISIONING=(-allowProvisioningUpdates); shift ;;
    --upload) UPLOAD=1; shift ;;
    *) echo "opción desconocida: $1" >&2; exit 2 ;;
  esac
done

export PATH="/opt/homebrew/opt/rustup/bin:$HOME/.cargo/bin:$PATH"
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

VERSION_LINE="$(grep -E '^version:' "$APP_DIR/pubspec.yaml" | awk '{print $2}')"
BUILD_NAME="${VERSION_LINE%%+*}"
BUILD_NUMBER="${BUILD_NUMBER:-${VERSION_LINE##*+}}"
[[ $BUILD_NUMBER =~ ^[0-9]+$ ]] || { echo "build number no válido: $BUILD_NUMBER" >&2; exit 2; }
echo "==> LibreVoice $BUILD_NAME ($BUILD_NUMBER), equipo $TEAM"

rm -rf "$OUT"
mkdir -p "$OUT"
cd "$APP_DIR"

# Genera Flutter-Generated.xcconfig (versión), instala pods y compila Dart/Rust en modo release.
flutter build macos --release --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"

# El archivo se firma con el certificado de desarrollo del equipo (sin perfil); la exportación lo vuelve a firmar
# para la tienda. Así archivar no toca la cuenta de Apple.
xcodebuild archive \
  -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Development" DEVELOPMENT_TEAM="$TEAM" \
  PROVISIONING_PROFILE_SPECIFIER= \
  | tee "$OUT/archive.log" | grep -E '^(\*\*|error:|warning: .*(sign|entitle|profile))' || true
[[ -d "$ARCHIVE" ]] || { echo "falló el archivado: ver $OUT/archive.log" >&2; exit 1; }

# --- Comprobaciones (lo que App Review y el validador rechazan) ---
APP="$ARCHIVE/Products/Applications/LibreVoice.app"
FAIL=0
fail() { echo "  ✗ $*"; FAIL=1; }
ok() { echo "  ✓ $*"; }
warn() { echo "  ! $*"; }
echo "==> Comprobaciones de $APP"

ARCHS="$(lipo -archs "$APP/Contents/MacOS/LibreVoice")"
[[ $ARCHS == *arm64* && $ARCHS == *x86_64* ]] && ok "binario universal ($ARCHS)" || fail "binario no universal: $ARCHS"
while IFS= read -r -d '' bin; do
  a="$(lipo -archs "$bin" 2>/dev/null || true)"
  [[ -z $a || ($a == *arm64* && $a == *x86_64*) ]] || fail "$(basename "$bin") no es universal: $a"
done < <(find "$APP/Contents/Frameworks" -type f -perm +111 -print0)

PLIST="$APP/Contents/Info.plist"
pl() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST" 2>/dev/null || true; }
[[ "$(pl CFBundleIdentifier)" == ec.nethome.librevoice ]] && ok "bundle id" || fail "bundle id: $(pl CFBundleIdentifier)"
[[ "$(pl CFBundleShortVersionString)" == "$BUILD_NAME" && "$(pl CFBundleVersion)" == "$BUILD_NUMBER" ]] \
  && ok "versión $BUILD_NAME ($BUILD_NUMBER)" || fail "versión: $(pl CFBundleShortVersionString) ($(pl CFBundleVersion))"
[[ -n "$(pl LSApplicationCategoryType)" ]] && ok "categoría $(pl LSApplicationCategoryType)" || fail "falta LSApplicationCategoryType"
for k in NSMicrophoneUsageDescription NSContactsUsageDescription; do
  [[ -n "$(pl $k)" ]] || fail "falta $k"
done
for l in es en pt fr de it; do
  [[ -f "$APP/Contents/Resources/$l.lproj/InfoPlist.strings" ]] || fail "falta $l.lproj/InfoPlist.strings"
done
ok "textos de permisos (6 idiomas)"
[[ -f "$APP/Contents/Resources/PrivacyInfo.xcprivacy" ]] && ok "PrivacyInfo.xcprivacy" || fail "falta PrivacyInfo.xcprivacy"
[[ -f "$APP/Contents/Resources/Assets.car" ]] || fail "falta el catálogo de iconos"

ENT="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert xml1 -o - - 2>/dev/null || true)"
has_ent() { grep -A1 "<key>$1</key>" <<<"$ENT" | grep -q '<true/>'; }
has_ent com.apple.security.app-sandbox && ok "App Sandbox" || fail "sin App Sandbox"
has_ent com.apple.security.cs.allow-jit && fail "entitlement de depuración allow-jit en Release" || true
for e in network.client network.server device.audio-input personal-information.addressbook files.user-selected.read-only; do
  has_ent "com.apple.security.$e" || fail "falta el entitlement $e"
done
ok "entitlements de Release"

ICON_SUM="$(md5 -q "$APP_DIR/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png")"
[[ $ICON_SUM == c9becc9105f8cabce934d20c7bfb6aac ]] && warn "el icono es todavía el de Flutter (App Review lo rechaza)"

/usr/libexec/PlistBuddy -c "Print :ITSAppUsesNonExemptEncryption" "$PLIST" >/dev/null 2>&1 \
  || warn "sin ITSAppUsesNonExemptEncryption: App Store Connect preguntará por el cifrado en cada build"

[[ $FAIL == 0 ]] || { echo "Hay errores: no se exporta." >&2; exit 1; }
[[ $ARCHIVE_ONLY == 1 ]] && { echo "==> Archivo listo: $ARCHIVE"; exit 0; }

# --- Exportación / subida ---
OPTS="$OUT/ExportOptions.plist"
cp "$APP_DIR/macos/Release/ExportOptions-AppStore.plist" "$OPTS"
/usr/libexec/PlistBuddy -c "Set :teamID $TEAM" "$OPTS"
if [[ $UPLOAD == 1 ]]; then
  if [[ ${CONFIRM_UPLOAD:-0} != 1 ]]; then
    read -r -p "Se subirá LibreVoice $BUILD_NAME ($BUILD_NUMBER) a App Store Connect. Escribe SUBIR para continuar: " a
    [[ $a == SUBIR ]] || { echo "Cancelado."; exit 1; }
  fi
  /usr/libexec/PlistBuddy -c "Set :destination upload" "$OPTS"
fi

xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/export" -exportOptionsPlist "$OPTS" \
  "${PROVISIONING[@]}" | tee "$OUT/export.log" | grep -E '^(\*\*|error:)' || true
grep -q 'EXPORT SUCCEEDED' "$OUT/export.log" || { echo "falló la exportación: ver $OUT/export.log" >&2; exit 1; }

if [[ $UPLOAD == 1 ]]; then
  echo "==> Subido. Procesado y envío a revisión en App Store Connect."
else
  PKG="$(ls "$OUT/export/"*.pkg)"
  # El .pkg exportado no debe llevar get-task-allow (firma de distribución).
  X="$OUT/pkg-check"
  pkgutil --expand-full "$PKG" "$X" >/dev/null
  EAPP="$(find "$X" -name LibreVoice.app -maxdepth 3 -type d | head -1)"
  codesign -d --entitlements - --xml "$EAPP" 2>/dev/null | grep -q get-task-allow \
    && { echo "  ✗ el .pkg exportado lleva get-task-allow" >&2; exit 1; }
  rm -rf "$X"
  echo "==> Paquete listo: $PKG"
  echo "    Validar sin publicar: xcrun altool --validate-app -f \"$PKG\" -t macos ... o Transporter."
fi
