# ADR 0002 — Distribución de la app de escritorio

- Estado: **Aceptada** (2026-12-18)
- Ámbito: macOS, Windows y Linux. En móvil la distribución es App Store y Google Play.

## Contexto

LibreVoice se publica en App Store y Google Play para móvil. En escritorio hay que decidir por dónde llega la app,
cómo se actualiza y qué mantenemos nosotros, respetando las reglas del proyecto:

- Sin servicios propios ni de terceros: la app sólo habla con el servidor SIP (y STUN) que configura el usuario.
- MPL-2.0: el código es público, así que debe haber una fuente oficial de binarios verificables.
- Equipo pequeño: cada canal de distribución es mantenimiento (firma, claves, servidores, pruebas por distro).

Opciones consideradas:

1. Sólo binarios descargables (GitHub Releases).
2. Repositorios propios apt/dnf (servidor de Nethome, claves GPG, metadatos por distro).
3. Tiendas de cada plataforma como canal principal y GitHub Releases como fuente oficial.

## Decisión

**Opción 3.**

| Plataforma | Canal principal | En GitHub Releases |
|---|---|---|
| macOS | **Mac App Store** | `.dmg` firmado (Developer ID) y notarizado; Homebrew cask |
| Windows | **Microsoft Store** (MSIX) | MSIX/instalador firmado; manifiesto de winget |
| Linux | **Flathub** | `.deb`, `.rpm`, AppImage (x86_64 y arm64) |

- **Sin repositorios apt/dnf propios.** Si hay demanda, usar el openSUSE Build Service (aloja repos para varias
  distros sin servidor nuestro).
- **Actualizaciones:** las hacen las tiendas y Flathub. Las descargas directas no traen actualizador automático: comprobar
  versiones contra GitHub en cada arranque sería contactar con un tercero. Si se añade, será opcional y desactivado por
  defecto.
- **Un único artefacto por versión:** el CI construye al etiquetar `vX.Y.Z`; las tiendas y Releases reciben el mismo
  build. Releases incluye sumas SHA-256 y atestación de procedencia.

Orden: Mac App Store → `.dmg` notarizado → CI de Windows + Microsoft Store → CI de Linux + Flathub + paquetes.
Nada se publica hasta tener una RC que se confirme explícitamente.

## Mac App Store

- La app ya usa App Sandbox (requisito de la tienda). Entitlements de Release: red cliente y servidor (RTP entrante),
  micrófono, contactos y archivos elegidos por el usuario en sólo lectura (importar CAs).
- Firma: equipo de Nethome. Archivado con `xcodebuild archive` y exportación `app-store-connect`
  (`scripts/release-macos-appstore.sh`); la subida exige un flag explícito.
- Contraseñas: `flutter_secure_storage` con el llavero clásico (`usesDataProtectionKeychain: false`), que funciona
  dentro del sandbox. Cambiar a Data Protection Keychain más tarde perdería las contraseñas guardadas: no cambiarlo sin
  migración.
- Manifiesto de privacidad (`PrivacyInfo.xcprivacy`): sin rastreo y sin datos recopilados; razones declaradas para
  las APIs de motivo obligatorio que usa el binario.
- Cifrado: TLS y SRTP con OpenSSL (algoritmos estándar). Se responde el cuestionario de exportación en App Store Connect
  antes de fijar `ITSAppUsesNonExemptEncryption` en Info.plist.

## Linux

- Se compila en **Ubuntu 22.04** en cada arquitectura (runners `ubuntu-22.04` y `ubuntu-22.04-arm`): glibc 2.35, así que
  sirve en Debian 12, Ubuntu 22.04+, Fedora 36+ y openSUSE Tumbleweed. RHEL 9 y Leap 15 (glibc más antigua) quedan fuera
  hasta tener Flathub.
- `.deb` y `.rpm` con el mismo árbol: `/opt/librevoice`, `/usr/bin/librevoice`, entrada de escritorio, iconos y metainfo
  de AppStream (la reutilizará Flathub). Dependencias calculadas de los binarios (`dpkg-shlibdeps`; en rpm por soname,
  válido en Fedora y openSUSE).
- El CI instala los paquetes en Ubuntu 22.04 (con arranque bajo Xvfb), Debian 12, Fedora 41 y openSUSE Tumbleweed.
- Paquetes sin firmar por ahora; firmar con GPG cuando se publiquen en Releases.

## Consecuencias

- Hay que mantener cuentas y fichas en Microsoft Partner Center y Flathub, además de las de Apple y Google.
- Flathub compila desde fuentes: los scripts `build-deps-*` deben traducirse a módulos del manifiesto Flatpak.
- La versión de la Mac App Store va en sandbox; la del `.dmg` también (mismos entitlements) para no tener dos
  comportamientos.
- Windows fuera de la Store necesita firma de código (p. ej. Azure Trusted Signing) para evitar SmartScreen.
