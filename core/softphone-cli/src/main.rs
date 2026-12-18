//! CLI de pruebas: registra una extensión por TLS y permite llamar/contestar desde la terminal.
//!
//! El secret se lee de `SOFTPHONE_SECRET` o se pide sin eco; nunca se pasa como argumento.

use std::io::{self, BufRead, Write};
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use std::thread;

use clap::Parser;
use softphone_core::{
    AccountConfig, AccountId, CallId, CallState, DEFAULT_TLS_PORT, Engine, EngineConfig, Event,
};

#[derive(Parser)]
#[command(about = "Softphone de pruebas (SIP/TLS + SRTP)")]
struct Args {
    /// Host del FreePBX (debe coincidir con el certificado TLS)
    #[arg(long)]
    host: String,
    /// Puerto TLS
    #[arg(long, default_value_t = DEFAULT_TLS_PORT)]
    port: u16,
    /// Extensión
    #[arg(long)]
    ext: String,
    /// Nombre visible
    #[arg(long)]
    name: Option<String>,
    /// Bundle PEM de CAs (por defecto, el del sistema)
    #[arg(long)]
    ca_file: Option<PathBuf>,
    /// Servidor STUN host:puerto
    #[arg(long)]
    stun: Option<String>,
    /// Nivel de log de pjsip (0-6; 4 muestra los mensajes SIP, ya redactados)
    #[arg(long, default_value_t = 3)]
    log_level: u8,
}

const HELP: &str = "\
Comandos:
  call <número>   llamar            answer          contestar
  hangup          colgar            reject          rechazar entrante
  hold | unhold   espera            mute | unmute   micrófono
  dtmf <dígitos>  enviar DTMF       devices         dispositivos de audio
  audio <in> <out> elegir dispositivos (índices; -1 = defecto)
  reregister      re-registrar      help            ayuda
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
        _ => rpassword::prompt_password(format!("Secret de la extensión {}: ", args.ext))?,
    };

    let (engine, events) = Engine::start(EngineConfig {
        ca_file: args.ca_file,
        stun_server: args.stun,
        log_level: args.log_level,
        ..EngineConfig::default()
    })?;

    let account = engine.add_account(&AccountConfig {
        host: args.host,
        port: args.port,
        extension: args.ext,
        password,
        display_name: args.name,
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
                    Event::CallState { call, state: CallState::Disconnected, .. } => {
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
        "reregister" => engine.set_registration(account, true)?,
        "devices" => {
            for d in engine.audio_devices()? {
                println!("  [{}] {} (in {}, out {})", d.index, d.name, d.inputs, d.outputs);
            }
        }
        "audio" => {
            let (Some(i), Some(o)) = (arg, arg2) else { return Err("uso: audio <in> <out>".into()) };
            engine.set_audio_devices(i.parse()?, o.parse()?)?;
        }
        "help" => println!("{HELP}"),
        _ => println!("comando desconocido; escribe help"),
    }
    Ok(())
}

fn print_event(ev: &Event, log_level: u8) {
    match ev {
        Event::Log { level, message } if *level <= log_level => println!("[pj{level}] {message}"),
        Event::Log { .. } => return,
        Event::Registration { state, .. } => println!("* registro: {state:?}"),
        Event::IncomingCall { call, remote, .. } => {
            println!("* LLAMADA ENTRANTE ({}) de {remote} — 'answer' o 'reject'", call.0)
        }
        Event::CallState { call, state, code, reason, .. } => {
            println!("* llamada {}: {state:?} ({code} {reason})", call.0)
        }
        Event::CallMedia { call, state, secure } => println!(
            "* audio llamada {}: {state:?} {}",
            call.0,
            if *secure { "[SRTP]" } else { "[SIN CIFRAR]" }
        ),
        Event::Transport { connected, host, tls_error } => println!(
            "* TLS {} {host}{}",
            if *connected { "conectado" } else { "desconectado" },
            tls_error.as_ref().map(|e| format!(" — certificado rechazado: {e}")).unwrap_or_default()
        ),
    }
    print!("> ");
    let _ = io::stdout().flush();
}
