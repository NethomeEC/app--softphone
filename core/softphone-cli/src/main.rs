//! CLI de pruebas: registra una cuenta SIP y permite llamar/contestar desde la terminal.
//!
//! La contraseña se lee de `SOFTPHONE_SECRET` o se pide sin eco; nunca se pasa como argumento.

use std::io::{self, BufRead, Write};
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use std::thread;

use clap::{Parser, ValueEnum};
use softphone_core::{
    AccountConfig, AccountId, CallId, CallState, Engine, EngineConfig, Event, SrtpMode, Transport,
};

#[derive(Clone, Copy, ValueEnum)]
enum TransportArg {
    Udp,
    Tcp,
    Tls,
}

#[derive(Clone, Copy, ValueEnum)]
enum SrtpArg {
    Off,
    Optional,
    Mandatory,
}

#[derive(Parser)]
#[command(about = "Softphone de pruebas (SIP sobre UDP/TCP/TLS, SRTP configurable)")]
struct Args {
    /// Dominio o servidor SIP (con TLS debe coincidir con el certificado)
    #[arg(long)]
    host: String,
    /// Puerto (0 = el del transporte / DNS SRV)
    #[arg(long, default_value_t = 0)]
    port: u16,
    /// Transporte de la señalización
    #[arg(long, value_enum, default_value_t = TransportArg::Tls)]
    transport: TransportArg,
    /// Cifrado del audio (por defecto: obligatorio con TLS, opcional con UDP/TCP)
    #[arg(long, value_enum)]
    srtp: Option<SrtpArg>,
    /// Extensión / usuario
    #[arg(long)]
    ext: String,
    /// Usuario de autenticación, si es distinto de la extensión
    #[arg(long)]
    auth_user: Option<String>,
    /// Proxy de salida host[:puerto]
    #[arg(long)]
    proxy: Option<String>,
    /// Nombre visible
    #[arg(long)]
    name: Option<String>,
    /// Bundle PEM de CAs (por defecto, el del sistema)
    #[arg(long)]
    ca_file: Option<PathBuf>,
    /// Servidor STUN host:puerto
    #[arg(long)]
    stun: Option<String>,
    /// Nivel de log (0-5; 5 muestra los mensajes SIP, ya redactados)
    #[arg(long, default_value_t = 3)]
    log_level: u8,
}

const HELP: &str = "\
Comandos:
  call <número>   llamar            answer          contestar
  hangup          colgar            reject          rechazar entrante
  hold | unhold   espera            mute | unmute   micrófono
  dtmf <dígitos>  enviar DTMF       devices         dispositivos de audio
  transfer <número> transferir (ciega)
  audio <in> <out> elegir dispositivos (índices; -1 = defecto)
  reregister      re-registrar      help            ayuda
  ring | stopring probar el timbre
  quit            salir";

fn main() {
    let args = Args::parse();
    if let Err(e) = run(args) {
        eprintln!("error: {e}");
        std::process::exit(1);
    }
}

fn run(args: Args) -> Result<(), Box<dyn std::error::Error>> {
    let password = match std::env::var("SOFTPHONE_SECRET") {
        Ok(s) if !s.is_empty() => s,
        _ => rpassword::prompt_password(format!("Contraseña de {}: ", args.ext))?,
    };

    let (engine, events) = Engine::start(EngineConfig {
        ca_file: args.ca_file,
        log_level: args.log_level,
        ..EngineConfig::default()
    })?;

    let transport = match args.transport {
        TransportArg::Udp => Transport::Udp,
        TransportArg::Tcp => Transport::Tcp,
        TransportArg::Tls => Transport::Tls,
    };
    let srtp = match (args.srtp, transport) {
        (Some(SrtpArg::Off), _) => SrtpMode::Disabled,
        (Some(SrtpArg::Optional), _) => SrtpMode::Optional,
        (Some(SrtpArg::Mandatory), _) | (None, Transport::Tls) => SrtpMode::Mandatory,
        (None, _) => SrtpMode::Optional,
    };
    let account = engine.add_account(&AccountConfig {
        host: args.host,
        port: args.port,
        transport,
        extension: args.ext,
        auth_user: args.auth_user,
        password,
        display_name: args.name,
        outbound_proxy: args.proxy,
        srtp,
        stun_server: args.stun,
    })?;

    // Llamada "actual": la última entrante o saliente que no ha terminado.
    let current: Arc<Mutex<Option<CallId>>> = Arc::default();
    let log_level = args.log_level;
    {
        let current = Arc::clone(&current);
        thread::spawn(move || {
            for ev in events {
                print_event(&ev, log_level);
                match ev {
                    Event::IncomingCall { call, .. } => *current.lock().unwrap() = Some(call),
                    Event::CallState {
                        call,
                        state: CallState::Disconnected,
                        ..
                    } => {
                        let mut cur = current.lock().unwrap();
                        if *cur == Some(call) {
                            *cur = None;
                        }
                    }
                    _ => {}
                }
            }
        });
    }

    println!("{HELP}");
    let stdin = io::stdin();
    loop {
        print!("> ");
        io::stdout().flush()?;
        let mut line = String::new();
        if stdin.lock().read_line(&mut line)? == 0 {
            break;
        }
        let mut parts = line.split_whitespace();
        let Some(cmd) = parts.next() else { continue };
        let arg = parts.next();
        if cmd == "quit" || cmd == "exit" {
            break;
        }
        if let Err(e) = command(&engine, account, &current, cmd, arg, parts.next()) {
            println!("! {e}");
        }
    }
    Ok(())
}

fn command(
    engine: &Engine,
    account: AccountId,
    current: &Mutex<Option<CallId>>,
    cmd: &str,
    arg: Option<&str>,
    arg2: Option<&str>,
) -> Result<(), Box<dyn std::error::Error>> {
    let call = || current.lock().unwrap().ok_or("no hay llamada activa");
    match cmd {
        "call" => {
            let id = engine.make_call(account, arg.ok_or("uso: call <número>")?)?;
            *current.lock().unwrap() = Some(id);
        }
        "answer" => engine.answer(call()?)?,
        "hangup" => engine.hangup(call()?)?,
        "reject" => engine.reject(call()?)?,
        "hold" => engine.set_hold(call()?, true)?,
        "unhold" => engine.set_hold(call()?, false)?,
        "mute" => engine.set_mute(call()?, true)?,
        "unmute" => engine.set_mute(call()?, false)?,
        "dtmf" => engine.send_dtmf(call()?, arg.ok_or("uso: dtmf <dígitos>")?)?,
        "transfer" => engine.transfer(account, call()?, arg.ok_or("uso: transfer <número>")?)?,
        "reregister" => engine.set_registration(account, true)?,
        "ring" => engine.ring_start()?,
        "stopring" => engine.ring_stop()?,
        "devices" => {
            for d in engine.audio_devices()? {
                println!(
                    "  [{}] {} (in {}, out {})",
                    d.index, d.name, d.inputs, d.outputs
                );
            }
        }
        "audio" => {
            let (Some(i), Some(o)) = (arg, arg2) else {
                return Err("uso: audio <in> <out>".into());
            };
            engine.set_audio_devices(i.parse()?, o.parse()?)?;
        }
        "help" => println!("{HELP}"),
        _ => println!("comando desconocido; escribe help"),
    }
    Ok(())
}

fn print_event(ev: &Event, log_level: u8) {
    match ev {
        Event::Log { level, message } if *level <= log_level => println!("[log{level}] {message}"),
        Event::Log { .. } => return,
        Event::Registration { state, .. } => println!("* registro: {state:?}"),
        Event::IncomingCall { call, remote, .. } => {
            println!(
                "* LLAMADA ENTRANTE ({}) de {remote} — 'answer' o 'reject'",
                call.0
            )
        }
        Event::CallState {
            call,
            state,
            code,
            reason,
            ..
        } => {
            println!("* llamada {}: {state:?} ({code} {reason})", call.0)
        }
        Event::CallMedia {
            call,
            state,
            secure,
        } => println!(
            "* audio llamada {}: {state:?} {}",
            call.0,
            if *secure { "[SRTP]" } else { "[SIN CIFRAR]" }
        ),
        Event::Transport {
            connected,
            host,
            tls_error,
        } => println!(
            "* TLS {} {host}{}",
            if *connected {
                "conectado"
            } else {
                "desconectado"
            },
            tls_error
                .as_ref()
                .map(|e| format!(" — certificado rechazado: {e}"))
                .unwrap_or_default()
        ),
        Event::TransferFailed { call, code, reason } => {
            println!("* transferencia fallida ({}): {code} {reason}", call.0)
        }
    }
    print!("> ");
    let _ = io::stdout().flush();
}
