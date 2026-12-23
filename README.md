<p align="center"><img src="app/branding/icon-rounded.svg" width="112" alt=""></p>

# LibreVoice

**Softphone SIP libre, sin publicidad y sin rastreo** para Android, iPhone/iPad, macOS, Windows y Linux.

Conecta tu cuenta SIP (centralita FreePBX/Asterisk, 3CX, proveedor VoIP…) y llama desde cualquier dispositivo. Sin anuncios, sin cuentas propias, sin analíticas: la app sólo habla con el servidor SIP que tú configures.

> *English:* LibreVoice is a free, ad-free and tracker-free SIP softphone for Android, iOS/iPadOS, macOS, Windows and Linux, built with Flutter, Rust and baresip. Licensed under MPL-2.0.

> **Estado:** en desarrollo, todavía sin versión publicada en las tiendas. Ver [Hoja de ruta](#hoja-de-ruta).

## Funciones

- Cuenta SIP manual: servidor, usuario, contraseña, nombre visible, usuario de autenticación, proxy de salida y STUN.
- **Varias cuentas** a la vez, cada una con su nombre. Recibes por todas las conectadas y llamas por la que elijas arriba; cada cuenta se puede poner ausente o desconectar con un toque, y devolver una llamada sale por la misma cuenta.
- Transporte **UDP, TCP o TLS**. Con TLS el certificado del servidor se verifica siempre.
- Cifrado del audio **SRTP** (SDES) obligatorio, opcional o desactivado. Cada llamada muestra si el audio va cifrado.
- Llamar, contestar, rechazar, colgar, silenciar, espera y teclado DTMF (RFC 4733 con SIP INFO como alternativa).
- **Transferencia ciega** de llamadas (REFER).
- **Historial de llamadas** local: perdidas, entrantes y salientes, con duración; tocar una entrada vuelve a llamar.
- **Contactos**: agenda propia con favoritos y, si lo permites, los contactos del teléfono o del Mac (sólo lectura, nunca salen del dispositivo). Búsqueda, sugerencias al marcar y nombre del contacto en las llamadas y el historial.
- **Pantalla de llamada del sistema**: CallKit en iPhone/iPad y ConnectionService en Android (llamadas en Recientes, Bluetooth, coche, reloj).
- **Recibir llamadas en segundo plano en Android** (con una notificación permanente que puedes desactivar). En iPhone/iPad, de momento, sólo con la app abierta.
- **Altavoz, Bluetooth y auriculares** en móvil; elección de micrófono y salida en escritorio.
- **Aviso de llamada entrante en escritorio**: timbre propio y aviso aunque la app esté minimizada o detrás de otra: tarjeta con Contestar/Rechazar en macOS, ventana encima de las demás en Windows y notificación con Contestar/Rechazar en Linux.
- **Certificados propios**: importa la CA de tu centralita si usa un certificado autofirmado, sin desactivar la verificación TLS.
- Codecs Opus y G.711 (PCMU/PCMA).
- Cancelación de eco del sistema en iPhone/iPad y Android.
- Idiomas: español, inglés, portugués (Brasil), francés, alemán e italiano.
- Pantalla de registros (logs) para diagnóstico, con contraseñas y claves de cifrado ocultas.

## Plataformas

| Plataforma | Dispositivos | Mínimo | Estado |
|---|---|---|---|
| Android | teléfonos, tablets, plegables, Chromebooks | Android 9 (API 28) | probado en emulador: registro, llamada entrante, notificación, altavoz |
| iOS / iPadOS | iPhone, iPad | iOS 15 | probado en simulador: registro y llamada entrante con CallKit |
| macOS | Mac Apple Silicon e Intel | macOS 12 | probado: registro TLS y llamadas contra FreePBX; llamada entrante de prueba |
| Windows | PC x64 | Windows 10 | compila y arranca en CI (`.zip` portable, sin firmar); llamadas sin probar |
| Linux | PC x64 / ARM64 | glibc 2.35 (Ubuntu 22.04, Debian 12, Fedora 36+) | paquetes `.deb`/`.rpm` generados y probados en CI (instalación y arranque); llamadas sin probar |

## Descargas

Los binarios se publican en [Releases](https://github.com/NethomeEC/app--softphone/releases). Las versiones de móvil
llegarán por las tiendas; ver [ADR 0002](docs/adr/0002-desktop-distribution.md).

- **Windows (x64):** `LibreVoice-<versión>-windows-x64.zip`. Descomprimir y abrir `librevoice.exe`. Aún sin firma de
  código: Windows SmartScreen avisa la primera vez ("Más información › Ejecutar de todas formas").
- **macOS (Apple Silicon e Intel):** `LibreVoice-<versión>.dmg`, firmado y notarizado. Sólo se publica cuando está
  firmado; mientras tanto, la Mac App Store.

Linux (x86_64 y arm64):

```bash
sudo apt install ./librevoice_<versión>_amd64.deb      # Debian / Ubuntu
sudo dnf install ./librevoice-<versión>.x86_64.rpm     # Fedora (openSUSE: zypper install)
```

Cada versión incluye `SHA256SUMS` para comprobar las descargas: `sha256sum -c SHA256SUMS --ignore-missing`.


## Privacidad

- Sin publicidad, sin analíticas, sin servicios de terceros.
- La contraseña SIP se guarda sólo en el almacén seguro del sistema (Keychain, Android Keystore…).
- El historial de llamadas y los registros se quedan en el dispositivo.

## Seguridad

- **Usa TLS si tu servidor lo permite.** Con UDP o TCP la señalización va sin cifrar: usuario, números marcados y las claves SRTP (SDES) viajan en claro, así que el cifrado del audio sólo protege de verdad con TLS. La app lo advierte al elegir UDP/TCP.
- Con TLS la app no permite desactivar la verificación del certificado. Si tu centralita usa un certificado autofirmado, importa su CA en **Ajustes › Certificados de confianza**.

### Ejemplo: extensión de FreePBX con TLS + SRTP

- Transport: `0.0.0.0-tls` (puerto 5061 abierto y certificado válido para el nombre que uses en la app).
- Media Encryption: **SRTP via in-SDP**; Allow Non-Encrypted Media: **No**.
- Enable WebRTC defaults: **No**.
- Direct Media: **No** (los móviles suelen estar detrás de NAT).
- Rewrite Contact, Force rport y RTP Symmetric: **Yes**.
- Firewall: TCP 5061 y el rango RTP UDP (por defecto 10000–20000).

En la app: transporte TLS, puerto vacío o 5061, cifrado del audio **Obligatorio**.

## Arquitectura

```
Flutter (UI, Dart)  ⇄  flutter_rust_bridge  ⇄  softphone-core (Rust)  ⇄  shim C  ⇄  baresip + libre (C)
                                                                                   OpenSSL · Opus
```

- `app/`: aplicación Flutter (una sola base de código para las cinco plataformas).
- `core/`: núcleo en Rust: motor SIP seguro, validación de lo que escribe el usuario y eventos; `baresip-sys` es la única pieza que toca C.
- `scripts/`: compilación reproducible de las dependencias nativas (versiones fijadas en `scripts/versions.env`).

## Compilar

Requisitos (macOS): Xcode, Android SDK + NDK, Flutter, Rust (`rustup`), CMake, CocoaPods y `flutter_rust_bridge_codegen` 2.13.

```bash
# Dependencias nativas (OpenSSL, Opus, libre, baresip) por plataforma -> third_party/build/
./scripts/build-deps-macos.sh
./scripts/build-deps-ios.sh
./scripts/build-deps-android.sh
./scripts/build-deps-linux.sh        # en Linux (Ubuntu 22.04)

# Núcleo Rust
cd core && cargo test --workspace

# App
cd app && flutter run -d macos
```

Linux completo (dependencias, app y paquetes `.deb`/`.rpm`): `./scripts/build-linux.sh` en Ubuntu 22.04; el CI
([`.github/workflows/linux.yml`](.github/workflows/linux.yml)) lo hace para x86_64 y arm64.

Más detalle (gotchas, emuladores, tests de integración) en [CLAUDE.md](CLAUDE.md).

## Hoja de ruta

**1.0 (tiendas)**
- Pruebas de audio real en teléfonos (altavoz, Bluetooth, eco) y ajustes finales.
- Android: exención de optimización de batería para el modo segundo plano.
- Fichas de tienda, política de privacidad y capturas.
- Mac App Store, Microsoft Store y Flathub; binarios de Linux en Releases.

**Después**
- Notificaciones push en iPhone/iPad para recibir llamadas con la app cerrada.
- Transferencia atendida, segunda llamada y conferencia a tres.
- Buzón de voz (MWI), G.722 y orden de codecs.
- Aprovisionamiento por código QR.
- Windows; integración de escritorio (bandeja, enlaces `sip:`/`tel:`).

## Pruebas

Sin centralita real: `scripts/testing/fake_registrar.py` es un registrar SIP mínimo sobre TLS.

```bash
./scripts/test-registration.sh                       # registro, OPTIONS y llamada entrante (CLI)
./scripts/test-android-incoming.sh emulator-5554     # Android: Telecom, notificación y rechazo
./scripts/test-android-incoming.sh emulator-5554 answer   # contestar, altavoz y colgar remoto
```

## Contribuir

*Issues* y *pull requests* son bienvenidos. Código, identificadores y commits en inglés; documentación en español.
Antes de enviar: `cargo fmt`, `cargo clippy -- -D warnings`, `dart format --line-length 100` y `flutter analyze`.
No se aceptan dependencias GPL/LGPL/AGPL (impiden publicar en la App Store).

## Licencia

LibreVoice se distribuye bajo la [Mozilla Public License 2.0](LICENSE). Dependencias principales: [baresip](https://github.com/baresip/baresip) y [libre](https://github.com/baresip/re) (BSD-3-Clause), [OpenSSL](https://www.openssl.org/) (Apache-2.0), [Opus](https://opus-codec.org/) (BSD-3-Clause), [Flutter](https://flutter.dev/) (BSD-3-Clause) y [flutter_rust_bridge](https://github.com/fzyzcjy/flutter_rust_bridge) (MIT).

Desarrollado por [Nethome](https://nethome.ec).
