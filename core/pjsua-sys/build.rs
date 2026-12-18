//! Compila el shim C y enlaza pjproject (estático) desde `third_party/build/<plataforma>`.
//!
//! Variables de entorno:
//! - `PJPROJECT_DIR`: prefijo de instalación de pjproject (por defecto se deduce del target).

use std::env;
use std::path::PathBuf;

fn main() {
    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap();
    let target_arch = env::var("CARGO_CFG_TARGET_ARCH").unwrap();
    let manifest_dir = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    let repo_root = manifest_dir.join("../..");

    println!("cargo:rerun-if-env-changed=PJPROJECT_DIR");
    println!("cargo:rerun-if-changed=src/shim.c");
    println!("cargo:rerun-if-changed=src/shim.h");

    let prefix = match env::var("PJPROJECT_DIR") {
        Ok(dir) => PathBuf::from(dir),
        Err(_) => {
            let platform = match (target_os.as_str(), target_arch.as_str()) {
                ("macos", "aarch64") => "macos-arm64",
                ("macos", "x86_64") => "macos-x86_64",
                (os, arch) => panic!(
                    "pjproject aún no se compila para {os}/{arch}; define PJPROJECT_DIR o añade un script en scripts/"
                ),
            };
            repo_root.join("third_party/build").join(platform)
        }
    };
    let include = prefix.join("include");
    let lib = prefix.join("lib");
    if !include.join("pjsua-lib/pjsua.h").exists() {
        panic!(
            "pjproject no encontrado en {}. Ejecuta scripts/build-pjproject-macos.sh",
            prefix.display()
        );
    }

    cc::Build::new()
        .file("src/shim.c")
        .include(&include)
        .define("PJ_AUTOCONF", "1")
        .define("PJ_IS_BIG_ENDIAN", "0")
        .define("PJ_IS_LITTLE_ENDIAN", "1")
        .flag_if_supported("-std=c11")
        .warnings(true)
        .compile("softphone_shim");

    // Las librerías de pjproject llevan el triple GNU como sufijo.
    let suffix = match (target_os.as_str(), target_arch.as_str()) {
        ("macos", "aarch64") => "-aarch64-apple-darwin",
        ("macos", "x86_64") => "-x86_64-apple-darwin",
        _ => "",
    };

    println!("cargo:rustc-link-search=native={}", lib.display());
    // Orden: de más alto a más bajo nivel.
    for name in [
        "pjsua", "pjsip-ua", "pjsip-simple", "pjsip", "pjmedia-codec", "pjmedia-videodev",
        "pjmedia-audiodev", "pjmedia", "pjnath", "pjlib-util", "srtp", "resample", "gsmcodec",
        "speex", "ilbccodec", "g7221codec", "pj",
    ] {
        println!("cargo:rustc-link-lib=static={name}{suffix}");
    }
    for name in ["opus", "ssl", "crypto"] {
        println!("cargo:rustc-link-lib=static={name}");
    }

    // pjlib incluye código C++ (atomic_queue.cpp).
    if matches!(target_os.as_str(), "macos" | "ios") {
        println!("cargo:rustc-link-lib=c++");
    }

    if target_os == "macos" {
        for fw in ["CoreAudio", "CoreServices", "AudioUnit", "AudioToolbox", "Foundation", "AppKit", "Security"] {
            println!("cargo:rustc-link-lib=framework={fw}");
        }
    }

    println!("cargo:include={}", include.display());
}
