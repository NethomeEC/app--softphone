# CLAUDE.md

Guía para Claude Code (y para quien trabaje en el repo). Mantener actualizado cuando cambie el stack, la estructura o los comandos.

## Proyecto

Softphone SIP de **Nethome (ISP)**, multiplataforma (**Linux, macOS, Windows, Android, iOS**), open source.

- Objetivo: el usuario **no** introduce extensión ni secret: inicia sesión con **Google** y el **NMS de Nethome** decide a qué extensiones de **FreePBX** tiene acceso y entrega la configuración SIP a la app. **Sign in with Apple sólo en iOS/macOS**, porque la App Store lo exige si se ofrece login con Google (guideline 4.8); en Android/Windows/Linux sólo Google.
- **Versión actual (v1)**: cliente SIP simple con host, extensión y secret introducidos a mano. El login con Google/Apple + NMS llega cuando v1 funcione.
- Señalización: **sólo SIP sobre TLS** (5061). No se soporta UDP ni TCP sin cifrar.
- Media: **SRTP obligatorio** (SDES, `media_encryption=sdes` en FreePBX). Llamadas sin SRTP se rechazan.
- Llamadas entrantes con la app en segundo plano o cerrada: **notificaciones push** (VoIP push en iOS, FCM high-priority en Android).
- Referencia funcional: **Linphone** (qué hace y cómo lo presenta), no su código.
- Idioma: código, identificadores y commits en inglés; documentación y UI en español (con i18n desde el inicio).

## Arquitectura general

```
                ┌──────────── Google / Apple (OIDC) ────────────┐
                │ id_token                                       │ JWKS
                ▼                                                ▼
┌─────────────────────┐  HTTPS (API de aprovisionamiento)  ┌──────────────────────────┐
│ App (Flutter+Rust)  │ ─────────────────────────────────▶ │ NMS Nethome              │
│                     │ ◀─ sesión, cuentas SIP, config ─── │ identidad, permisos      │
└─────────┬───────────┘                                    │ usuario→extensión,       │
          │ SIP/TLS + SRTP                                 │ dispositivos, auditoría, │
          ▼                                                │ servicio de push         │
┌─────────────────────┐   SIP (trunk / uac_reg)  ┌─────────┴────────────┐
│ SIP edge proxy      │ ───────────────────────▶ │ FreePBX (Asterisk)   │
│ (Kamailio, fase 2)  │ ◀─────────────────────── │ chan_pjsip           │
└─────────────────────┘                          └──────────────────────┘
          ▲  push (APNs / FCM) para despertar la app ante un INVITE
```

### Autenticación y aprovisionamiento (NMS)

1. La app obtiene un **`id_token` OIDC**:
   - Google en todas las plataformas: iOS/macOS con Google Sign-In, Android con Credential Manager, Windows/Linux con navegador del sistema (**Authorization Code + PKCE**, redirect loopback).
   - Apple sólo en iOS/macOS (Sign in with Apple nativo), por requisito de la App Store.
2. La app envía `id_token` + datos del dispositivo al NMS. El NMS **valida** firma (JWKS), `iss`, `aud` (nuestros client IDs), `exp`, `nonce` y `email_verified`.
3. El NMS identifica al usuario por **(proveedor, `sub`)**, no sólo por email: Apple puede entregar un email de relay (`privaterelay.appleid.com`) y sólo lo envía en el primer login. El vínculo email→usuario se hace al primer acceso (invitación desde el NMS).
4. El NMS registra el **dispositivo** (id, plataforma, versión, token push) y devuelve:
   - sesión propia: access token corto + refresh token (guardado en Keychain/Keystore/almacén seguro del SO);
   - lista de **cuentas SIP** autorizadas: host, puerto, usuario/extensión, credencial, `expires_at`, CA o pin del certificado, codecs, opciones.
5. La app **re-consulta** al NMS al arrancar, al refrescar la sesión y ante un push de "config cambiada". Si el NMS revoca el acceso, la app borra credenciales y des-registra.
6. **Auditoría** en el NMS: logins, aprovisionamientos, dispositivos, revocaciones; correlación con CDR de FreePBX por extensión + dispositivo.

**Contrato clave**: para la app, la credencial SIP es **opaca y con caducidad**. Puede ser el secret real de la extensión (MVP) o una credencial efímera del proxy (fase 2) sin cambiar el código de la app.

### Credenciales SIP: MVP vs. objetivo

- **MVP**: el NMS entrega el secret de la extensión por HTTPS; la app lo guarda sólo en el almacén seguro. Revocar un dispositivo implica que el NMS **rote el secret** en FreePBX y re-aprovisione al resto de dispositivos.
- **Objetivo (fase 2)**: un **proxy SIP de borde (Kamailio)** delante de FreePBX. La app recibe credenciales **efímeras** (HMAC con caducidad, emitidas por el NMS) y el secret real **nunca sale del servidor**. Revocación inmediata y por dispositivo, auditoría de registros SIP y punto natural para el push.

### Push para llamadas entrantes

- Asterisk/FreePBX no envía push. El componente que recibe el INVITE (proxy de fase 2; en MVP un hook de dialplan en FreePBX que llama al NMS) pide al **servicio de push del NMS** que despierte los dispositivos, espera el re-REGISTER y entrega la llamada. Formato de Contact con parámetros **RFC 8599** (`pn-provider`, `pn-prm`, `pn-param`).
- iOS: **PushKit VoIP** + **CallKit**. Cada VoIP push **debe** reportar una llamada a CallKit inmediatamente o iOS deja de entregar pushes a la app.
- Android: FCM alta prioridad + **ConnectionService/Telecom** + notificación full-screen.
- Desktop: no usa push; mantiene registro SIP persistente.

## Stack de la app

| Capa | Tecnología | Por qué |
|---|---|---|
| UI (una sola app para las 5 plataformas) | **Flutter** (Dart) | Un único código de UI para desktop y móvil. |
| Núcleo de lógica | **Rust** (`core/`) | Estados de cuentas/llamadas, cliente del NMS, configuración, historial, eventos. Testeable sin UI. |
| Motor SIP/media | **pjproject (PJSIP + PJSUA C API)** enlazado desde Rust | Mismo stack que Asterisk/FreePBX; TLS, SRTP, Opus, AEC y audio nativo en las 5 plataformas. |
| Puente Dart ↔ Rust | **flutter_rust_bridge** | API async + `Stream` de eventos generados. |
| Glue nativo | Swift (iOS/macOS), Kotlin (Android) | Login nativo Google/Apple, CallKit/PushKit, ConnectionService, FCM, permisos. |

Flujo: `Flutter UI ⇄ flutter_rust_bridge ⇄ softphone-core (Rust) ⇄ pjsua-sys (FFI) ⇄ pjproject (C)`.
La UI **nunca** habla con pjproject directamente; todo pasa por `softphone-core`.

## Estructura del repo

```
core/                          Cargo workspace
  pjsua-sys/                   shim C (src/shim.c|h) sobre pjsua + declaraciones FFI; build.rs enlaza pjproject
  softphone-core/              API segura: Engine, cuentas, llamadas, eventos; sip.rs valida URIs y redacta logs
  softphone-cli/               CLI de pruebas contra FreePBX
  (nms-client/)                futuro: cliente de la API del NMS
app/                           Proyecto Flutter (android/ ios/ linux/ macos/ windows/)
  rust/                        crate softphone_ffi: API para Flutter (src/api/softphone.rs)
  rust_builder/                plugin cargokit generado por flutter_rust_bridge (podspec editado: frameworks + -lc++)
  lib/core/                    SoftphoneController (estado, ChangeNotifier) y AccountStore (prefs + secure storage)
  lib/ui/                      pantallas: home, marcador, llamada, cuenta, logs
  lib/src/rust/                GENERADO por flutter_rust_bridge_codegen: no editar a mano
scripts/                       versions.env (versiones fijadas), fetch-*.sh, build-*-<plataforma>.sh, config_site.h
third_party/                   (ignorado en git) src/ (fuentes), pjproject/, build/<plataforma>/ (OpenSSL+Opus+pjproject)
app/assets/certs/cacert.pem    bundle de CAs de Mozilla que se pasa a OpenSSL en todas las plataformas
(api/, docs/adr/, patches/)    futuros
```

Capa C: el shim es la **única** pieza que incluye cabeceras de pjproject. Rust no usa bindgen; si se añade una función al shim, declararla a mano en `pjsua-sys/src/lib.rs`.

## Plataformas y dispositivos

Objetivo: el máximo de dispositivos salvo TV. Estado:

| Plataforma | Dispositivos | Arquitecturas | Mínimo | Estado |
|---|---|---|---|---|
| macOS | Mac | arm64 (x86_64 pendiente) | 12.0 | ✅ probado contra FreePBX |
| iOS / iPadOS | iPhone, iPad (universal, todas las orientaciones en iPad) | arm64; simulador arm64 + x86_64 | iOS 15.0 | ✅ arranca en simulador iPhone; iPad sin probar |
| Android | teléfonos, tablets, plegables, Chromebooks (touchscreen/telefonía no obligatorios) | arm64-v8a, armeabi-v7a, x86_64 (+x86 sólo para que compile) | API 26 (8.0) | ✅ arranca en emulador (debug y release) |
| Windows | PC | x86_64, arm64 | 10 | ⏳ requiere host Windows / CI |
| Linux | PC | x86_64, arm64 | — | ⏳ requiere host Linux / CI |

Fuera: TV, relojes, coches. API 26 en Android por ConnectionService autogestionado (fase siguiente).

## Alcance funcional (basado en Linphone)

**v1 — cliente SIP simple** ✅ verificada en macOS contra el FreePBX de Nethome (2026-12-17): registro TLS y llamadas en ambos sentidos con SRTP.
- Compila y arranca en macOS, iOS y Android (ver tabla). Pendiente en móvil: altavoz, CallKit/ConnectionService, push.
- Configuración manual: host, puerto (5061 por defecto), extensión, secret. Guardados localmente (secret en Keychain).
- REGISTER sobre TLS, SRTP obligatorio, llamar / contestar / colgar, mute, hold, DTMF.
- CLI de pruebas en Rust (`softphone-cli`) para validar contra FreePBX sin la UI.

**MVP (fase 1)**
- Login con Google (+ Apple en iOS/macOS); aprovisionamiento desde el NMS; cierre de sesión y revocación remota.
- Varias cuentas SIP si el usuario tiene varias extensiones; REGISTER con refresco, estado visible, reconexión ante cambio de red.
- Llamada saliente / entrante, contestar, rechazar, colgar.
- Mute, altavoz, hold/resume, DTMF (RFC 4733; SIP INFO como fallback).
- Indicador de llamada cifrada y de calidad.
- Selección de dispositivos de audio (desktop), cancelación de eco.
- Historial de llamadas local.
- Push para entrantes (vía hook de dialplan + servicio de push del NMS).
- Codecs: Opus, G.722, PCMU/PCMA.

**Fase 2**
- Proxy Kamailio con credenciales efímeras y push RFC 8599.
- Transferencia ciega y atendida (REFER), segunda llamada, conferencia local a 3.
- MWI (buzón de voz), contactos (agenda del sistema + directorio del NMS), BLF/presencia.
- Integración desktop: tray, notificaciones, atajos, `tel:`/`sip:` handler.

**Fuera de alcance por ahora**: video, chat SIP MESSAGE, ZRTP, UDP/TCP sin TLS. El login manual con extensión+secret de v1 se mantendrá sólo como modo diagnóstico interno (a decidir).

## Reglas de seguridad (no negociables)

- TLS siempre, validando el certificado del servidor (CA del sistema o pin entregado por el NMS). Nunca desactivar la verificación.
- SRTP obligatorio; si el SDP remoto no ofrece SRTP, la llamada falla con un error claro.
- Secretos (refresh token, credencial SIP) sólo en el almacén seguro del SO (Keychain, Android Keystore, Credential Manager, libsecret). Nunca en ficheros, preferencias ni logs.
- El `id_token` se valida **en el NMS**, no en la app; la app no confía en claims locales para autorizar nada.
- Logs: redactar `Authorization`, `Proxy-Authorization`, líneas `a=crypto`, tokens y emails antes de escribirlos.
- NAT: `rport`, keep-alive CRLF sobre TLS, STUN configurable desde el NMS.

## Configuración requerida en FreePBX (por extensión)

- Transport: `0.0.0.0-tls` (puerto 5061 abierto; certificado válido para el host que usa la app).
- Media Encryption: **SRTP via in-SDP** (SDES); Allow Non-Encrypted Media: **No**.
- Enable WebRTC defaults: **No** (forzaría DTLS-SRTP/AVPF).
- Direct Media: **No** (clientes detrás de NAT; el audio pasa por Asterisk).
- NAT: Rewrite Contact, Force rport y RTP Symmetric en **Yes**.
- Firewall: TCP 5061 y rango RTP UDP (por defecto 10000–20000).

## Reglas de pjproject

- Todo hilo no creado por pjlib que llame a pjsua debe registrarse con `pj_thread_register` (lo encapsula `softphone-core`; no llamar a `pjsua_*` desde otro sitio).
- Los callbacks de pjsua llegan en hilos de pjsip: convertirlos en eventos por canal y **no bloquear** dentro del callback.
- Una sola instancia de `pjsua` por proceso; inicialización y destrucción centralizadas.
- iOS + CallKit: no abrir el dispositivo de audio hasta `provider(_:didActivate:)`; cerrar en `didDeactivate`.
- Versiones fijadas en `scripts/versions.env`; documentar cambios de `scripts/config_site.h` aquí.
- Android: **no** usar el preset `PJ_CONFIG_ANDROID` (desactiva punto flotante y fuerza audio JNI). La librería se carga con `dlopen` desde dart:ffi, `JNI_OnLoad` no se ejecuta y no hay JavaVM → audio por **OpenSL ES**. Oboe sería mejor latencia (pendiente).
- iOS: `config_site.h` activa `PJ_CONFIG_IPHONE` vía `TARGET_OS_IPHONE`.
- Los scripts abortan si pjproject queda sin TLS u Opus (`SSL support enabled` / `OPUS support enabled`).

## Convenciones

- Rust: `cargo fmt`, `cargo clippy -- -D warnings`. `unsafe` sólo en `pjsua-sys` y la capa mínima que lo envuelve, con comentario `// SAFETY:`.
- Dart: `dart format --line-length 100`, `flutter analyze` sin warnings. Estado: `ChangeNotifier` + `ListenableBuilder` (sin paquetes de estado); toda llamada al motor pasa por `SoftphoneController`.
- Tests: lógica de estados y cliente NMS en Rust con tests unitarios (NMS simulado); integración contra un FreePBX de pruebas, nunca producción.
- La API del NMS se define primero en `api/` (OpenAPI) y luego se implementa a ambos lados.
- Cada decisión de arquitectura relevante → ADR en `docs/adr/`.

## Licencia

Open source. pjproject es **GPLv2**, por lo que la app se publica bajo GPLv2 (o compatible); todas las dependencias deben ser compatibles (Flutter BSD, flutter_rust_bridge MIT: OK). Revisar cada dependencia nueva.

## Comandos

Entorno (macOS arm64): Rust vía Homebrew `rustup` (**añadir `/opt/homebrew/opt/rustup/bin` y `~/.cargo/bin` al PATH**), Flutter 3.47, Xcode 27, CocoaPods, `flutter_rust_bridge_codegen` 2.13, Homebrew `openssl@3` y `opus`.

```bash
# Dependencias nativas (una vez, o al cambiar versions.env / config_site.h). Salida: third_party/build/<plataforma>
./scripts/build-pjproject-macos.sh            # macos-arm64 (OpenSSL/Opus de Homebrew)
./scripts/build-deps-android.sh               # android-{arm64-v8a,armeabi-v7a,x86_64,x86}
./scripts/build-deps-ios.sh                   # ios-arm64, iossim-arm64, iossim-x86_64
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android \
  aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios

# Núcleo Rust
cd core && cargo test --workspace && cargo clippy --workspace --all-targets -- -D warnings

# CLI de pruebas (secret por SOFTPHONE_SECRET o prompt sin eco; log 4 = mensajes SIP redactados)
cd core && cargo run -p softphone-cli -- --host pbx.ejemplo.com --ext 1001 --log-level 4

# App
cd app && flutter_rust_bridge_codegen generate   # tras cambiar app/rust/src/api/*
cd app && flutter analyze && flutter test
cd app && flutter run -d macos
cd app && flutter test integration_test -d macos # arranca el motor SIP real (también -d <emulador|simulador>)
cd app && flutter build apk --release             # APK con arm64-v8a, armeabi-v7a, x86_64
cd app && flutter build ios --simulator --debug
```

Emuladores de prueba creados para el proyecto (sin bloqueo de pantalla): `Softphone_Phone_API_36`, `Softphone_Tablet_API_36`.

Gotchas:
- `pod install` falla con `Unicode Normalization ... ASCII-8BIT` si no hay locale UTF-8: `export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`.
- Un build **Debug** abierto fuera de `flutter run` (Finder, `open`, lanzador de Android) se queda en negro / pantalla de carga. En desarrollo usar `flutter run`; para probar la app suelta, build release.
- pjlib 2.18 tiene código C++ (`atomic_queue.cpp`): hay que enlazar `libc++` (build.rs y podspec).
- OpenSSL y Opus vienen de Homebrew, compilados para la versión de macOS de la máquina (avisos `built for newer macOS version` al enlazar): la app sólo corre en esa versión o superior. Para distribuir, compilar OpenSSL/Opus propios con `-mmacosx-version-min` en `scripts/`.
- Sólo hay pjproject para macOS arm64: un build Release universal (x86_64) fallará hasta compilar pjproject x86_64 con OpenSSL/Opus x86_64.
- cargokit compila **todas** las arquitecturas de la plataforma aunque el APK/app no las use: Android incluye `i686` y el simulador iOS incluye `x86_64-apple-ios`. Por eso existen `android-x86` e `iossim-x86_64`.
- OpenSSL `iossimulator-xcrun` no fija arquitectura: el script pasa `-arch x86_64` por `CFLAGS` (si no, compila arm64 y pjproject se queda sin TLS en silencio).
- Android compila contra API 37 (`compileSdk = 37`) porque lo exige `permission_handler_android`; NDK fijado a `28.2.13676358` en `app/android/app/build.gradle.kts` (igual que las dependencias).
- El AVD `Medium_Phone_API_36` del equipo tiene PIN: con el usuario bloqueado (`RUNNING_LOCKED`) no arranca ninguna app. Usar los AVD `Softphone_*`.
- Simuladores iOS: la herramienta de simulador pide acceso por dispositivo; sin acceso no se usa por otra vía.
- Sandbox macOS: entitlements `network.client`, `network.server` (RTP entrante) y `device.audio-input`; `NSMicrophoneUsageDescription` en Info.plist.
- Secret en macOS: `flutter_secure_storage` con `usesDataProtectionKeychain: false` mientras la app no esté firmada con equipo.
- Verificación TLS: OpenSSL necesita un fichero de CAs. La app copia `assets/certs/cacert.pem` (Mozilla) al directorio de soporte en cada arranque y lo pasa al motor, en todas las plataformas. Una CA privada (FreePBX autofirmado) requerirá opción de CA personalizada (pendiente).
- Permiso de micrófono: `permission_handler` en Android/iOS antes de llamar/contestar (Podfile define `PERMISSION_MICROPHONE=1`).

## Decisiones abiertas

1. **NMS**: tecnología y si la API de aprovisionamiento y el servicio de push se implementan dentro del NMS existente o como servicio aparte en este repo.
2. **Usuarios**: ¿empleados de Nethome, clientes del ISP o ambos? Afecta al alta (invitación), multi-tenant y a si se restringe por dominio de Google Workspace (`hd`).
3. **GPLv2 en App Store**: la distribución de código GPL en la App Store de Apple tiene conflicto conocido con sus términos (el copyright de pjproject es de Teluu). Valorar antes de publicar en iOS: consultar con Teluu o licencia comercial sólo para iOS.
4. **Momento del proxy Kamailio**: MVP con secret real + hook de dialplan, o adelantar Kamailio para no exponer el secret nunca.
