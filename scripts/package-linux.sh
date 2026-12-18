#!/usr/bin/env bash
# Empaqueta el bundle de `flutter build linux --release` como .deb y .rpm (arquitectura del host).
#
#   scripts/package-linux.sh [carpeta de salida]     # por defecto: app/build/dist/linux
#
# Instala en /opt/librevoice, con /usr/bin/librevoice, entrada de escritorio, iconos y metainfo de AppStream.
# Dependencias: las calcula dpkg-shlibdeps (deb) y rpmbuild (rpm, por soname: válido en Fedora y openSUSE).
# Necesita (Debian/Ubuntu): dpkg-dev rpm.
# PACKAGE_MAINTAINER: campo Maintainer/Packager, "Nombre <correo>" (falta definir el correo público de contacto).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/app"
OUT="${1:-$APP_DIR/build/dist/linux}"
APP_ID=ec.nethome.librevoice
MAINTAINER="${PACKAGE_MAINTAINER:-Telecomunicaciones Nethome Cia. Ltda.}"
URL=https://github.com/NethomeEC/app--softphone

case "$(uname -m)" in
  x86_64)        FLUTTER_ARCH=x64;   DEB_ARCH=amd64; RPM_ARCH=x86_64 ;;
  aarch64|arm64) FLUTTER_ARCH=arm64; DEB_ARCH=arm64; RPM_ARCH=aarch64 ;;
  *) echo "arquitectura no soportada: $(uname -m)" >&2; exit 1 ;;
esac
BUNDLE="$APP_DIR/build/linux/$FLUTTER_ARCH/release/bundle"
[[ -x "$BUNDLE/librevoice" ]] || { echo "no hay bundle en $BUNDLE: flutter build linux --release" >&2; exit 1; }

VERSION_LINE="$(grep -E '^version:' "$APP_DIR/pubspec.yaml" | awk '{print $2}')"
VERSION="${VERSION_LINE%%+*}"
RELEASE="${VERSION_LINE##*+}"
SUMMARY="Free SIP softphone without ads or tracking"
DESCRIPTION="Standard SIP client for any PBX or VoIP provider (UDP, TCP, TLS, SRTP, Opus).
It only talks to the SIP server you configure: no ads, no analytics, no accounts."

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

# --- Árbol de instalación común ---
STAGE="$TMP/root"
mkdir -p "$STAGE/opt/librevoice" "$STAGE/usr/bin" "$STAGE/usr/share/applications" "$STAGE/usr/share/metainfo" \
  "$STAGE/usr/share/doc/librevoice"
cp -a "$BUNDLE/." "$STAGE/opt/librevoice/"
ln -s /opt/librevoice/librevoice "$STAGE/usr/bin/librevoice"
install -m644 "$APP_DIR/linux/packaging/$APP_ID.desktop" "$STAGE/usr/share/applications/"
install -m644 "$APP_DIR/linux/packaging/$APP_ID.metainfo.xml" "$STAGE/usr/share/metainfo/"
install -m644 "$ROOT/LICENSE" "$STAGE/usr/share/doc/librevoice/copyright"
# Iconos: los mismos PNG que el de macOS (un único diseño para todas las plataformas).
ICONS="$APP_DIR/macos/Runner/Assets.xcassets/AppIcon.appiconset"
for s in 16 32 64 128 256 512; do
  d="$STAGE/usr/share/icons/hicolor/${s}x${s}/apps"
  mkdir -p "$d" && install -m644 "$ICONS/app_icon_$s.png" "$d/$APP_ID.png"
done
find "$STAGE" -type d -exec chmod 755 {} +

# --- .deb ---
DEB="$TMP/deb"
cp -a "$STAGE" "$DEB"
mkdir -p "$DEB/DEBIAN" "$TMP/shlibs/debian"
# dpkg-shlibdeps necesita un debian/control; las librerías propias del bundle no son de ningún paquete.
printf 'Source: librevoice\n\nPackage: librevoice\nArchitecture: any\n' > "$TMP/shlibs/debian/control"
mapfile -t ELF < <(find "$DEB/opt/librevoice" -type f \( -name '*.so' -o -name librevoice \))
DEPENDS="$(cd "$TMP/shlibs" && dpkg-shlibdeps -O --ignore-missing-info -l"$DEB/opt/librevoice/lib" "${ELF[@]}" 2>/dev/null \
  | sed -n 's/^shlibs:Depends=//p')"
[[ -n $DEPENDS ]] || { echo "dpkg-shlibdeps no devolvió dependencias" >&2; exit 1; }
cat > "$DEB/DEBIAN/control" <<CTRL
Package: librevoice
Version: $VERSION-$RELEASE
Architecture: $DEB_ARCH
Maintainer: $MAINTAINER
Installed-Size: $(du -sk "$DEB" | cut -f1)
Depends: $DEPENDS
Recommends: zenity | kdialog
Suggests: gnome-keyring | kwalletmanager
Section: comm
Priority: optional
Homepage: $URL
Description: $SUMMARY
$(sed 's/^/ /' <<<"$DESCRIPTION")
CTRL
DEB_FILE="$OUT/librevoice_${VERSION}-${RELEASE}_${DEB_ARCH}.deb"
dpkg-deb --root-owner-group -Zxz --build "$DEB" "$DEB_FILE" >/dev/null
echo "==> $DEB_FILE"

# --- .rpm ---
RPM_TOP="$TMP/rpm"
mkdir -p "$RPM_TOP"/{SPECS,RPMS,BUILD,BUILDROOT}
cat > "$RPM_TOP/SPECS/librevoice.spec" <<SPEC
# Binarios ya compilados por Flutter: sin strip ni paquete de depuración (libapp.so es el AOT de Dart).
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
# Las librerías del bundle son privadas: ni se anuncian ni se piden al sistema.
%global __provides_exclude_from ^/opt/librevoice/.*\$
%global __requires_exclude ^lib(flutter_linux_gtk|app|softphone_ffi|[a-z0-9_]+_plugin)\\\\.so.*\$

Name:      librevoice
Version:   $VERSION
Release:   $RELEASE
Summary:   $SUMMARY
License:   MPL-2.0
URL:       $URL
Packager:  $MAINTAINER
Recommends: zenity

%description
$DESCRIPTION

%install
cp -a "$STAGE/." %{buildroot}/

%files
%license /usr/share/doc/librevoice/copyright
/opt/librevoice
/usr/bin/librevoice
/usr/share/applications/$APP_ID.desktop
/usr/share/metainfo/$APP_ID.metainfo.xml
/usr/share/icons/hicolor/*/apps/$APP_ID.png
SPEC
rpmbuild -bb --quiet --target "$RPM_ARCH" --define "_topdir $RPM_TOP" "$RPM_TOP/SPECS/librevoice.spec"
RPM_FILE="$OUT/librevoice-${VERSION}-${RELEASE}.${RPM_ARCH}.rpm"
mv "$RPM_TOP/RPMS/$RPM_ARCH/"*.rpm "$RPM_FILE"
echo "==> $RPM_FILE"

# Resumen de dependencias para revisar en el log.
echo "deb Depends: $DEPENDS"
echo "rpm Requires: $(rpm -qp --requires "$RPM_FILE" 2>/dev/null | grep -v '^rpmlib' | tr '\n' ' ')"
