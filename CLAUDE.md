# CLAUDE.md

Guía para Claude Code (y para quien trabaje en el repo). Mantener actualizado cuando cambie el stack, la estructura o los comandos.

## Proyecto

**LibreVoice**: softphone SIP **genérico, libre, sin publicidad y sin rastreo** para **Android, iOS/iPadOS, macOS, Windows y Linux**, publicado por **Nethome** en App Store y Google Play. Licencia **MPL-2.0**.

- Cliente SIP estándar: el usuario configura su cuenta (servidor, usuario, contraseña…) y funciona con cualquier PBX o proveedor (FreePBX/Asterisk, 3CX, proveedores VoIP).
- **Sin integración con la plataforma de Nethome.** El login con Google, el NMS, Chatwoot y las llamadas de WhatsApp van en **otra app** para el personal de Nethome (repo aparte). `docs/adr/0001-whatsapp-calling-freepbx.md`, `docs/whatsapp/` y `scripts/whatsapp/` pertenecen a esa app y deben moverse allí.
- Sin servicios propios: la app sólo habla con el servidor SIP que configura el usuario (y STUN si lo indica). Nada de analíticas, anuncios ni cuentas.
- Referencia funcional: **Linphone** y clientes como Zoiper/Groundwire (qué hacen y cómo lo presentan), no su código.
- Idioma: código, identificadores y commits en inglés; documentación y UI en español (i18n es/en pendiente).
- Identificadores: bundle id / applicationId **`ec.nethome.librevoice`** (no cambiar una vez publicado). Paquete Dart `librevoice`.

## Stack

| Capa | Tecnología | Por qué |
|---|---|---|
| UI (una sola app para las 5 plataformas) | **Flutter** (Dart) | Un único código de UI para desktop y móvil. |
| Núcleo | **Rust** (`core/`) | Estados de cuentas/llamadas, validación de entradas, eventos. Testeable sin UI. |
| Motor SIP/media | **baresip + libre 4.14** (C, BSD-3) enlazados estáticamente | Licencia compatible con App Store; TLS (OpenSSL), SRTP/SDES, Opus, audio nativo por plataforma. |
| Puente Dart ↔ Rust | **flutter_rust_bridge 2.13** | API async + `Stream` de eventos generados. |
| Glue nativo | Swift (iOS/macOS), Kotlin (Android) | CallKit/PushKit, ConnectionService, permisos (pendiente). |

Flujo: `Flutter UI ⇄ flutter_rust_bridge ⇄ softphone-core (Rust) ⇄ baresip-sys (shim C) ⇄ baresip/libre`.
La UI **nunca** habla con baresip directamente; todo pasa por `softphone-core`.

Se migró de pjproject (GPL, copyright de Teluu) a baresip en 2026-12 para poder publicar en la App Store sin conflicto de licencia.

## Estructura del repo

```
core/                          Cargo workspace
  baresip-sys/                 shim C (src/shim.c|h) sobre baresip + declaraciones FFI a mano; build.rs enlaza
  softphone-core/              API segura: Engine, cuentas, llamadas, eventos; sip.rs valida y construye la cuenta
  softphone-cli/               CLI de pruebas contra una PBX
app/                           Proyecto Flutter (android/ ios/ linux/ macos/ windows/)
  rust/                        crate softphone_ffi: API para Flutter (src/api/softphone.rs)
  rust_builder/                plugin cargokit generado por flutter_rust_bridge (podspecs editados: frameworks + resolv)
  lib/core/                    SoftphoneController (estado), AccountStore (prefs + secure storage), CallHistoryStore
  lib/ui/                      pantallas: home (teclado / recientes), llamada, cuenta, logs
  lib/src/rust/                GENERADO por flutter_rust_bridge_codegen: no editar a mano
  assets/certs/cacert.pem      bundle de CAs de Mozilla que se pasa a OpenSSL en todas las plataformas
scripts/                       versions.env, fetch-sources.sh, lib-deps.sh (funciones comunes), build-deps-<plataforma>.sh
third_party/                   (ignorado en git) src/ (fuentes), build/<destino>/ (OpenSSL + Opus + libre + baresip)
```

Capa C: el shim es la **única** pieza que incluye cabeceras de baresip/libre. Rust no usa bindgen; si se añade una función al shim, declararla a mano en `baresip-sys/src/lib.rs`.

## Plataformas y dispositivos

Objetivo: el máximo de dispositivos salvo TV, relojes y coches.

| Plataforma | Dispositivos | Arquitecturas | Mínimo | Módulo de audio | Estado |
|---|---|---|---|---|---|
| macOS | Mac | arm64, x86_64 | 12.0 | `coreaudio` (lista/elige dispositivos) | ✅ compila y pasa el test de integración |
| iOS / iPadOS | iPhone, iPad (universal, todas las orientaciones en iPad) | arm64; simulador arm64 + x86_64 | 15.0 | `audiounit` (VoiceProcessingIO: AEC del sistema) | ✅ compila |
| Android | teléfonos, tablets, plegables, Chromebooks (touchscreen/telefonía no obligatorios) | arm64-v8a, armeabi-v7a, x86_64 (+x86 sólo para que compile) | API 28 (9.0) | `aaudio` (preset voz: AEC del sistema) | ✅ compila |
| Windows | PC | x86_64, arm64 | 10 | `wasapi` | ⏳ requiere host Windows / CI |
| Linux | PC | x86_64, arm64 | — | `pulse` | ⏳ requiere host Linux / CI |

Android sube a **API 28** porque el módulo `aaudio` de baresip usa `setUsage`/`setInputPreset` (28+); `opensles` no pide el preset de voz y no tendría cancelación de eco.

## Funciones

**Hecho**
- Cuenta SIP manual: servidor, puerto (vacío = automático / DNS SRV), usuario, contraseña, nombre visible, usuario de autenticación, proxy de salida, STUN.
- Transporte **UDP / TCP / TLS** por cuenta. Registro cada 90 s en UDP (mantener el NAT) y 300 s en TCP/TLS.
- **SRTP** (SDES) por cuenta: obligatorio (`srtp-mand`, defecto con TLS), opcional (`srtp`, defecto con UDP/TCP) o desactivado. La UI avisa de que UDP/TCP no cifran la señalización y marca las llamadas sin cifrar.
- Llamar / contestar / rechazar / colgar, mute, hold, DTMF (`dtmfmode=auto`: RFC 4733 o SIP INFO).
- Historial local (JSON en el directorio de soporte, máx. 500): entrantes, salientes, perdidas (badge), rechazadas, canceladas; volver a llamar; borrar.
- Logs con `Authorization`, `Proxy-Authorization` y `a=crypto` redactados.

**1.0 (para tiendas)**
- CallKit (iOS) y ConnectionService autogestionado (Android); pantalla de llamada del sistema.
- Entrantes en segundo plano: Android con servicio en primer plano y registro persistente; iOS sólo con push (decidir: pasarela RFC 8599 o servicio propio; sin push, iOS sólo recibe con la app abierta).
- Altavoz / Bluetooth / ruta de audio; tono de llamada y vibración.
- Re-registro al cambiar de red (`uag_reset_transp` o módulo `netroam`).
- CA propia o fijar certificado (FreePBX autofirmado) sin desactivar la verificación.
- i18n es/en. Fichas de tienda, política de privacidad, capturas.

**Después**
- Varias cuentas; contactos del sistema y favoritos; búsqueda al marcar.
- Transferencia ciega/atendida (REFER), segunda llamada, conferencia a 3.
- MWI (buzón de voz), G.722 (`libg722`), orden de codecs, selección de dispositivos en escritorio (el shim ya los lista).
- Aprovisionamiento por QR/URL; calidad de llamada (jitter/pérdida).
- Windows/Linux; integración de escritorio (tray, notificaciones, `sip:`/`tel:`).

**Fuera de alcance**: video, chat SIP MESSAGE, ZRTP, cualquier servicio de Nethome.

## Reglas de seguridad (no negociables)

- TLS siempre verifica el certificado del servidor (`sip_verify_server yes` + `sip_cafile`; libre comprueba también el nombre del host). Nunca desactivar la verificación; para CAs privadas, añadir la CA o fijar el certificado.
- Toda entrada del usuario (host, usuario, proxy, STUN, destino, DTMF) se valida en `softphone-core/src/sip.rs` antes de construir la cadena de cuenta de baresip; la contraseña **nunca** va en esa cadena (`account_set_auth_pass`).
- Con SRTP obligatorio, si el otro extremo no acepta SRTP la llamada falla. Mostrar siempre si el audio va cifrado.
- Secretos sólo en el almacén seguro del SO (Keychain, Android Keystore, libsecret). Nunca en ficheros, preferencias ni logs.
- Logs: redactar `Authorization`, `Proxy-Authorization`, líneas `a=crypto` y contraseñas antes de mostrarlos o exportarlos.
- Sin telemetría ni servicios de terceros.

## Reglas de baresip

- Una sola instancia por proceso. `sp_init` crea un hilo que ejecuta `libre_init` + `baresip_init` + `ua_init` + `conf_modules` y luego `re_main`; `sp_destroy` hace `re_cancel` y espera al hilo.
- Desde cualquier otro hilo, llamar a baresip sólo entre `re_thread_enter()`/`re_thread_leave()` (lo hace el shim; no llamar a baresip desde otro sitio). `re_thread_async_init` es necesario para que los timers se atiendan tras un `leave`.
- Los eventos (`bevent`) llegan en el hilo de re: el callback sólo convierte y envía por canal; no bloquear ni volver a llamar a `sp_*`.
- El shim se compila con las **mismas `-D`** que baresip (`lib/baresip-defines.txt`, generado por `lib-deps.sh` desde `compile_commands.json`): cambian el layout de structs como `struct sa`.
- Módulos estáticos: `g711 opus srtp stun turn ice auconv auresamp` + el de audio de la plataforma. Los scripts abortan si falta `opus`, `srtp` o el de audio, y si libre queda sin OpenSSL.
- iOS + CallKit (pendiente): no abrir el audio hasta `provider(_:didActivate:)`; cerrar en `didDeactivate`.
- Versiones fijadas en `scripts/versions.env`.

## Convenciones

- Rust: `cargo fmt`, `cargo clippy -- -D warnings`. `unsafe` sólo en `baresip-sys` y la capa mínima que lo envuelve, con comentario `// SAFETY:`.
- Dart: `dart format --line-length 100`, `flutter analyze` sin warnings. Estado: `ChangeNotifier` + `ListenableBuilder` (sin paquetes de estado); toda llamada al motor pasa por `SoftphoneController`.
- Tests: lógica en Rust con tests unitarios; integración contra una PBX de pruebas, nunca producción.
- Cada decisión de arquitectura relevante → ADR en `docs/adr/`.

## Licencia

**MPL-2.0** (copyleft por archivo, compatible con App Store y Google Play). Dependencias: baresip/libre BSD-3, OpenSSL Apache-2.0, Opus BSD-3, Flutter BSD-3, flutter_rust_bridge MIT, plugins de Flutter BSD/MIT. **No añadir dependencias GPL/LGPL/AGPL** (rompen la publicación en App Store); revisar la licencia de cada dependencia nueva.

## Comandos

Entorno (macOS arm64): Rust vía Homebrew `rustup` (**añadir `/opt/homebrew/opt/rustup/bin` y `~/.cargo/bin` al PATH**), Flutter 3.47, Xcode 27, CocoaPods, CMake, `flutter_rust_bridge_codegen` 2.13, NDK `28.2.13676358`.

```bash
# Dependencias nativas (una vez, o al cambiar versions.env). Salida: third_party/build/<destino>
./scripts/build-deps-macos.sh                 # macos-arm64, macos-x86_64
./scripts/build-deps-ios.sh                   # ios-arm64, iossim-arm64, iossim-x86_64
./scripts/build-deps-android.sh               # android-{arm64-v8a,armeabi-v7a,x86_64,x86}
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android \
  aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios x86_64-apple-darwin

# Núcleo Rust
cd core && cargo test --workspace && cargo clippy --workspace --all-targets -- -D warnings

# CLI de pruebas (contraseña por SOFTPHONE_SECRET o prompt sin eco; --log-level 5 = mensajes SIP redactados)
cd core && cargo run -p softphone-cli -- --host pbx.ejemplo.com --ext 1001 --transport tls --log-level 5

# App
cd app && flutter_rust_bridge_codegen generate   # tras cambiar app/rust/src/api/*
cd app && flutter analyze && flutter test
cd app && flutter run -d macos
cd app && flutter test integration_test -d macos # arranca el motor SIP real (también -d <emulador|simulador>)
cd app && flutter build apk --release
cd app && flutter build ios --simulator --debug
```

Emuladores de prueba creados para el proyecto (sin bloqueo de pantalla): `Softphone_Phone_API_36`, `Softphone_Tablet_API_36`.

Gotchas:
- `pod install` falla con `Unicode Normalization ... ASCII-8BIT` si no hay locale UTF-8: `export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`.
- Un build **Debug** abierto fuera de `flutter run` (Finder, `open`, lanzador de Android) se queda en negro / pantalla de carga. En desarrollo usar `flutter run`; para probar la app suelta, build release.
- cargokit compila **todas** las arquitecturas de la plataforma aunque el APK/app no las use: Android incluye `i686` y el simulador iOS incluye `x86_64-apple-ios`. Por eso existen `android-x86` e `iossim-x86_64`.
- OpenSSL `iossimulator-xcrun` no fija arquitectura: el script pasa `-arch x86_64` por `CFLAGS`.
- `lib-deps.sh` aísla pkg-config (`PKG_CONFIG_LIBDIR=$PREFIX/lib/pkgconfig`) para no recoger librerías de Homebrew, y sólo compila el target `baresip` (los ejecutables de ejemplo no enlazan en iOS/Android).
- baresip pone `sip_verify_server` a `no` si no hay `sip_cafile`: el shim siempre pasa el bundle de CAs y fuerza `yes`.
- Android compila contra API 37 (`compileSdk = 37`) porque lo exige `permission_handler_android`; NDK fijado en `app/android/app/build.gradle.kts` (igual que las dependencias).
- El AVD `Medium_Phone_API_36` del equipo tiene PIN: con el usuario bloqueado (`RUNNING_LOCKED`) no arranca ninguna app. Usar los AVD `Softphone_*`.
- Simuladores iOS: la herramienta de simulador pide acceso por dispositivo; sin acceso no se usa por otra vía.
- Sandbox macOS: entitlements `network.client`, `network.server` (RTP entrante) y `device.audio-input`; `NSMicrophoneUsageDescription` en Info.plist.
- Contraseña en macOS: `flutter_secure_storage` con `usesDataProtectionKeychain: false` mientras la app no esté firmada con equipo.
- Verificación TLS: la app copia `assets/certs/cacert.pem` (Mozilla) al directorio de soporte en cada arranque y lo pasa al motor, en todas las plataformas.
- Permiso de micrófono: `permission_handler` en Android/iOS antes de llamar/contestar (Podfile define `PERMISSION_MICROPHONE=1`).

## Publicación

- Cuentas de organización de Nethome en Apple Developer Program y Google Play Console (ya existen). Publicar siempre con confirmación explícita.
- iOS: declarar cifrado estándar (TLS/SRTP) en App Store Connect; cuenta SIP de prueba para la revisión de Apple; modo de fondo `voip` sólo cuando haya PushKit + CallKit.
- Android: AAB firmado con Play App Signing; formulario de seguridad de datos ("no se recopilan datos"); declarar el servicio en primer plano de llamadas cuando exista.
- Ambas: política de privacidad pública, capturas por tamaño de dispositivo, ficha en español e inglés.

## Decisiones abiertas

1. **Push en iOS** para recibir llamadas con la app cerrada: sin un servidor no es posible. Opciones: pasarela push propia (RFC 8599) operada por Nethome, o documentar que en iOS sólo se reciben llamadas con la app abierta.
2. **Certificados autofirmados**: importar CA vs. fijar huella del certificado (TOFU con confirmación explícita).
