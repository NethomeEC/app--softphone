/*
 * Shim C mínimo sobre la API pjsua.
 *
 * Rust sólo ve estas funciones y tipos planos; las estructuras de pjproject no
 * cruzan la frontera FFI. Todas las funciones registran el hilo llamante en
 * pjlib si hace falta, así que pueden llamarse desde cualquier hilo.
 *
 * Valores de retorno: 0 (PJ_SUCCESS) o un pj_status_t de error; el texto se
 * obtiene con sp_strerror().
 */
#ifndef SOFTPHONE_SHIM_H
#define SOFTPHONE_SHIM_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

enum sp_event_type {
    SP_EV_REG_STATE     = 1, /* acc_id, code, state=1 si registrado, text=razón */
    SP_EV_INCOMING_CALL = 2, /* acc_id, call_id, text=remote URI, text2=remote contact */
    SP_EV_CALL_STATE    = 3, /* acc_id, call_id, state=pjsip_inv_state, code, text=razón */
    SP_EV_CALL_MEDIA    = 4, /* call_id, state=sp_media_state, secure=1 si SRTP activo */
    SP_EV_TRANSPORT     = 5, /* state=1 conectado/0 desconectado, code=pj_status,
                                text=host remoto, text2=errores de verificación TLS o NULL */
    SP_EV_LOG           = 6, /* code=nivel, text=línea */
};

enum sp_media_state {
    SP_MEDIA_NONE        = 0,
    SP_MEDIA_ACTIVE      = 1,
    SP_MEDIA_LOCAL_HOLD  = 2,
    SP_MEDIA_REMOTE_HOLD = 3,
    SP_MEDIA_ERROR       = 4,
};

typedef struct sp_event {
    int type;
    int acc_id;
    int call_id;
    int code;
    int state;
    int secure;
    /* Válidos sólo durante la llamada al callback. Pueden ser NULL. */
    const char *text;
    const char *text2;
} sp_event;

typedef void (*sp_event_cb)(const sp_event *ev, void *user_data);

typedef struct sp_config {
    const char *user_agent;  /* NULL = por defecto */
    const char *ca_file;     /* bundle PEM de CAs para verificar el servidor TLS (obligatorio) */
    const char *stun_server; /* "host:puerto" o NULL */
    int log_level;           /* 0..6 */
} sp_config;

typedef struct sp_account {
    const char *id_uri;       /* "\"Nombre\" <sip:ext@host>" */
    const char *registrar;    /* "sip:host:5061;transport=tls" */
    const char *proxy;        /* "sip:host:5061;transport=tls;lr" */
    const char *username;
    const char *password;
    int reg_timeout;          /* segundos */
} sp_account;

int  sp_init(const sp_config *cfg, sp_event_cb cb, void *user_data);
int  sp_destroy(void);

int  sp_account_add(const sp_account *acc, int *acc_id);
int  sp_account_remove(int acc_id);
int  sp_account_set_registration(int acc_id, int renew);

int  sp_call_make(int acc_id, const char *dest_uri, int *call_id);
int  sp_call_answer(int call_id, int code);
int  sp_call_hangup(int call_id, int code);
int  sp_call_set_hold(int call_id, int hold);
int  sp_call_set_mute(int call_id, int mute);
int  sp_call_dtmf(int call_id, const char *digits);
void sp_hangup_all(void);

int  sp_audio_dev_count(void);
int  sp_audio_dev_info(int index, char *name, size_t name_len, int *input_count, int *output_count);
int  sp_audio_set_devs(int capture_dev, int playback_dev);

void sp_strerror(int status, char *buf, size_t len);

#ifdef __cplusplus
}
#endif

#endif
