//! API del softphone para Flutter. Capa fina sobre `softphone-core`: tipos planos que
//! flutter_rust_bridge sabe generar y un único motor global.
//!
//! Varias cuentas SIP a la vez: cada una se identifica por el id que devuelve
//! [`register_account`]; las llamadas salientes y la transferencia dicen por qué cuenta van.

use std::sync::mpsc::Receiver;
use std::sync::Mutex;
use std::thread;

use anyhow::{anyhow, Result};
use softphone_core as core;

use crate::frb_generated::StreamSink;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SipTransport {
    Udp,
    Tcp,
    Tls,
}

/// Cifrado del audio (SRTP/SDES).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SrtpPolicy {
    Disabled,
    Optional,
    Mandatory,
}

pub struct SipAccount {
    /// Dominio o servidor SIP.
    pub host: String,
    /// 0 = automático (puerto del transporte o DNS SRV).
    pub port: u16,
    pub transport: SipTransport,
    pub extension: String,
    /// Usuario de autenticación si es distinto de la extensión.
    pub auth_user: Option<String>,
    pub password: String,
    pub display_name: Option<String>,
    /// `host[:puerto]`.
    pub outbound_proxy: Option<String>,
    pub srtp: SrtpPolicy,
    /// `host[:puerto]`.
    pub stun_server: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RegState {
    Registered,
    Unregistered,
    Failed,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CallStatus {
    Calling,
    Incoming,
    Early,
    Connecting,
    Confirmed,
    Disconnected,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaStatus {
    None,
    Active,
    LocalHold,
    RemoteHold,
    Error,
}

#[derive(Debug, Clone)]
pub enum SipEvent {
    Registration {
        account_id: i32,
        state: RegState,
        code: u16,
        reason: String,
    },
    IncomingCall {
        account_id: i32,
        call_id: i32,
        remote: String,
        remote_name: String,
    },
    CallState {
        call_id: i32,
        state: CallStatus,
        code: u16,
        reason: String,
    },
    CallMedia {
        call_id: i32,
        state: MediaStatus,
        secure: bool,
    },
    Transport {
        connected: bool,
        host: String,
        tls_error: Option<String>,
    },
    Log {
        level: u8,
        message: String,
    },
    /// La transferencia no se completó; la llamada sigue activa.
    TransferFailed {
        call_id: i32,
        code: u16,
        reason: String,
    },
}

pub struct AudioDeviceInfo {
    pub index: i32,
    pub name: String,
    pub inputs: u32,
    pub outputs: u32,
}

struct State {
    engine: core::Engine,
    /// Hasta que [`engine_events`] los toma.
    events: Option<Receiver<core::Event>>,
}

static STATE: Mutex<Option<State>> = Mutex::new(None);

fn with_state<T>(f: impl FnOnce(&mut State) -> Result<T>) -> Result<T> {
    let mut guard = STATE
        .lock()
        .map_err(|_| anyhow!("estado del motor corrupto"))?;
    let state = guard
        .as_mut()
        .ok_or_else(|| anyhow!("el motor SIP no está iniciado"))?;
    f(state)
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Arranca el motor SIP. Al volver ya acepta cuentas: va aparte de [`engine_events`] porque una
/// función con `StreamSink` devuelve el control a Dart antes de ejecutarse, y lo que se pidiera
/// enseguida podía adelantarse y encontrar el motor apagado. Si quedó uno anterior, lo reemplaza.
pub fn start_engine(log_level: u8, ca_file: Option<String>) -> Result<()> {
    let mut guard = STATE
        .lock()
        .map_err(|_| anyhow!("estado del motor corrupto"))?;
    guard.take();
    let (engine, events) = core::Engine::start(core::EngineConfig {
        log_level,
        ca_file: ca_file.map(Into::into),
        ..core::EngineConfig::default()
    })?;
    *guard = Some(State {
        engine,
        events: Some(events),
    });
    Ok(())
}

/// Los eventos del motor encendido, desde que arrancó. Una vez por arranque; termina al apagarlo
/// (y enseguida, si ya se apagó).
pub fn engine_events(sink: StreamSink<SipEvent>) {
    let Ok(Some(events)) = with_state(|s| Ok(s.events.take())) else {
        return;
    };
    let thread = thread::Builder::new()
        .name("sip-events".into())
        .spawn(move || {
            for ev in events {
                if sink.add(convert(ev)).is_err() {
                    break;
                }
            }
        });
    debug_assert!(thread.is_ok());
}

/// Cuelga todo y destruye el motor.
pub fn stop_engine() {
    if let Ok(mut guard) = STATE.lock() {
        guard.take();
    }
}

/// Añade una cuenta y empieza a registrarla. Devuelve su id (cambia cada vez que se añade).
pub fn register_account(account: SipAccount) -> Result<i32> {
    with_state(|s| {
        let id = s.engine.add_account(&core::AccountConfig {
            host: account.host,
            port: account.port,
            transport: match account.transport {
                SipTransport::Udp => core::Transport::Udp,
                SipTransport::Tcp => core::Transport::Tcp,
                SipTransport::Tls => core::Transport::Tls,
            },
            extension: account.extension,
            auth_user: account.auth_user,
            password: account.password,
            display_name: account.display_name,
            outbound_proxy: account.outbound_proxy,
            srtp: match account.srtp {
                SrtpPolicy::Disabled => core::SrtpMode::Disabled,
                SrtpPolicy::Optional => core::SrtpMode::Optional,
                SrtpPolicy::Mandatory => core::SrtpMode::Mandatory,
            },
            stun_server: account.stun_server,
        })?;
        Ok(id.0)
    })
}

/// Añade certificados de CA (PEM) de confianza para TLS sin reiniciar el motor.
pub fn add_trusted_ca(pem: String) -> Result<()> {
    with_state(|s| Ok(s.engine.add_trusted_ca(&pem)?))
}

/// Servidores DNS del sistema para SRV/NAPTR (Android). Direcciones IP.
pub fn set_dns_servers(servers: Vec<String>) -> Result<()> {
    with_state(|s| Ok(s.engine.set_dns_servers(&servers)?))
}

/// La red cambió: recrea los transportes y vuelve a registrar.
pub fn network_changed() -> Result<()> {
    with_state(|s| Ok(s.engine.network_changed()?))
}

/// Timbre de llamada entrante (escritorio; en móvil suena el sistema).
pub fn ring_start() -> Result<()> {
    with_state(|s| Ok(s.engine.ring_start()?))
}

pub fn ring_stop() -> Result<()> {
    with_state(|s| Ok(s.engine.ring_stop()?))
}

/// Quita la cuenta del motor (des-registra).
pub fn remove_account(account_id: i32) -> Result<()> {
    with_state(|s| Ok(s.engine.remove_account(core::AccountId(account_id))?))
}

pub fn refresh_registration(account_id: i32) -> Result<()> {
    with_state(|s| {
        Ok(s.engine
            .set_registration(core::AccountId(account_id), true)?)
    })
}

/// Llamada saliente por la cuenta `account_id`.
pub fn make_call(account_id: i32, destination: String) -> Result<i32> {
    with_state(|s| {
        Ok(s.engine
            .make_call(core::AccountId(account_id), &destination)?
            .0)
    })
}

/// Transferencia ciega de la llamada a `destination` (extensión, número o URI SIP).
pub fn transfer_call(account_id: i32, call_id: i32, destination: String) -> Result<()> {
    with_state(|s| {
        Ok(s.engine.transfer(
            core::AccountId(account_id),
            core::CallId(call_id),
            &destination,
        )?)
    })
}

pub fn answer_call(call_id: i32) -> Result<()> {
    with_state(|s| Ok(s.engine.answer(core::CallId(call_id))?))
}

pub fn hangup_call(call_id: i32) -> Result<()> {
    with_state(|s| Ok(s.engine.hangup(core::CallId(call_id))?))
}

pub fn reject_call(call_id: i32) -> Result<()> {
    with_state(|s| Ok(s.engine.reject(core::CallId(call_id))?))
}

pub fn set_hold(call_id: i32, hold: bool) -> Result<()> {
    with_state(|s| Ok(s.engine.set_hold(core::CallId(call_id), hold)?))
}

pub fn set_mute(call_id: i32, mute: bool) -> Result<()> {
    with_state(|s| Ok(s.engine.set_mute(core::CallId(call_id), mute)?))
}

pub fn send_dtmf(call_id: i32, digits: String) -> Result<()> {
    with_state(|s| Ok(s.engine.send_dtmf(core::CallId(call_id), &digits)?))
}

pub fn audio_devices() -> Result<Vec<AudioDeviceInfo>> {
    with_state(|s| {
        Ok(s.engine
            .audio_devices()?
            .into_iter()
            .map(|d| AudioDeviceInfo {
                index: d.index,
                name: d.name,
                inputs: d.inputs,
                outputs: d.outputs,
            })
            .collect())
    })
}

pub fn set_audio_devices(capture: i32, playback: i32) -> Result<()> {
    with_state(|s| Ok(s.engine.set_audio_devices(capture, playback)?))
}

fn convert(ev: core::Event) -> SipEvent {
    use core::Event as E;
    match ev {
        E::Registration { account, state } => match state {
            core::RegistrationState::Registered => SipEvent::Registration {
                account_id: account.0,
                state: RegState::Registered,
                code: 200,
                reason: String::new(),
            },
            core::RegistrationState::Unregistered => SipEvent::Registration {
                account_id: account.0,
                state: RegState::Unregistered,
                code: 200,
                reason: String::new(),
            },
            core::RegistrationState::Failed { code, reason } => SipEvent::Registration {
                account_id: account.0,
                state: RegState::Failed,
                code,
                reason,
            },
        },
        E::IncomingCall {
            account,
            call,
            remote,
            remote_name,
        } => SipEvent::IncomingCall {
            account_id: account.0,
            call_id: call.0,
            remote,
            remote_name,
        },
        E::CallState {
            call,
            state,
            code,
            reason,
            ..
        } => SipEvent::CallState {
            call_id: call.0,
            state: match state {
                core::CallState::Calling => CallStatus::Calling,
                core::CallState::Incoming => CallStatus::Incoming,
                core::CallState::Early => CallStatus::Early,
                core::CallState::Connecting => CallStatus::Connecting,
                core::CallState::Confirmed => CallStatus::Confirmed,
                core::CallState::Disconnected => CallStatus::Disconnected,
            },
            code,
            reason,
        },
        E::CallMedia {
            call,
            state,
            secure,
        } => SipEvent::CallMedia {
            call_id: call.0,
            state: match state {
                core::MediaState::None => MediaStatus::None,
                core::MediaState::Active => MediaStatus::Active,
                core::MediaState::LocalHold => MediaStatus::LocalHold,
                core::MediaState::RemoteHold => MediaStatus::RemoteHold,
                core::MediaState::Error => MediaStatus::Error,
            },
            secure,
        },
        E::Transport {
            connected,
            host,
            tls_error,
        } => SipEvent::Transport {
            connected,
            host,
            tls_error,
        },
        E::Log { level, message } => SipEvent::Log { level, message },
        E::TransferFailed { call, code, reason } => SipEvent::TransferFailed {
            call_id: call.0,
            code,
            reason,
        },
    }
}
