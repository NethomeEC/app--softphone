//! Validación y construcción de URIs SIP, y redacción de logs.
//!
//! Todo lo que el usuario escribe pasa por aquí antes de llegar a baresip, para que no
//! pueda inyectar parámetros o cabeceras en un URI ni en la cadena de cuenta.

use crate::{AccountConfig, Error, SrtpMode, Transport};

/// Puerto SIP/TLS por defecto.
pub const DEFAULT_TLS_PORT: u16 = 5061;
/// Puerto SIP/UDP y SIP/TCP por defecto.
pub const DEFAULT_SIP_PORT: u16 = 5060;

/// Valida un host (nombre DNS, IPv4 o IPv6 entre corchetes).
pub fn validate_host(host: &str) -> Result<(), Error> {
    let ok = if let Some(inner) = host.strip_prefix('[').and_then(|h| h.strip_suffix(']')) {
        !inner.is_empty()
            && inner
                .chars()
                .all(|c| c.is_ascii_hexdigit() || c == ':' || c == '.')
    } else {
        !host.is_empty()
            && host.len() <= 253
            && !host.starts_with(['.', '-'])
            && !host.ends_with(['.', '-'])
            && host
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-')
    };
    if ok {
        Ok(())
    } else {
        Err(Error::Invalid(format!("host inválido: {host:?}")))
    }
}

/// Valida una extensión / usuario SIP.
pub fn validate_user(user: &str) -> Result<(), Error> {
    let ok = !user.is_empty()
        && user.len() <= 64
        && user
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '.' | '-' | '+'));
    if ok {
        Ok(())
    } else {
        Err(Error::Invalid(format!("extensión inválida: {user:?}")))
    }
}

/// Quita comillas, barras invertidas y caracteres de control de un nombre visible.
pub fn sanitize_display_name(name: &str) -> String {
    name.chars()
        .filter(|c| !c.is_control() && *c != '"' && *c != '\\')
        .collect::<String>()
        .trim()
        .to_owned()
}

/// Valida `host` o `host:puerto` (IPv6 entre corchetes).
pub fn validate_host_port(value: &str) -> Result<(), Error> {
    let (host, port) = split_host_port(value);
    validate_host(host)?;
    match port {
        None => Ok(()),
        Some(p) if p.parse::<u16>().is_ok_and(|p| p > 0) => Ok(()),
        Some(_) => Err(Error::Invalid(format!("puerto inválido: {value:?}"))),
    }
}

fn split_host_port(value: &str) -> (&str, Option<&str>) {
    if value.starts_with('[') {
        return match value.find(']') {
            Some(end) => (&value[..=end], value[end + 1..].strip_prefix(':')),
            None => (value, None),
        };
    }
    match value.rsplit_once(':') {
        Some((h, p)) if !h.contains(':') => (h, Some(p)),
        _ => (value, None),
    }
}

/// `host` o `host:puerto`; puerto 0 = sin puerto (se resuelve por DNS SRV/NAPTR).
pub fn host_port(host: &str, port: u16) -> String {
    if port == 0 {
        host.to_owned()
    } else {
        format!("{host}:{port}")
    }
}

/// `"Nombre" <uri>` o `<uri>`.
pub fn identity(uri: &str, display_name: Option<&str>) -> String {
    match display_name
        .map(sanitize_display_name)
        .filter(|n| !n.is_empty())
    {
        Some(name) => format!("\"{name}\" <{uri}>"),
        None => format!("<{uri}>"),
    }
}

/// Intervalo de registro: en UDP corto para mantener abierto el NAT.
pub fn registration_interval(transport: Transport) -> u32 {
    match transport {
        Transport::Udp => 90,
        Transport::Tcp | Transport::Tls => 300,
    }
}

/// Cadena de cuenta de baresip (sin contraseña), validando cada campo.
///
/// `"Nombre" <sip:ext@host:puerto;transport=tls>;regint=300;mediaenc=srtp-mand;...`
pub fn account_aor(cfg: &AccountConfig) -> Result<String, Error> {
    let host = cfg.host.trim();
    validate_host(host)?;
    validate_user(&cfg.extension)?;
    let tp = cfg.transport.param();
    let uri = format!(
        "sip:{}@{};transport={tp}",
        cfg.extension,
        host_port(host, cfg.port)
    );
    let mut aor = identity(&uri, cfg.display_name.as_deref());
    aor.push_str(&format!(";regint={}", registration_interval(cfg.transport)));
    aor.push_str(";dtmfmode=auto;answermode=manual");
    if let Some(user) = cfg
        .auth_user
        .as_deref()
        .map(str::trim)
        .filter(|u| !u.is_empty())
    {
        validate_user(user)?;
        aor.push_str(&format!(";auth_user={user}"));
    }
    if let Some(proxy) = cfg
        .outbound_proxy
        .as_deref()
        .map(str::trim)
        .filter(|p| !p.is_empty())
    {
        validate_host_port(proxy)?;
        aor.push_str(&format!(";outbound=\"sip:{proxy};transport={tp}\""));
    }
    match cfg.srtp {
        SrtpMode::Mandatory => aor.push_str(";mediaenc=srtp-mand"),
        SrtpMode::Optional => aor.push_str(";mediaenc=srtp"),
        SrtpMode::Disabled => {}
    }
    if let Some(stun) = cfg
        .stun_server
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        validate_host_port(stun)?;
        aor.push_str(&format!(";medianat=stun;stunserver=\"stun:{stun}\""));
    }
    Ok(aor)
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
            && rest.chars().all(|c| {
                c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_' | '+' | '@' | '*' | '#')
            });
        let one_at = rest.matches('@').count() <= 1;
        return if safe && one_at {
            Ok(if rest.contains('@') {
                format!("sip:{rest}")
            } else {
                format!("sip:{rest}@{host}")
            })
        } else {
            Err(Error::Invalid(format!("destino inválido: {dest:?}")))
        };
    }

    let number: String = dest
        .chars()
        .filter(|c| !matches!(c, ' ' | '-' | '.' | '(' | ')'))
        .collect();
    let valid = !number.is_empty()
        && number.len() <= 32
        && number
            .char_indices()
            .all(|(i, c)| c.is_ascii_digit() || c == '*' || c == '#' || (c == '+' && i == 0));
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
        && digits
            .chars()
            .all(|c| c.is_ascii_digit() || matches!(c, '*' | '#' | 'A'..='D' | 'a'..='d'));
    if ok {
        Ok(())
    } else {
        Err(Error::Invalid(format!("DTMF inválido: {digits:?}")))
    }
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
        assert_eq!(
            dial_uri("1001", "pbx.example.com").unwrap(),
            "sip:1001@pbx.example.com"
        );
        assert_eq!(
            dial_uri(" (02) 600-1234 ", "pbx").unwrap(),
            "sip:026001234@pbx"
        );
        assert_eq!(
            dial_uri("+593991234567", "pbx").unwrap(),
            "sip:+593991234567@pbx"
        );
        assert_eq!(dial_uri("*97", "pbx").unwrap(), "sip:*97@pbx");
        assert!(dial_uri("12+3", "pbx").is_err());
        assert!(dial_uri("", "pbx").is_err());
        assert!(dial_uri("1001>;evil", "pbx").is_err());
        assert!(dial_uri("abc", "pbx").is_err());
    }

    #[test]
    fn dial_sip_uris() {
        assert_eq!(dial_uri("sip:1001", "pbx").unwrap(), "sip:1001@pbx");
        assert_eq!(
            dial_uri("sip:bob@other.net", "pbx").unwrap(),
            "sip:bob@other.net"
        );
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
    fn display_names() {
        assert_eq!(
            identity("sip:1001@pbx", Some("Ana \"La\" Pérez")),
            "\"Ana La Pérez\" <sip:1001@pbx>"
        );
        assert_eq!(identity("sip:1001@pbx", Some("  ")), "<sip:1001@pbx>");
        assert_eq!(identity("sip:1001@pbx", None), "<sip:1001@pbx>");
    }

    fn account() -> AccountConfig {
        AccountConfig {
            host: "pbx.example.com".into(),
            port: 5061,
            transport: Transport::Tls,
            extension: "1001".into(),
            auth_user: None,
            password: "x".into(),
            display_name: Some("Ana".into()),
            outbound_proxy: None,
            srtp: SrtpMode::Mandatory,
            stun_server: None,
        }
    }

    #[test]
    fn aor_tls_srtp() {
        assert_eq!(
            account_aor(&account()).unwrap(),
            "\"Ana\" <sip:1001@pbx.example.com:5061;transport=tls>;regint=300;dtmfmode=auto;answermode=manual;mediaenc=srtp-mand"
        );
    }

    #[test]
    fn aor_udp_options() {
        let cfg = AccountConfig {
            port: 0,
            transport: Transport::Udp,
            display_name: None,
            auth_user: Some("abc123".into()),
            outbound_proxy: Some("proxy.example.com:5070".into()),
            srtp: SrtpMode::Disabled,
            stun_server: Some("stun.example.com".into()),
            ..account()
        };
        assert_eq!(
            account_aor(&cfg).unwrap(),
            "<sip:1001@pbx.example.com;transport=udp>;regint=90;dtmfmode=auto;answermode=manual;auth_user=abc123;\
             outbound=\"sip:proxy.example.com:5070;transport=udp\";medianat=stun;stunserver=\"stun:stun.example.com\""
        );
    }

    #[test]
    fn aor_rejects_injection() {
        assert!(
            account_aor(&AccountConfig {
                outbound_proxy: Some("p;evil".into()),
                ..account()
            })
            .is_err()
        );
        assert!(
            account_aor(&AccountConfig {
                stun_server: Some("s:99999".into()),
                ..account()
            })
            .is_err()
        );
        assert!(
            account_aor(&AccountConfig {
                auth_user: Some("a;b".into()),
                ..account()
            })
            .is_err()
        );
        assert!(
            account_aor(&AccountConfig {
                host: "pbx>;x".into(),
                ..account()
            })
            .is_err()
        );
    }

    #[test]
    fn host_ports() {
        assert!(validate_host_port("pbx:5060").is_ok());
        assert!(validate_host_port("[2001:db8::1]:5061").is_ok());
        assert!(validate_host_port("[2001:db8::1]").is_ok());
        assert!(validate_host_port("pbx:0").is_err());
        assert!(validate_host_port("pbx:abc").is_err());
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
