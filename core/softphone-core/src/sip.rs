//! Validación y construcción de URIs SIP, y redacción de logs.
//!
//! Todo lo que el usuario escribe pasa por aquí antes de llegar a pjsua, para que no
//! pueda inyectar parámetros o cabeceras en un URI.

use crate::Error;

/// Puerto SIP/TLS por defecto.
pub const DEFAULT_TLS_PORT: u16 = 5061;

/// Valida un host (nombre DNS, IPv4 o IPv6 entre corchetes).
pub fn validate_host(host: &str) -> Result<(), Error> {
    let ok = if let Some(inner) = host.strip_prefix('[').and_then(|h| h.strip_suffix(']')) {
        !inner.is_empty() && inner.chars().all(|c| c.is_ascii_hexdigit() || c == ':' || c == '.')
    } else {
        !host.is_empty()
            && host.len() <= 253
            && !host.starts_with(['.', '-'])
            && !host.ends_with(['.', '-'])
            && host.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-')
    };
    if ok { Ok(()) } else { Err(Error::Invalid(format!("host inválido: {host:?}"))) }
}

/// Valida una extensión / usuario SIP.
pub fn validate_user(user: &str) -> Result<(), Error> {
    let ok = !user.is_empty()
        && user.len() <= 64
        && user.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '.' | '-' | '+'));
    if ok { Ok(()) } else { Err(Error::Invalid(format!("extensión inválida: {user:?}"))) }
}

/// Quita comillas, barras invertidas y caracteres de control de un nombre visible.
pub fn sanitize_display_name(name: &str) -> String {
    name.chars()
        .filter(|c| !c.is_control() && *c != '"' && *c != '\\')
        .collect::<String>()
        .trim()
        .to_owned()
}

/// `sip:host:port;transport=tls` (registrar).
pub fn registrar_uri(host: &str, port: u16) -> String {
    format!("sip:{host}:{port};transport=tls")
}

/// `sip:host:port;transport=tls;lr` (outbound proxy: fuerza TLS en todas las peticiones).
pub fn proxy_uri(host: &str, port: u16) -> String {
    format!("sip:{host}:{port};transport=tls;lr")
}

/// `"Nombre" <sip:ext@host>` o `<sip:ext@host>`.
pub fn identity_uri(user: &str, host: &str, display_name: Option<&str>) -> String {
    match display_name.map(sanitize_display_name).filter(|n| !n.is_empty()) {
        Some(name) => format!("\"{name}\" <sip:{user}@{host}>"),
        None => format!("<sip:{user}@{host}>"),
    }
}

/// Convierte lo que marca el usuario en un URI de destino.
///
/// Acepta números (se ignoran espacios, guiones, puntos y paréntesis; se permiten `*`, `#`
/// y `+` inicial) o un URI `sip:` con caracteres seguros.
pub fn dial_uri(dest: &str, host: &str) -> Result<String, Error> {
    let dest = dest.trim();
    if let Some(rest) = dest.strip_prefix("sip:") {
        let safe = !rest.is_empty()
            && rest.len() <= 128
            && rest.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_' | '+' | '@' | '*' | '#'));
        let one_at = rest.matches('@').count() <= 1;
        return if safe && one_at {
            Ok(if rest.contains('@') { format!("sip:{rest}") } else { format!("sip:{rest}@{host}") })
        } else {
            Err(Error::Invalid(format!("destino inválido: {dest:?}")))
        };
    }

    let number: String = dest.chars().filter(|c| !matches!(c, ' ' | '-' | '.' | '(' | ')')).collect();
    let valid = !number.is_empty()
        && number.len() <= 32
        && number.char_indices().all(|(i, c)| c.is_ascii_digit() || c == '*' || c == '#' || (c == '+' && i == 0));
    if valid {
        Ok(format!("sip:{number}@{host}"))
    } else {
        Err(Error::Invalid(format!("número inválido: {dest:?}")))
    }
}

/// Valida dígitos DTMF.
pub fn validate_dtmf(digits: &str) -> Result<(), Error> {
    let ok = !digits.is_empty()
        && digits.len() <= 32
        && digits.chars().all(|c| c.is_ascii_digit() || matches!(c, '*' | '#' | 'A'..='D' | 'a'..='d'));
    if ok { Ok(()) } else { Err(Error::Invalid(format!("DTMF inválido: {digits:?}"))) }
}

/// Redacta credenciales y claves SRTP de una línea (o bloque) de log.
pub fn redact_log(message: &str) -> String {
    const SECRET_HEADERS: [&str; 2] = ["authorization:", "proxy-authorization:"];
    let mut out = String::with_capacity(message.len());
    for (i, line) in message.split('\n').enumerate() {
        if i > 0 {
            out.push('\n');
        }
        let trimmed = line.trim_start();
        let lower = trimmed.to_ascii_lowercase();
        if let Some(h) = SECRET_HEADERS.iter().find(|h| lower.starts_with(*h)) {
            out.push_str(&line[..line.len() - trimmed.len()]);
            out.push_str(&trimmed[..h.len()]);
            out.push_str(" <redacted>");
            if line.ends_with('\r') {
                out.push('\r');
            }
        } else if lower.starts_with("a=crypto:") {
            out.push_str(&line[..line.len() - trimmed.len()]);
            out.push_str("a=crypto:<redacted>");
            if line.ends_with('\r') {
                out.push('\r');
            }
        } else {
            out.push_str(line);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dial_numbers() {
        assert_eq!(dial_uri("1001", "pbx.example.com").unwrap(), "sip:1001@pbx.example.com");
        assert_eq!(dial_uri(" (02) 600-1234 ", "pbx").unwrap(), "sip:026001234@pbx");
        assert_eq!(dial_uri("+593991234567", "pbx").unwrap(), "sip:+593991234567@pbx");
        assert_eq!(dial_uri("*97", "pbx").unwrap(), "sip:*97@pbx");
        assert!(dial_uri("12+3", "pbx").is_err());
        assert!(dial_uri("", "pbx").is_err());
        assert!(dial_uri("1001>;evil", "pbx").is_err());
        assert!(dial_uri("abc", "pbx").is_err());
    }

    #[test]
    fn dial_sip_uris() {
        assert_eq!(dial_uri("sip:1001", "pbx").unwrap(), "sip:1001@pbx");
        assert_eq!(dial_uri("sip:bob@other.net", "pbx").unwrap(), "sip:bob@other.net");
        assert!(dial_uri("sip:bob@x@y", "pbx").is_err());
        assert!(dial_uri("sip:bob;transport=udp", "pbx").is_err());
        assert!(dial_uri("sip:bob?X-Evil=1", "pbx").is_err());
    }

    #[test]
    fn hosts_and_users() {
        assert!(validate_host("pbx.nethome.ec").is_ok());
        assert!(validate_host("10.0.0.1").is_ok());
        assert!(validate_host("[2001:db8::1]").is_ok());
        assert!(validate_host("pbx;transport=udp").is_err());
        assert!(validate_host("-pbx").is_err());
        assert!(validate_host("").is_err());
        assert!(validate_user("1001").is_ok());
        assert!(validate_user("10 01").is_err());
        assert!(validate_user("1001@x").is_err());
    }

    #[test]
    fn identity() {
        assert_eq!(identity_uri("1001", "pbx", Some("Ana \"La\" Pérez")), "\"Ana La Pérez\" <sip:1001@pbx>");
        assert_eq!(identity_uri("1001", "pbx", Some("  ")), "<sip:1001@pbx>");
        assert_eq!(identity_uri("1001", "pbx", None), "<sip:1001@pbx>");
    }

    #[test]
    fn dtmf() {
        assert!(validate_dtmf("123*#A").is_ok());
        assert!(validate_dtmf("12x").is_err());
        assert!(validate_dtmf("").is_err());
    }

    #[test]
    fn redaction() {
        let msg = "REGISTER sip:pbx SIP/2.0\r\nAuthorization: Digest username=\"1001\", response=\"abc\"\r\nVia: x\r\n\r\nm=audio 4000 RTP/SAVP 0\r\na=crypto:1 AES_CM_128_HMAC_SHA1_80 inline:SECRETKEY\r\n";
        let out = redact_log(msg);
        assert!(!out.contains("response=\"abc\""));
        assert!(!out.contains("SECRETKEY"));
        assert!(out.contains("Authorization: <redacted>\r\n"));
        assert!(out.contains("a=crypto:<redacted>\r\n"));
        assert!(out.contains("Via: x"));
        assert!(redact_log("proxy-authorization: Digest x").ends_with("<redacted>"));
    }
}
