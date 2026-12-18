//! Compila el shim C y enlaza baresip, libre, Opus y OpenSSL (estáticos) desde
//! `third_party/build/<plataforma>`.
//!
//! La carpeta de plataforma se deduce del target de Rust (ver `platform_dir`); los scripts
//! de `scripts/` la generan. Variables de entorno:
//! - `NATIVE_DEPS_DIR`: prefijo de instalación de las dependencias (sustituye a la deducción).

use std::env;
use std::path::PathBuf;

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

fn main() {
    let target = env::var("TARGET").unwrap();
    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap();
    let manifest_dir = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    let repo_root = manifest_dir.join("../..");

    println!("cargo:rerun-if-env-changed=NATIVE_DEPS_DIR");
    println!("cargo:rerun-if-changed=src/shim.c");
    println!("cargo:rerun-if-changed=src/shim.h");

    let prefix = match env::var("NATIVE_DEPS_DIR") {
        Ok(dir) => PathBuf::from(dir),
        Err(_) => {
            let dir = platform_dir(&target).unwrap_or_else(|| {
                panic!("target {target} sin soporte; define NATIVE_DEPS_DIR o añade un script en scripts/")
            });
            repo_root.join("third_party/build").join(dir)
        }
    };
    let include = prefix.join("include");
    let lib = prefix.join("lib");
    if !include.join("baresip.h").exists() {
        panic!(
            "baresip no encontrado en {} para {target}. Ejecuta scripts/build-deps-<plataforma>.sh",
            prefix.display()
        );
    }
    println!("cargo:rerun-if-changed={}", lib.display());
    println!(
        "cargo:rerun-if-changed={}",
        lib.join("baresip-defines.txt").display()
    );

    // Mismas -D con las que se compiló baresip/libre (las guarda scripts/lib-deps.sh):
    // cambian el layout de algunas structs, así que el shim debe usar exactamente esas.
    let defines_file = lib.join("baresip-defines.txt");
    let defines = std::fs::read_to_string(&defines_file).unwrap_or_else(|e| {
        panic!(
            "{}: {e}. Recompila las dependencias",
            defines_file.display()
        )
    });
    let mut build = cc::Build::new();
    build
        .file("src/shim.c")
        .include(&include)
        .include(include.join("re"));
    for def in defines.lines().map(str::trim).filter(|d| !d.is_empty()) {
        // En Windows (compile_commands de MSVC) las comillas vienen escapadas: \"x\" -> "x".
        let def = def.replace("\\\"", "\"");
        match def.split_once('=') {
            Some((k, v)) => build.define(k, v),
            None => build.define(&def, None),
        };
    }
    build
        .flag_if_supported("-std=c11")
        // MSVC: C11 para <threads.h> (hilos de libre).
        .flag_if_supported("/std:c11")
        .warnings(true)
        .compile("softphone_shim");

    println!("cargo:rustc-link-search=native={}", lib.display());
    // Orden: de más alto a más bajo nivel.
    for name in ["baresip", "re", "opus", "ssl", "crypto"] {
        println!("cargo:rustc-link-lib=static={name}");
    }

    let frameworks: &[&str] = match target_os.as_str() {
        "macos" => &[
            "CoreAudio",
            "AudioToolbox",
            "CoreFoundation",
            "SystemConfiguration",
            "Security",
        ],
        "ios" => &[
            "AVFoundation",
            "AudioToolbox",
            "CoreAudio",
            "CoreFoundation",
            "SystemConfiguration",
            "Security",
        ],
        _ => &[],
    };
    for fw in frameworks {
        println!("cargo:rustc-link-lib=framework={fw}");
    }
    match target_os.as_str() {
        "macos" | "ios" => println!("cargo:rustc-link-lib=resolv"),
        "android" => {
            for l in ["aaudio", "log", "m"] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        "linux" => {
            // dl: OpenSSL estático lo usa con glibc < 2.34 (después está en libc).
            for l in ["pulse", "pthread", "dl", "m", "resolv"] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        "windows" => {
            for l in [
                "ws2_32", "iphlpapi", "ole32", "winmm", "crypt32", "advapi32", "user32", "bcrypt",
                "dnsapi", "qwave", "shell32",
            ] {
                println!("cargo:rustc-link-lib={l}");
            }
        }
        _ => {}
    }

    println!("cargo:include={}", include.display());
}
