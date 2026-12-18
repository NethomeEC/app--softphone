//! API segura del softphone sobre pjsua.
//!
//! - Un único [`Engine`] por proceso (pjsua es un singleton).
//! - Los eventos de pjsip llegan por un [`std::sync::mpsc::Receiver<Event>`]; el callback
//!   C sólo convierte y envía, nunca bloquea.
//! - Señalización sólo TLS con verificación de certificado; SRTP obligatorio.

pub mod sip;

use std::collections::HashMap;
use std::ffi::{CStr, CString, c_char, c_int, c_void};
use std::path::{Path, PathBuf};
use std::ptr;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::Mutex;

use pjsua_sys as ffi;

pub use sip::DEFAULT_TLS_PORT;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("{0}")]
    Invalid(String),
    #[error("el motor SIP ya está iniciado")]
    AlreadyRunning,
    #[error("no se encontró un bundle de CAs para verificar TLS; indica uno en la configuración")]
    NoCaFile,
    #[error("cuenta desconocida: {0}")]
    UnknownAccount(i32),
    #[error("error de pjsip ({status}): {message}")]
    Pj { status: i32, message: String },
}

pub type Result<T> = std::result::Result<T, Error>;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct AccountId(pub i32);

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct CallId(pub i32);

#[derive(Debug, Clone)]
pub struct EngineConfig {
    pub user_agent: String,
    /// Bundle PEM de CAs. `None` = buscar el del sistema.
    pub ca_file: Option<PathBuf>,
    /// `host:puerto` del servidor STUN.
    pub stun_server: Option<String>,
    /// 0..=6 (pjlib). 4 incluye mensajes SIP.
    pub log_level: u8,
}

impl Default for EngineConfig {
    fn default() -> Self {
        Self {
            user_agent: format!("Nethome Softphone/{}", env!("CARGO_PKG_VERSION")),
            ca_file: None,
            stun_server: None,
            log_level: 3,
        }
    }
}

#[derive(Clone)]
pub struct AccountConfig {
    pub host: String,
    pub port: u16,
    pub extension: String,
    pub password: String,
    pub display_name: Option<String>,
}

impl std::fmt::Debug for AccountConfig {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("AccountConfig")
            .field("host", &self.host)
            .field("port", &self.port)
            .field("extension", &self.extension)
            .field("password", &"<redacted>")
            .field("display_name", &self.display_name)
            .finish()
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RegistrationState {
    Registered,
    Unregistered,
    Failed { code: u16, reason: String },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CallState {
    Calling,
    Incoming,
    Early,
    Connecting,
    Confirmed,
    Disconnected,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaState {
    None,
    Active,
    LocalHold,
    RemoteHold,
    Error,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Event {
    Registration { account: AccountId, state: RegistrationState },
    IncomingCall { account: AccountId, call: CallId, remote: String },
    CallState { account: AccountId, call: CallId, state: CallState, code: u16, reason: String },
    CallMedia { call: CallId, state: MediaState, secure: bool },
    /// `tls_error`: fallos de verificación del certificado (el transporte se cierra).
    Transport { connected: bool, host: String, tls_error: Option<String> },
    Log { level: u8, message: String },
}

#[derive(Debug, Clone)]
pub struct AudioDevice {
    pub index: i32,
    pub name: String,
    pub inputs: u32,
    pub outputs: u32,
}

static RUNNING: AtomicBool = AtomicBool::new(false);

/// Motor SIP. Al soltarlo se cuelgan las llamadas y se destruye pjsua.
pub struct Engine {
    accounts: Mutex<HashMap<AccountId, String>>, // id -> host
    sender: *mut Sender<Event>,
}

// SAFETY: `sender` sólo se usa desde el callback (Sender es Send + Sync) y se libera en
// Drop después de destruir pjsua; pjsua es thread-safe y el shim registra cada hilo.
unsafe impl Send for Engine {}
unsafe impl Sync for Engine {}

impl Engine {
    pub fn start(config: EngineConfig) -> Result<(Engine, Receiver<Event>)> {
        if RUNNING.swap(true, Ordering::SeqCst) {
            return Err(Error::AlreadyRunning);
        }
        match Self::start_inner(config) {
            Ok(v) => Ok(v),
            Err(e) => {
                RUNNING.store(false, Ordering::SeqCst);
                Err(e)
            }
        }
    }

    fn start_inner(config: EngineConfig) -> Result<(Engine, Receiver<Event>)> {
        let ca_file = match config.ca_file {
            Some(p) if p.is_file() => p,
            Some(p) => return Err(Error::Invalid(format!("CA no encontrada: {}", p.display()))),
            None => find_system_ca_file().ok_or(Error::NoCaFile)?,
        };
        let user_agent = cstring(&config.user_agent)?;
        let ca = cstring(&ca_file.to_string_lossy())?;
        let stun = config.stun_server.as_deref().map(cstring).transpose()?;

        let (tx, rx) = mpsc::channel();
        let sender = Box::into_raw(Box::new(tx));

        let cfg = ffi::sp_config {
            user_agent: user_agent.as_ptr(),
            ca_file: ca.as_ptr(),
            stun_server: stun.as_ref().map_or(ptr::null(), |s| s.as_ptr()),
            log_level: c_int::from(config.log_level.min(6)),
        };
        // SAFETY: punteros válidos durante la llamada; pjsua copia las cadenas.
        let status = unsafe { ffi::sp_init(&cfg, Some(on_event), sender.cast()) };
        if status != 0 {
            // SAFETY: sp_init falló y ya no usará `sender`.
            drop(unsafe { Box::from_raw(sender) });
            return Err(pj_error(status));
        }
        Ok((Engine { accounts: Mutex::new(HashMap::new()), sender }, rx))
    }

    /// Añade una cuenta y empieza a registrarla.
    pub fn add_account(&self, cfg: &AccountConfig) -> Result<AccountId> {
        let host = cfg.host.trim();
        sip::validate_host(host)?;
        sip::validate_user(&cfg.extension)?;
        if cfg.password.is_empty() {
            return Err(Error::Invalid("el secret no puede estar vacío".into()));
        }
        let port = if cfg.port == 0 { DEFAULT_TLS_PORT } else { cfg.port };

        let id_uri = cstring(&sip::identity_uri(&cfg.extension, host, cfg.display_name.as_deref()))?;
        let registrar = cstring(&sip::registrar_uri(host, port))?;
        let proxy = cstring(&sip::proxy_uri(host, port))?;
        let username = cstring(&cfg.extension)?;
        let password = cstring(&cfg.password)?;

        let acc = ffi::sp_account {
            id_uri: id_uri.as_ptr(),
            registrar: registrar.as_ptr(),
            proxy: proxy.as_ptr(),
            username: username.as_ptr(),
            password: password.as_ptr(),
            reg_timeout: 300,
        };
        let mut id: c_int = -1;
        // SAFETY: punteros válidos durante la llamada; pjsua copia la configuración.
        check(unsafe { ffi::sp_account_add(&acc, &mut id) })?;
        let id = AccountId(id);
        self.accounts.lock().unwrap().insert(id, host.to_owned());
        Ok(id)
    }

    pub fn remove_account(&self, account: AccountId) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_account_remove(account.0) })?;
        self.accounts.lock().unwrap().remove(&account);
        Ok(())
    }

    /// `true` = (re)registrar, `false` = des-registrar.
    pub fn set_registration(&self, account: AccountId, register: bool) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_account_set_registration(account.0, c_int::from(register)) })
    }

    pub fn make_call(&self, account: AccountId, dest: &str) -> Result<CallId> {
        let host = self.accounts.lock().unwrap().get(&account).cloned().ok_or(Error::UnknownAccount(account.0))?;
        let uri = cstring(&sip::dial_uri(dest, &host)?)?;
        let mut id: c_int = -1;
        // SAFETY: `uri` vive durante la llamada.
        check(unsafe { ffi::sp_call_make(account.0, uri.as_ptr(), &mut id) })?;
        Ok(CallId(id))
    }

    pub fn answer(&self, call: CallId) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_call_answer(call.0, 200) })
    }

    /// Cuelga (o cancela) una llamada.
    pub fn hangup(&self, call: CallId) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_call_hangup(call.0, 0) })
    }

    /// Rechaza una llamada entrante (486 Busy Here).
    pub fn reject(&self, call: CallId) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_call_hangup(call.0, 486) })
    }

    pub fn set_hold(&self, call: CallId, hold: bool) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_call_set_hold(call.0, c_int::from(hold)) })
    }

    pub fn set_mute(&self, call: CallId, mute: bool) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_call_set_mute(call.0, c_int::from(mute)) })
    }

    pub fn send_dtmf(&self, call: CallId, digits: &str) -> Result<()> {
        sip::validate_dtmf(digits)?;
        let d = cstring(digits)?;
        // SAFETY: `d` vive durante la llamada.
        check(unsafe { ffi::sp_call_dtmf(call.0, d.as_ptr()) })
    }

    pub fn hangup_all(&self) {
        // SAFETY: llamada FFI sin punteros.
        unsafe { ffi::sp_hangup_all() }
    }

    pub fn audio_devices(&self) -> Result<Vec<AudioDevice>> {
        // SAFETY: llamada FFI sin punteros.
        let count = unsafe { ffi::sp_audio_dev_count() };
        let mut out = Vec::with_capacity(count.max(0) as usize);
        for index in 0..count {
            let mut name = [0 as c_char; 128];
            let (mut inputs, mut outputs): (c_int, c_int) = (0, 0);
            // SAFETY: buffers locales con su tamaño real.
            check(unsafe { ffi::sp_audio_dev_info(index, name.as_mut_ptr(), name.len(), &mut inputs, &mut outputs) })?;
            out.push(AudioDevice {
                index,
                // SAFETY: el shim siempre termina en NUL dentro del buffer.
                name: unsafe { CStr::from_ptr(name.as_ptr()) }.to_string_lossy().into_owned(),
                inputs: inputs.max(0) as u32,
                outputs: outputs.max(0) as u32,
            });
        }
        Ok(out)
    }

    /// Selecciona dispositivos de captura y reproducción (índices de [`Engine::audio_devices`]; -1 = por defecto).
    pub fn set_audio_devices(&self, capture: i32, playback: i32) -> Result<()> {
        // SAFETY: llamada FFI sin punteros.
        check(unsafe { ffi::sp_audio_set_devs(capture, playback) })
    }
}

impl Drop for Engine {
    fn drop(&mut self) {
        // SAFETY: destruye pjsua; después no habrá más callbacks.
        unsafe {
            ffi::sp_hangup_all();
            ffi::sp_destroy();
            drop(Box::from_raw(self.sender));
        }
        RUNNING.store(false, Ordering::SeqCst);
    }
}

/// Busca un bundle de CAs en las rutas habituales del sistema.
pub fn find_system_ca_file() -> Option<PathBuf> {
    [
        "/etc/ssl/cert.pem",                                 // macOS, Alpine
        "/etc/ssl/certs/ca-certificates.crt",                // Debian/Ubuntu
        "/etc/pki/tls/certs/ca-bundle.crt",                  // Fedora/RHEL
        "/etc/ssl/ca-bundle.pem",                            // openSUSE
        "/opt/homebrew/etc/openssl@3/cert.pem",              // Homebrew
    ]
    .iter()
    .map(Path::new)
    .find(|p| p.is_file())
    .map(Path::to_path_buf)
}

fn cstring(s: &str) -> Result<CString> {
    CString::new(s).map_err(|_| Error::Invalid("texto con carácter NUL".into()))
}

fn check(status: c_int) -> Result<()> {
    if status == 0 { Ok(()) } else { Err(pj_error(status)) }
}

fn pj_error(status: c_int) -> Error {
    let mut buf = [0 as c_char; 256];
    // SAFETY: buffer local con su tamaño real; sp_strerror termina en NUL.
    let message = unsafe {
        ffi::sp_strerror(status, buf.as_mut_ptr(), buf.len());
        CStr::from_ptr(buf.as_ptr())
    }
    .to_string_lossy()
    .into_owned();
    Error::Pj { status, message }
}

/// # Safety
/// `p` debe ser NULL o una cadena C válida durante la llamada.
unsafe fn text(p: *const c_char) -> String {
    if p.is_null() {
        String::new()
    } else {
        // SAFETY: garantizado por el llamante.
        unsafe { CStr::from_ptr(p) }.to_string_lossy().into_owned()
    }
}

unsafe extern "C" fn on_event(ev: *const ffi::sp_event, user_data: *mut c_void) {
    if ev.is_null() || user_data.is_null() {
        return;
    }
    // SAFETY: el shim pasa un evento válido durante el callback y `user_data` es el
    // `Sender` creado en `start`, vivo hasta después de `sp_destroy`.
    let (ev, sender) = unsafe { (&*ev, &*(user_data as *const Sender<Event>)) };
    // SAFETY: cadenas válidas durante el callback.
    let (t1, t2) = unsafe { (text(ev.text), text(ev.text2)) };
    if let Some(event) = convert(ev, t1, t2) {
        let _ = sender.send(event);
    }
}

fn convert(ev: &ffi::sp_event, text: String, text2: String) -> Option<Event> {
    let code = u16::try_from(ev.code).unwrap_or(0);
    Some(match ev.r#type {
        ffi::SP_EV_REG_STATE => Event::Registration {
            account: AccountId(ev.acc_id),
            state: if ev.state == 1 {
                RegistrationState::Registered
            } else if code / 100 == 2 {
                RegistrationState::Unregistered
            } else {
                RegistrationState::Failed { code, reason: text }
            },
        },
        ffi::SP_EV_INCOMING_CALL => {
            Event::IncomingCall { account: AccountId(ev.acc_id), call: CallId(ev.call_id), remote: text }
        }
        ffi::SP_EV_CALL_STATE => Event::CallState {
            account: AccountId(ev.acc_id),
            call: CallId(ev.call_id),
            state: match ev.state {
                ffi::PJSIP_INV_STATE_CALLING => CallState::Calling,
                ffi::PJSIP_INV_STATE_INCOMING => CallState::Incoming,
                ffi::PJSIP_INV_STATE_EARLY => CallState::Early,
                ffi::PJSIP_INV_STATE_CONNECTING => CallState::Connecting,
                ffi::PJSIP_INV_STATE_CONFIRMED => CallState::Confirmed,
                ffi::PJSIP_INV_STATE_DISCONNECTED => CallState::Disconnected,
                _ => return None,
            },
            code,
            reason: text,
        },
        ffi::SP_EV_CALL_MEDIA => Event::CallMedia {
            call: CallId(ev.call_id),
            state: match ev.state {
                ffi::SP_MEDIA_ACTIVE => MediaState::Active,
                ffi::SP_MEDIA_LOCAL_HOLD => MediaState::LocalHold,
                ffi::SP_MEDIA_REMOTE_HOLD => MediaState::RemoteHold,
                ffi::SP_MEDIA_ERROR => MediaState::Error,
                _ => MediaState::None,
            },
            secure: ev.secure != 0,
        },
        ffi::SP_EV_TRANSPORT => Event::Transport {
            connected: ev.state == 1,
            host: text,
            tls_error: Some(text2).filter(|s| !s.is_empty()),
        },
        ffi::SP_EV_LOG => Event::Log { level: u8::try_from(ev.code).unwrap_or(0), message: sip::redact_log(&text) },
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ev(ty: c_int, state: c_int, code: c_int) -> ffi::sp_event {
        ffi::sp_event { r#type: ty, acc_id: 0, call_id: 1, code, state, secure: 0, text: ptr::null(), text2: ptr::null() }
    }

    #[test]
    fn registration_states() {
        let reg = |state, code| match convert(&ev(ffi::SP_EV_REG_STATE, state, code), "x".into(), String::new()) {
            Some(Event::Registration { state, .. }) => state,
            other => panic!("{other:?}"),
        };
        assert_eq!(reg(1, 200), RegistrationState::Registered);
        assert_eq!(reg(0, 200), RegistrationState::Unregistered);
        assert_eq!(reg(0, 403), RegistrationState::Failed { code: 403, reason: "x".into() });
        assert_eq!(reg(0, 0), RegistrationState::Failed { code: 0, reason: "x".into() });
    }

    #[test]
    fn log_events_are_redacted() {
        match convert(&ev(ffi::SP_EV_LOG, 0, 4), "a=crypto:1 AES inline:KEY".into(), String::new()) {
            Some(Event::Log { level: 4, message }) => assert_eq!(message, "a=crypto:<redacted>"),
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn account_debug_hides_password() {
        let cfg = AccountConfig {
            host: "pbx".into(),
            port: 5061,
            extension: "1001".into(),
            password: "supersecret".into(),
            display_name: None,
        };
        assert!(!format!("{cfg:?}").contains("supersecret"));
    }
}
