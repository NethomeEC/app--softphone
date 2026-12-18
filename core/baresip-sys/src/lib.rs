//! Declaraciones FFI del shim C (`src/shim.h`). Todo es `unsafe`; la API segura vive en
//! `softphone-core`. Mantener sincronizado con `shim.h`.

#![allow(non_camel_case_types)]

use std::ffi::{c_char, c_int, c_void};

pub const SP_EV_REG_STATE: c_int = 1;
pub const SP_EV_INCOMING_CALL: c_int = 2;
pub const SP_EV_CALL_STATE: c_int = 3;
pub const SP_EV_CALL_MEDIA: c_int = 4;
pub const SP_EV_TRANSPORT: c_int = 5;
pub const SP_EV_LOG: c_int = 6;
pub const SP_EV_TRANSFER_FAILED: c_int = 7;

pub const SP_MEDIA_NONE: c_int = 0;
pub const SP_MEDIA_ACTIVE: c_int = 1;
pub const SP_MEDIA_LOCAL_HOLD: c_int = 2;
pub const SP_MEDIA_REMOTE_HOLD: c_int = 3;
pub const SP_MEDIA_ERROR: c_int = 4;

/// Estados de llamada (`sp_call_state`).
pub const SP_CALL_CALLING: c_int = 1;
pub const SP_CALL_INCOMING: c_int = 2;
pub const SP_CALL_EARLY: c_int = 3;
pub const SP_CALL_CONNECTING: c_int = 4;
pub const SP_CALL_CONFIRMED: c_int = 5;
pub const SP_CALL_DISCONNECTED: c_int = 6;

#[repr(C)]
#[derive(Debug)]
pub struct sp_event {
    pub r#type: c_int,
    pub acc_id: c_int,
    pub call_id: c_int,
    pub code: c_int,
    pub state: c_int,
    pub secure: c_int,
    pub text: *const c_char,
    pub text2: *const c_char,
}

pub type sp_event_cb = Option<unsafe extern "C" fn(ev: *const sp_event, user_data: *mut c_void)>;

#[repr(C)]
pub struct sp_config {
    pub user_agent: *const c_char,
    pub ca_file: *const c_char,
    pub log_level: c_int,
}

#[repr(C)]
pub struct sp_account {
    /// Cuenta en formato baresip, sin contraseña.
    pub aor: *const c_char,
    pub password: *const c_char,
}

unsafe extern "C" {
    pub fn sp_init(cfg: *const sp_config, cb: sp_event_cb, user_data: *mut c_void) -> c_int;
    pub fn sp_destroy() -> c_int;

    pub fn sp_account_add(acc: *const sp_account, acc_id: *mut c_int) -> c_int;
    pub fn sp_account_remove(acc_id: c_int) -> c_int;
    pub fn sp_account_set_registration(acc_id: c_int, renew: c_int) -> c_int;

    pub fn sp_call_make(acc_id: c_int, dest_uri: *const c_char, call_id: *mut c_int) -> c_int;
    pub fn sp_call_answer(call_id: c_int, code: c_int) -> c_int;
    pub fn sp_call_hangup(call_id: c_int, code: c_int) -> c_int;
    pub fn sp_call_set_hold(call_id: c_int, hold: c_int) -> c_int;
    pub fn sp_call_set_mute(call_id: c_int, mute: c_int) -> c_int;
    pub fn sp_call_dtmf(call_id: c_int, digits: *const c_char) -> c_int;
    pub fn sp_call_transfer(call_id: c_int, dest_uri: *const c_char) -> c_int;
    pub fn sp_hangup_all();

    pub fn sp_audio_dev_count() -> c_int;
    pub fn sp_audio_dev_info(
        index: c_int,
        name: *mut c_char,
        name_len: usize,
        input_count: *mut c_int,
        output_count: *mut c_int,
    ) -> c_int;
    pub fn sp_audio_set_devs(capture_dev: c_int, playback_dev: c_int) -> c_int;

    pub fn sp_tls_add_ca_pem(pem: *const c_char) -> c_int;
    pub fn sp_set_dns_servers(servers: *const c_char) -> c_int;
    pub fn sp_network_changed() -> c_int;
    pub fn sp_ring_start() -> c_int;
    pub fn sp_ring_stop() -> c_int;
    pub fn sp_strerror(status: c_int, buf: *mut c_char, len: usize);
}
