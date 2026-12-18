//! Compila el shim C y enlaza pjproject (estático) desde `third_party/build/<plataforma>`.
//!
//! La carpeta de plataforma se deduce del target de Rust (ver `platform_dir`); los scripts
//! de `scripts/` la generan. Variables de entorno:
//! - `PJPROJECT_DIR`: prefijo de instalación de pjproject (sustituye a la deducción).

use std::env;
use std::path::{Path, PathBuf};

/// Target de Rust -> carpeta en `third_party/build`.
fn platform_dir(target: &str) -> Option<&'static str> {
    Some(match target {
        "aarch64-apple-darwin" => "macos-arm64",
        "x86_64-apple-darwin" => "macos-x86_64",
        "aarch64-apple-ios" => "ios-arm64",
        "aarch64-apple-ios-sim" => "iossim-arm64",
        "x86_64-apple-ios" => "iossim-x86_64",
        "aarch64-linux-android" => "android-arm64-v8a",
        "armv7-linux-androideabi" => "android-armeabi-v7a",
        "x86_64-linux-android" => "android-x86_64",
        "i686-linux-android" => "android-x86",
        "x86_64-unknown-linux-gnu" => "linux-x86_64",
        "aarch64-unknown-linux-gnu" => "linux-arm64",
        "x86_64-pc-windows-msvc" => "windows-x86_64",
        "aarch64-pc-windows-msvc" => "windows-arm64",
        _ => return None,
    })
}

/// pjproject nombra sus librerías `lib<nombre>-<triple GNU>.a`; el triple varía por plataforma,
/// así que lo deducimos de `libpj-*.a`.
fn pj_suffix(lib: &Path) -> String {
    let entries = std::fs::read_dir(lib).unwrap_or_else(|e| panic!("no se puede leer {}: {e}", lib.display()));
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if let Some(rest) = name.strip_prefix("libpj-").and_then(|r| r.strip_suffix(".a")) {
            return format!("-{rest}");
        }
        if name == "libpj.a" || name == "pj.lib" {
            return String::new();
        }
    }
    panic!("no se encontró libpj en {}", lib.display());
}

fn main() {
    let target = env::var("TARGET").unwrap();
    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap();
    let manifest_dir = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    let repo_root = manifest_dir.join("../..");

    println!("cargo:rerun-if-env-changed=PJPROJECT_DIR");
    println!("cargo:rerun-if-changed=src/shim.c");
    println!("cargo:rerun-if-changed=src/shim.h");

    let prefix = match env::var("PJPROJECT_DIR") {
        Ok(dir) => PathBuf::from(dir),
        Err(_) => {
            let dir = platform_dir(&target).unwrap_or_else(|| {
                panic!("target {target} sin soporte; define PJPROJECT_DIR o añade un script en scripts/")
            });
            repo_root.join("third_party/build").join(dir)
        }
    };
    let include = prefix.join("include");
    let lib = prefix.join("lib");
    if !include.join("pjsua-lib/pjsua.h").exists() {
        panic!(
            "pjproject no encontrado en {} para {target}. Ejecuta el script de scripts/ de esa plataforma",
            prefix.display()
        );
    }
    println!("cargo:rerun-if-changed={}", lib.display());

    cc::Build::new()
        .file("src/shim.c")
        .include(&include)
        .define("PJ_AUTOCONF", "1")
        .define("PJ_IS_BIG_ENDIAN", "0")
        .define("PJ_IS_LITTLE_ENDIAN", "1")
        .flag_if_supported("-std=c11")
        .warnings(true)
        .compile("softphone_shim");

    let suffix = pj_suffix(&lib);
    println!("cargo:rustc-link-search=native={}", lib.display());
    // Orden: de más alto a más bajo nivel.
    for name in [
        "pjsua", "pjsip-ua", "pjsip-simple", "pjsip", "pjmedia-codec", "pjmedia-videodev",
        "pjmedia-audiodev", "pjmedia", "pjnath", "pjlib-util", "srtp", "resample", "gsmcodec",
        "speex", "ilbccodec", "g7221codec", "pj",
    ] {
        if lib.join(format!("lib{name}{suffix}.a")).exists() || lib.join(format!("{name}{suffix}.lib")).exists() {
            println!("cargo:rustc-link-lib=static={name}{suffix}");
        }
    }
    for name in ["opus", "ssl", "crypto"] {
        println!("cargo:rustc-link-lib=static={name}");
    }

    // Dependencias del sistema. pjlib incluye código C++ (atomic_queue.cpp).
    let frameworks: &[&str] = match target_os.as_str() {
        "macos" => &["CoreAudio", "CoreServices", "AudioUnit", "AudioToolbox", "Foundation", "AppKit", "Security"],
        "ios" => &[
            "AVFoundation", "AudioToolbox", "CFNetwork", "CoreAudio", "CoreFoundation", "Foundation", "UIKit",
            "Security",
        ],
        _ => &[],
    };
    for fw in frameworks {
        println!("cargo:rustc-link-lib=framework={fw}");
    }
    match target_os.as_str() {
        "macos" | "ios" => println!("cargo:rustc-link-lib=c++"),
        "android" => {
            for l in ["c++_static", "c++abi", "OpenSLES", "log"] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        "linux" => {
            for l in ["stdc++", "asound", "uuid", "pthread", "m"] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        "windows" => {
            for l in ["ws2_32", "iphlpapi", "ole32", "winmm", "crypt32", "advapi32", "user32", "bcrypt"] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        _ => {}
    }

    println!("cargo:include={}", include.display());
}
