# CLAUDE.md

Guía para Claude Code (y para quien trabaje en el repo). Mantener actualizado cuando cambie el stack, la estructura o los comandos.

## Proyecto

**LibreVoice**: softphone SIP **genérico, libre, sin publicidad y sin rastreo** para **Android, iOS/iPadOS, macOS, Windows y Linux**, publicado por **Nethome** en App Store y Google Play. Licencia **MPL-2.0**.

- Cliente SIP estándar: el usuario configura su cuenta (servidor, usuario, contraseña…) y funciona con cualquier PBX o proveedor (FreePBX/Asterisk, 3CX, proveedores VoIP).
- **Sin integración con la plataforma de Nethome.** El login con Google, el NMS, Chatwoot y las llamadas de WhatsApp van en **otra app** para el personal de Nethome (repo aparte). Ese material no va en este repo (que es público): se sacó del historial en 2026-12-18. La numeración de ADR sigue desde 0002.
- Sin servicios propios: la app sólo habla con el servidor SIP que configura el usuario (y STUN si lo indica). Nada de analíticas, anuncios ni cuentas.
- Referencia funcional: **Linphone** y clientes como Zoiper/Groundwire (qué hacen y cómo lo presentan), no su código.
- Idioma: código, identificadores y commits en inglés; documentación en español. UI traducida a **es, en, pt (Brasil), fr, de, it** (`app/lib/l10n/*.arb`, plantilla `app_es.arb`); el usuario puede forzar el idioma en Ajustes.
- Identificadores: bundle id / applicationId **`ec.nethome.librevoice`** (no cambiar una vez publicado). Paquete Dart `librevoice`.

## Stack

| Capa | Tecnología | Por qué |
|---|---|---|
| UI (una sola app para las 5 plataformas) | **Flutter** (Dart) | Un único código de UI para desktop y móvil. |
| Núcleo | **Rust** (`core/`) | Estados de cuentas/llamadas, validación de entradas, eventos. Testeable sin UI. |
| Motor SIP/media | **baresip + libre 4.14** (C, BSD-3) enlazados estáticamente | Licencia compatible con App Store; TLS (OpenSSL), SRTP/SDES, Opus, audio nativo por plataforma. |
| Puente Dart ↔ Rust | **flutter_rust_bridge 2.13** | API async + `Stream` de eventos generados. |
| Glue nativo | Swift (iOS), Kotlin (Android) | CallKit, ConnectionService, notificaciones, servicio en primer plano, rutas de audio, red. Canal `librevoice/system`. |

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
  lib/core/                    SoftphoneController (estado), AccountStore (prefs + secure storage), CallHistoryStore,
                               CertificateStore (CAs propias), CallIntegration (canal nativo), AppSettings,
                               ContactBook (agenda propia + contactos del sistema)
  lib/ui/                      pantallas: home (teclado / recientes / contactos), llamada, ajustes, cuenta, certificados,
                               audio, logs
  lib/l10n/                    textos (ARB); lib/l10n/gen/ lo genera `flutter gen-l10n`
  android/.../librevoice/      Kotlin: LibreVoiceApp (motor Flutter en caché), SystemBridge, SipConnectionService,
                               SipConnection, CallService (primer plano), CallNotifications, Ringer, receptores
  ios/Runner/AppDelegate.swift CallKitBridge (CallKit, sesión de audio, red)
  integration_test/            tests con el motor real; test_stores.dart aísla los datos del usuario
  lib/src/rust/                GENERADO por flutter_rust_bridge_codegen: no editar a mano
  assets/certs/cacert.pem      bundle de CAs de Mozilla que se pasa a OpenSSL en todas las plataformas
  linux/packaging/             .desktop, metainfo de AppStream e iconos hicolor (paquetes .deb/.rpm, futuro Flathub)
  macos/Release/               ExportOptions de la Mac App Store
scripts/                       versions.env, fetch-sources.sh, lib-deps.sh (funciones comunes), build-deps-<plataforma>.sh,
                               test-registration.sh, test-network-change.sh, test-android-incoming.sh, testing/,
                               release-macos-appstore.sh, build-linux.sh + package-linux.sh (.deb/.rpm),
                               build-macos.sh (.dmg, firma y notarización opcionales), build-windows.sh (.zip),
                               generate-icons.py (icono de todas las plataformas; maestros SVG en app/branding/)
.github/workflows/linux.yml    CI de Linux (x86_64 y arm64): build, paquetes y prueba de instalación; sólo artefactos
.github/workflows/macos.yml    CI de macOS: app universal y .dmg; firma/notariza si hay secrets de Developer ID
.github/workflows/windows.yml  CI de Windows (MSVC): app y .zip
.github/workflows/release.yml  al etiquetar v*: llama a los tres y crea la release en BORRADOR con todo
third_party/                   (ignorado en git) src/ (fuentes), build/<destino>/ (OpenSSL + Opus + libre + baresip)
```

Capa C: el shim es la **única** pieza que incluye cabeceras de baresip/libre. Rust no usa bindgen; si se añade una función al shim, declararla a mano en `baresip-sys/src/lib.rs`.

## Plataformas y dispositivos

Objetivo: el máximo de dispositivos salvo TV, relojes y coches.

| Plataforma | Dispositivos | Arquitecturas | Mínimo | Módulo de audio | Estado |
|---|---|---|---|---|---|
| macOS | Mac | arm64, x86_64 (app universal) | 12.0 | `coreaudio` (lista/elige dispositivos) | ✅ compila y pasa el test de integración; .dmg en CI (sin firmar hasta tener Developer ID) |
| iOS / iPadOS | iPhone, iPad (universal, todas las orientaciones en iPad) | arm64; simulador arm64 + x86_64 | 15.0 | `audiounit` (VoiceProcessingIO: AEC del sistema) | ✅ compila |
| Android | teléfonos, tablets, plegables, Chromebooks (touchscreen/telefonía no obligatorios) | arm64-v8a, armeabi-v7a, x86_64 (+x86 sólo para que compile) | API 28 (9.0) | `aaudio` (preset voz: AEC del sistema) | ✅ compila |
| Windows | PC | x86_64 (arm64 pendiente) | 10 | `wasapi` | ✅ compila con MSVC en CI y arranca; .zip portable sin firmar (sin probar llamadas) |
| Linux | PC | x86_64, arm64 | glibc 2.35 (Ubuntu 22.04, Debian 12, Fedora 36+) | `pulse` (PulseAudio o PipeWire) | ✅ compila en CI; .deb/.rpm instalan y arrancan (sin probar llamadas) |

Android sube a **API 28** porque el módulo `aaudio` de baresip usa `setUsage`/`setInputPreset` (28+); `opensles` no pide el preset de voz y no tendría cancelación de eco.

## Funciones

**Hecho**
- Cuenta SIP manual: nombre de la cuenta, servidor, puerto (vacío = automático / DNS SRV), usuario, contraseña, nombre visible, usuario de autenticación, proxy de salida, STUN.
- **Varias cuentas** a la vez (`AccountStore`: lista JSON en preferencias `accounts.list`, contraseña por cuenta en `sip.secret.<id>`; migra la cuenta única de versiones anteriores). Entran llamadas por todas las conectadas; las salientes van por la seleccionada en el título (que muestra su nombre y abre un menú para cambiar de cuenta y ponerla conectada, ausente o desconectada). Ausente y desconectada desregistran la cuenta (se quita del motor; al volver se añade con otro id de motor). Cada llamada e historial guardan la cuenta: devolver una llamada sale por la misma y, si no está conectada, se avisa en vez de usar otra. API Rust: `register_account` devuelve el id del motor; `make_call`, `transfer_call`, `refresh_registration`, `remove_account` lo reciben; los eventos de registro y llamada entrante lo traen.
- Transporte **UDP / TCP / TLS** por cuenta. Registro cada 90 s en UDP (mantener el NAT) y 300 s en TCP/TLS.
- **SRTP** (SDES) por cuenta: obligatorio (`srtp-mand`, defecto con TLS), opcional (`srtp`, defecto con UDP/TCP) o desactivado. La UI avisa de que UDP/TCP no cifran la señalización y marca las llamadas sin cifrar.
- Llamar / contestar / rechazar / colgar, mute, hold, DTMF (`dtmfmode=auto`: RFC 4733 o SIP INFO).
- **Transferencia ciega** (REFER, `sp_call_transfer`): el destino se valida como al marcar; el resultado llega por NOTIFY: 2xx cierra la llamada ("Transferida a …"), ≥300 emite `SP_EV_TRANSFER_FAILED` y la llamada sigue.
- Historial local (JSON en el directorio de soporte, máx. 500): entrantes, salientes, perdidas (badge), rechazadas, canceladas; volver a llamar; borrar.
- **Contactos**: agenda propia (`contacts.json`, varios números por contacto, editar/borrar) y, si el usuario lo activa, los del sistema en sólo lectura (`flutter_contacts`, MIT; Android/iOS/macOS; permiso de lectura). Favoritos (los del sistema se guardan por id en preferencias), búsqueda por nombre o número, sugerencias al marcar, y nombre en llamadas entrantes/salientes e historial (`sameNumber`: iguales, o los últimos 8 dígitos si ambos tienen ≥ 8; extensiones exactas). "Añadir a contactos" desde Recientes.
- **CAs propias** (Ajustes › Certificados de confianza): importar PEM/DER (varios por archivo), ver CN, caducidad y huella SHA-256; se añaden en caliente (`sp_tls_add_ca_pem`) y se guardan en `trusted_cas.json`; quitar una reinicia el motor. La verificación TLS nunca se desactiva.
- **Android**: ConnectionService autogestionado (Telecom conoce las llamadas: audio, Bluetooth, coche, prioridad frente a llamadas móviles), notificación de llamada entrante a pantalla completa (`CallStyle`), timbre y vibración propios (`Ringer`), servicio en primer plano: `specialUse` sin llamada (cuenta registrada en segundo plano, se desactiva en Ajustes) y `phoneCall|microphone` durante la llamada; arranque tras reiniciar (`BootReceiver`); motor de Flutter en caché para que la llamada llegue con la actividad cerrada.
- **iOS**: CallKit (pantalla de llamada del sistema, Recientes, Bluetooth, DTMF/hold/mute del sistema). Sólo recibe llamadas con la app abierta (no hay PushKit).
- **Altavoz y Bluetooth**: Android vía Telecom (`setAudioRoute` / `requestCallEndpointChange` en 34+), iOS vía `AVAudioSession`. La pantalla de llamada muestra un botón de altavoz o, si hay más salidas, un selector.
- **Marcador**: teclado físico y numpad (dígitos, `*`, `#`, `+` al inicio, Intro llama, Retroceso/Supr borra, Esc vacía; en llamada envía DTMF); pegar con Cmd/Ctrl+V o el menú del campo (`normalizeDialInput` quita separadores y `tel:`, rechaza texto que no sea un número).
- **Escritorio**: elegir micrófono y salida (Ajustes › Dispositivos de audio), persistido por nombre. Timbre de llamada entrante generado en el shim (`sp_ring_start`/`sp_ring_stop`, `play_tone` en el dispositivo de alertas, que sigue a la salida elegida); se para antes de contestar para liberar la salida.
- **Aviso de llamada entrante en escritorio** con la app minimizada o detrás de otra, sin quitar el teclado a la app en uso (`IncomingCallAlerts`, canal `librevoice/system`; textos traducidos desde Dart). Todo se retira al contestar o terminar:
  - **macOS** (`MainFlutterWindow.swift`): tarjeta con Contestar/Rechazar (`IncomingCallPanel`) arriba al centro, encima de todo, en cualquier escritorio y sobre apps a pantalla completa; además, ventana al frente, rebote en el Dock y notificación. Tiene que ser un `NSPanel` con `.nonactivatingPanel`: una ventana normal no entra en el espacio de otra app a pantalla completa, sea cual sea su nivel o `collectionBehavior`. No depende del permiso de notificaciones. El estilo "Avisos" de macOS deja la notificación fija; con "Tiras" desaparece a los pocos segundos.
  - **Windows** (`windows/runner/incoming_call_alerts.cpp`): la ventana (restaurada si estaba minimizada) queda encima de las demás mientras suena y su botón de la barra de tareas parpadea. Sin notificación (toast).
  - **Linux** (`linux/runner/incoming_call_alerts.cc`, `incoming_call_card.cc`): la misma tarjeta que en macOS (mismas medidas y colores, tema claro u oscuro de la app), encima de todo, también de apps a pantalla completa. Wayland no deja que una app se ponga delante, así que es una ventana X11 *override-redirect* (con XWayland en Wayland) en un proceso aparte: el mismo ejecutable con `--incoming-call-card`, que recibe la llamada por stdin y responde por stdout. Va aparte porque GDK termina el proceso si se cae el servidor X. Al contestar, la tarjeta crea un token de activación con la hora del clic; sin él, GNOME en Wayland no trae la ventana al frente. Sin servidor X, notificación con Contestar/Rechazar por D-Bus (`org.freedesktop.Notifications`, urgencia crítica; el nombre se escapa porque el cuerpo admite marcado). Probado en Fedora 45 con GNOME 51 en Wayland; falta X11, KDE y otras distribuciones.
- Re-registro al cambiar de red (Android `ConnectivityManager`, iOS `NWPathMonitor` → `sp_network_changed`; en escritorio nadie avisa y el shim compara las direcciones locales cada 5 s, `net_poll`). También renueva esas direcciones: baresip sólo las lee al arrancar y, sin eso, la cuenta se ve registrada pero cada llamada entrante recibe `500 Call Error`. Se prueba con `scripts/test-network-change.sh`.
- Idiomas: es, en, pt, fr, de, it.
- Logs con `Authorization`, `Proxy-Authorization` y `a=crypto` redactados; pantalla de logs con todo el texto seleccionable y "Copiar todo".

**1.0 (para tiendas)** (distribución de escritorio: `docs/adr/0002-desktop-distribution.md`)
- Probar llamadas reales con audio en Android e iOS (altavoz, Bluetooth, eco) contra una PBX.
- Android: pedir exención de optimización de batería (Doze) para el modo segundo plano; revisar en Play la justificación del servicio `specialUse`.
- iOS: `NSMicrophoneUsageDescription` traducido (`InfoPlist.strings` por idioma: hay que añadirlos al proyecto de Xcode). CallKit no se permite en China: excluir ese país o desactivarlo allí.
- Fichas de tienda, política de privacidad, capturas. El icono ya está (`scripts/generate-icons.py`; para Play: `app/branding/play-store-icon.png`).
- Mac App Store: preparada (sandbox, `PrivacyInfo.xcprivacy`, permisos traducidos en `InfoPlist.strings`, categoría). Falta: registrar la app en App Store Connect, certificado "Mac Installer Distribution" y perfil (los crea `--allow-provisioning`), cuestionario de cifrado y luego `ITSAppUsesNonExemptEncryption`.
- Linux: probar llamadas reales con audio (PipeWire/PulseAudio); correo público para el campo Maintainer de los paquetes.

**Después**
- Push en iOS (pasarela RFC 8599 o servicio propio) para recibir con la app cerrada.
- Contactos en Windows/Linux (sólo agenda propia por ahora).
- Transferencia atendida (necesita dos llamadas a la vez), segunda llamada, conferencia a 3.
- MWI (buzón de voz), G.722 (`libg722`), orden de codecs.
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
- El shim se compila con las **mismas `-D`** que baresip (`lib/baresip-defines.txt`, generado por `lib-deps.sh` desde `compile_commands.json`): cambian el layout de structs como `struct sa`. Además libre y baresip deben compilarse con las mismas opciones de libre (`RE_OPTS` en `lib-deps.sh`; el script aborta si sus `HAVE_*`/`USE_*` difieren). Con `USE_UNIXSOCK` distinto, baresip leía mal los mensajes SIP: el registro nunca se completaba y los OPTIONS se contestaban 501.
- `sp_destroy` programa `re_cancel()` en el hilo del bucle (timer): llamado entre `re_thread_enter/leave` deja el candado tomado y el cierre se bloquea.
- Configuración fija del motor (en `shim.c`): `call_accept yes` (si no, baresip no contesta 180 a las entrantes y la llamada nunca llega), `dns_getaddrinfo yes` (resolvedor del sistema: hosts, VPN, DNS privado), `sip_verify_server yes`. La ruta de CAs se asigna directamente en `conf_config()->sip.cafile`: el parser de configuración corta en el primer espacio ("Application Support"). Que el archivo se pueda leer lo comprueba Rust (`start_inner`), no el shim: en Windows, `fopen` lee la ruta en ANSI y falla si lleva tildes (p. ej. en el nombre del usuario); OpenSSL sí entiende UTF-8. Prueba: `core/softphone-core/tests/ca_path.rs`.
- Android no tiene `resolv.conf`: libre no encuentra servidores DNS. La app pasa los de la red activa (`sp_set_dns_servers`) al arrancar y al cambiar de red; los nombres se resuelven con `getaddrinfo`.
- Módulos estáticos: `g711 opus srtp stun turn ice auconv auresamp` + el de audio de la plataforma. Los scripts abortan si falta `opus`, `srtp` o el de audio, y si libre queda sin OpenSSL.
- iOS + CallKit: baresip puede abrir el audio antes de `provider(_:didActivate:)`; al activarse la sesión, Dart reabre los dispositivos (`setAudioDevices(-1, -1)`).
- Versiones fijadas en `scripts/versions.env`.

## Convenciones

- Rust: `cargo fmt`, `cargo clippy -- -D warnings`. `unsafe` sólo en `baresip-sys` y la capa mínima que lo envuelve, con comentario `// SAFETY:`.
- Dart: `dart format --line-length 100`, `flutter analyze` sin warnings. Estado: `ChangeNotifier` + `ListenableBuilder` (sin paquetes de estado); toda llamada al motor pasa por `SoftphoneController`.
- UI: colores y piezas comunes en `lib/ui/theme.dart` (tema desde el azul del icono con `DynamicSchemeVariant.fidelity`, `CallColors` para llamar/colgar con contraste ≥ 4:1, `CallActionButton` redondo, `InitialsAvatar`); filas de Recientes y Contactos con `PersonRow` (siempre con menú, columna derecha alineada). Nada de `Colors.green/red` sueltos. Tres módulos (Teléfono, Recientes, Contactos): en escritorio siempre en barra lateral y ventana estrecha (420 × 680, mínimo 360 × 520; se deja abierta junto al navegador; fijado en `MainFlutterWindow.swift`, `windows/runner/main.cpp` + `WM_GETMINMAXINFO` y `linux/runner/my_application.cc`), en tabletas desde 840 px y en móvil barra inferior; el contenido no pasa de 520 px. La llamada va a pantalla completa (sin barra) y se cierra sola 2,5 s después de terminar. El estado del registro va en el título; el aviso grande sólo para errores.
- Tests: lógica en Rust con tests unitarios; integración contra una PBX de pruebas, nunca producción.
- Cada decisión de arquitectura relevante → ADR en `docs/adr/`.

## Licencia

**MPL-2.0** (copyleft por archivo, compatible con App Store y Google Play). Dependencias: baresip/libre BSD-3, OpenSSL Apache-2.0, Opus BSD-3, Flutter BSD-3, flutter_rust_bridge MIT, plugins de Flutter BSD/MIT. **No añadir dependencias GPL/LGPL/AGPL** (rompen la publicación en App Store); revisar la licencia de cada dependencia nueva.

Avisos de terceros: los de baresip, libre, OpenSSL, Opus, el almacén de CAs de Mozilla y los crates de Rust van en `app/assets/licenses/third_party.json` y la app los registra en `LicenseRegistry` (Ajustes › Acerca de › Ver licencias; los de los paquetes de Flutter los añade Flutter). Regenerarlo con `python3 scripts/third-party-licenses.py` al cambiar `versions.env` o `Cargo.lock`: las licencias BSD/MIT/Apache exigen distribuir el aviso con el binario.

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

# Pruebas sin PBX real (registrar TLS local en Python): registro, OPTIONS y llamada entrante
./scripts/test-registration.sh
./scripts/test-network-change.sh                     # la llamada entra tras un cambio de red (sin tocar la del equipo)
./scripts/test-transfer.sh                                          # transferencia ciega (404 y correcta)
#   varias cuentas: integration_test/multi_account_test.dart (registrar con --invite-user 208; ver cabecera)
./scripts/screenshots.sh emulator-5554|macos                        # capturas de todas las pantallas con datos de ejemplo
./scripts/generate-icons.py                                         # regenera los iconos (rsvg-convert + Pillow)
./scripts/test-android-incoming.sh emulator-5554 [reject|answer]   # Telecom, notificación, altavoz
#   iOS/macOS: flutter test integration_test/incoming_call_test.dart -d <id> --dart-define=FAKE_PBX_CA=<pem base64> ...
#   (FAKE_PBX_TRANSFER=true prueba la transferencia; el registrar con --invite --bye-after 30)

# CLI de pruebas (contraseña por SOFTPHONE_SECRET o prompt sin eco; --log-level 5 = mensajes SIP redactados)
cd core && cargo run -p softphone-cli -- --host pbx.ejemplo.com --ext 1001 --transport tls --log-level 5

# App
cd app && flutter_rust_bridge_codegen generate   # tras cambiar app/rust/src/api/*
cd app && flutter gen-l10n                        # tras cambiar lib/l10n/*.arb (también lo hace flutter run/build)
cd app && flutter analyze && flutter test
cd app && flutter run -d macos
cd app && flutter test integration_test -d macos # arranca el motor SIP real (también -d <emulador|simulador>)
cd app && flutter build apk --release
cd app && flutter build ios --simulator --debug

# Distribución (nada se publica sin confirmación explícita)
./scripts/release-macos-appstore.sh --archive-only   # archiva y comprueba (firma de desarrollo, no toca la cuenta)
./scripts/release-macos-appstore.sh --allow-provisioning [--build-number N] [--upload]   # .pkg / subida
./scripts/build-linux.sh                              # en Ubuntu 22.04 (o el workflow `linux`): .deb y .rpm
./scripts/build-macos.sh                              # .dmg universal; firma con MACOS_SIGN_IDENTITY + DEVELOPMENT_TEAM,
#   notariza con NOTARY_KEY_PATH/NOTARY_KEY_ID/NOTARY_ISSUER_ID (en CI: secrets MACOS_CERT_P12, MACOS_CERT_PASSWORD,
#   NOTARY_API_KEY, NOTARY_KEY_ID, NOTARY_ISSUER_ID). Sin firma sale "-unsigned" y no va a la release.
./scripts/build-windows.sh                            # Git Bash con entorno de Visual Studio (o el workflow `windows`): .zip
git tag v1.0.0-rc.1 && git push origin v1.0.0-rc.1       # CI (release.yml): release en BORRADOR con Linux, Windows,
#   macOS (sólo si salió firmado) + SHA256SUMS
#   (el tag debe coincidir con `version:` de pubspec.yaml; con guion = pre-release). Se hace pública a mano en GitHub.
```

Windows (MSVC, en `build-deps-windows.sh`/`build-windows.sh`): el shim usa los hilos de libre (`thrd_*`, `mtx_*`), no pthread;
Git Bash trae su propio `link.exe` en `/usr/bin`, así que los scripts ponen delante el directorio de `cl.exe`; opciones de
`nmake` con `-` (Git Bash convierte `/nologo` en ruta); OpenSSL con el perl de Strawberry y `no-asm`, copiado como
`ssl.lib`/`crypto.lib`; las `-D` de baresip llegan con comillas escapadas (`build.rs` las limpia); hace falta `shell32`.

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
- Sandbox macOS: entitlements `network.client`, `network.server` (RTP entrante), `device.audio-input` y `personal-information.addressbook` (contactos); `NSMicrophoneUsageDescription` y `NSContactsUsageDescription` en Info.plist.
- Contraseña en macOS: `flutter_secure_storage` con `usesDataProtectionKeychain: false` mientras la app no esté firmada con equipo. Firmada "ad hoc" (por defecto), la firma cambia en cada compilación y el llavero vuelve a pedir permiso en cada arranque: copiar `macos/Runner/Configs/Signing.local.xcconfig.example` a `Signing.local.xcconfig` (ignorado por git) con el equipo y pulsar "Permitir siempre" una vez.
- Verificación TLS: la app copia `assets/certs/cacert.pem` (Mozilla) al directorio de soporte en cada arranque y lo pasa al motor, en todas las plataformas.
- Permiso de micrófono: `permission_handler` en Android/iOS antes de llamar/contestar (Podfile define `PERMISSION_MICROPHONE=1`). Si ya está concedido no se pide (al contestar desde segundo plano no hay actividad).
- Android: con ConnectionService autogestionado el sistema no hace sonar nada: timbre y notificación los pone la app. Contestar desde la notificación abre la actividad (así el micrófono y el servicio `phoneCall|microphone` están permitidos).
- Android: `LibreVoiceApp` ejecuta el `main` de Dart al crear el proceso (también al arrancar por `BootReceiver` o el servicio); `MainActivity` se engancha a ese motor (`getCachedEngineId`).
- iOS: CallKit exige el modo de fondo `voip` en `UIBackgroundModes` (si no, rechaza la app: "hasVoIPBackgroundMode: 0").
- Tests de integración: comparten contenedor con la app instalada. Usar `integration_test/test_stores.dart` (almacenes en memoria/temporales); nunca el `AccountStore` real (sobrescribiría la cuenta y en macOS pediría el llavero).
- Registrar de prueba: el SDP anuncia `203.0.113.10`; con `127.0.0.1` baresip no encuentra dirección local y responde 500. En el emulador se usa `adb reverse` y `localhost`.

## Publicación

- Escritorio (ADR 0002): Mac App Store, Microsoft Store y Flathub como canal principal; GitHub Releases con `.dmg`, instaladores, `.deb`, `.rpm` y AppImage. Sin repos apt/dnf propios ni actualizador automático.
- Binarios públicos: GitHub Releases (sin cuenta, sin caducidad). Los artifacts de Actions no sirven: piden sesión y caducan a los 90 días. El repo es público desde 2026-12-18.
- Linux: se compila en Ubuntu 22.04 (cada arquitectura en su runner: Flutter no compila Linux de forma cruzada). Instala en `/opt/librevoice` + `/usr/bin/librevoice`; las dependencias las calculan `dpkg-shlibdeps` y `rpmbuild` (por soname). libpulse, GTK y libsecret son LGPL pero del sistema y enlazadas dinámicamente: no afectan a la regla de no añadir dependencias GPL/LGPL.

- Cuentas de organización de Nethome en Apple Developer Program y Google Play Console (ya existen). Publicar siempre con confirmación explícita.
- iOS: declarar cifrado estándar (TLS/SRTP) en App Store Connect; cuenta SIP de prueba para la revisión de Apple; modo de fondo `voip` sólo cuando haya PushKit + CallKit.
- Android: AAB firmado con Play App Signing; formulario de seguridad de datos ("no se recopilan datos"); declarar el servicio en primer plano de llamadas cuando exista.
- Ambas: política de privacidad pública, capturas por tamaño de dispositivo, ficha en español e inglés.

## Decisiones abiertas

1. **Push en iOS** para recibir llamadas con la app cerrada: sin un servidor no es posible. Por ahora (decisión 2026-12-18) iOS sólo recibe con la app abierta. Opciones futuras: pasarela push propia (RFC 8599) operada por Nethome.
2. **Certificados autofirmados**: implementada la importación de la CA. Fijar la huella del certificado (TOFU con confirmación) queda como posible mejora.
