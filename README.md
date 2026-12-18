# LibreVoice

**Softphone SIP libre, sin publicidad y sin rastreo** para Android, iPhone/iPad, macOS, Windows y Linux.

Conecta tu cuenta SIP (centralita FreePBX/Asterisk, 3CX, proveedor VoIP…) y llama desde cualquier dispositivo. Sin anuncios, sin cuentas propias, sin analíticas: la app sólo habla con el servidor SIP que tú configures.

> *English:* LibreVoice is a free, ad-free and tracker-free SIP softphone for Android, iOS/iPadOS, macOS, Windows and Linux, built with Flutter, Rust and baresip. Licensed under MPL-2.0.

> **Estado:** en desarrollo, todavía sin versión publicada en las tiendas. Ver [Hoja de ruta](#hoja-de-ruta).

## Funciones

- Cuenta SIP manual: servidor, usuario, contraseña, nombre visible, usuario de autenticación, proxy de salida y STUN.
- Transporte **UDP, TCP o TLS**. Con TLS el certificado del servidor se verifica siempre.
- Cifrado del audio **SRTP** (SDES) obligatorio, opcional o desactivado. Cada llamada muestra si el audio va cifrado.
- Llamar, contestar, rechazar, colgar, silenciar, espera y teclado DTMF (RFC 4733 con SIP INFO como alternativa).
- **Historial de llamadas** local: perdidas, entrantes y salientes, con duración; tocar una entrada vuelve a llamar.
- Codecs Opus y G.711 (PCMU/PCMA).
- Cancelación de eco del sistema en iPhone/iPad y Android.
- Pantalla de registros (logs) para diagnóstico, con contraseñas y claves de cifrado ocultas.

## Plataformas

| Plataforma | Dispositivos | Mínimo | Estado |
|---|---|---|---|
| Android | teléfonos, tablets, plegables, Chromebooks | Android 9 (API 28) | compila y arranca |
| iOS / iPadOS | iPhone, iPad | iOS 15 | compila y arranca |
| macOS | Mac Apple Silicon e Intel | macOS 12 | compila y arranca |
| Windows | PC x64 / ARM64 | Windows 10 | pendiente |
| Linux | PC x64 / ARM64 | — | pendiente |

## Privacidad

- Sin publicidad, sin analíticas, sin servicios de terceros.
- La contraseña SIP se guarda sólo en el almacén seguro del sistema (Keychain, Android Keystore…).
- El historial de llamadas y los registros se quedan en el dispositivo.

## Seguridad

- **Usa TLS si tu servidor lo permite.** Con UDP o TCP la señalización va sin cifrar: usuario, números marcados y las claves SRTP (SDES) viajan en claro, así que el cifrado del audio sólo protege de verdad con TLS. La app lo advierte al elegir UDP/TCP.
- Con TLS la app no permite desactivar la verificación del certificado. Si tu centralita usa un certificado autofirmado, de momento no podrás conectar por TLS (está en la hoja de ruta poder importar tu CA).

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

# Núcleo Rust
cd core && cargo test --workspace

# App
cd app && flutter run -d macos
```

Más detalle (gotchas, emuladores, tests de integración) en [CLAUDE.md](CLAUDE.md).

## Hoja de ruta

**1.0 (tiendas)**
- Integración con el sistema: CallKit (iOS) y ConnectionService (Android).
- Llamadas entrantes con la app en segundo plano: servicio en primer plano en Android; en iOS requiere notificaciones push.
- Altavoz y Bluetooth, tono de llamada y vibración.
- Re-registro al cambiar de red (Wi-Fi ↔ datos).
- Importar una CA propia o fijar el certificado del servidor.
- Interfaz en español e inglés.

**Después**
- Varias cuentas, contactos del sistema y favoritos.
- Transferencia, segunda llamada y conferencia a tres.
- Buzón de voz (MWI), G.722, orden de codecs, selección de dispositivos de audio en escritorio.
- Aprovisionamiento por código QR.
- Windows y Linux; integración de escritorio (bandeja, notificaciones, enlaces `sip:`/`tel:`).

## Licencia

LibreVoice se distribuye bajo la [Mozilla Public License 2.0](LICENSE). Dependencias principales: [baresip](https://github.com/baresip/baresip) y [libre](https://github.com/baresip/re) (BSD-3-Clause), [OpenSSL](https://www.openssl.org/) (Apache-2.0), [Opus](https://opus-codec.org/) (BSD-3-Clause), [Flutter](https://flutter.dev/) (BSD-3-Clause) y [flutter_rust_bridge](https://github.com/fzyzcjy/flutter_rust_bridge) (MIT).

Desarrollado por [Nethome](https://nethome.ec).
