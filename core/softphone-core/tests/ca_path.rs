//! Motor real: el archivo de CAs en una carpeta con tildes. En Windows, `fopen` lee la ruta en la
//! codificación ANSI del sistema y no la encuentra. `scripts/build-windows.sh` corre
//! esta prueba en Windows; en macOS y Linux pasa también sin el arreglo.

use softphone_core::{Engine, EngineConfig, Event};
use std::path::{Path, PathBuf};
use std::time::Duration;
use std::{env, fs, process};

/// Enciende el motor con esa CA y devuelve si libre no pudo cargarla (solo lo dice en el log).
fn ca_load_failed(ca_file: PathBuf) -> bool {
    let (engine, events) = Engine::start(EngineConfig {
        ca_file: Some(ca_file),
        log_level: 4,
        ..Default::default()
    })
    .expect("el motor no encendió");
    let mut failed = false;
    while let Ok(event) = events.recv_timeout(Duration::from_millis(500)) {
        if let Event::Log { message, .. } = event {
            failed |= message.contains("tls_add_ca() failed");
        }
    }
    drop(engine);
    failed
}

// Un solo test: solo puede haber un motor por proceso.
#[test]
fn ca_file_in_a_folder_with_accents() {
    let dir = env::temp_dir().join(format!("softphone-{} José ñ 電話", process::id()));
    fs::create_dir_all(&dir).unwrap();
    let good = dir.join("cacert.pem");
    let bundle = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app/assets/certs/cacert.pem");
    fs::copy(bundle, &good).unwrap();
    let bad = dir.join("no-es-una-ca.pem");
    fs::write(&bad, "x").unwrap();

    let good_failed = ca_load_failed(good);
    // Control: si la CA no carga, se nota.
    let bad_failed = ca_load_failed(bad);
    fs::remove_dir_all(&dir).unwrap();

    assert!(
        !good_failed,
        "no se cargaron las CAs de una carpeta con tildes"
    );
    assert!(bad_failed, "la prueba ya no detecta una CA que no carga");
}
