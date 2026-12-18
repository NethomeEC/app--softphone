/*
 * Shim C mínimo sobre baresip/libre.
 *
 * Rust sólo ve estas funciones y tipos planos; las estructuras de baresip no cruzan la
 * frontera FFI. baresip corre en un hilo propio (bucle re_main); cada función entra en él
 * con re_thread_enter()/re_thread_leave(), así que pueden llamarse desde cualquier hilo.
 * Los eventos se entregan en el hilo de baresip: el callback no debe bloquear ni volver a
 * llamar a sp_*.
 *
 * Valores de retorno: 0 o un código errno; el texto se obtiene con sp_strerror().
 */
#ifndef SOFTPHONE_SHIM_H
#define SOFTPHONE_SHIM_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

enum sp_event_type {
    SP_EV_REG_STATE     = 1, /* acc_id, code (SIP o 0), state=1 si registrado, text=razón */
    SP_EV_INCOMING_CALL = 2, /* acc_id, call_id, text=URI remota, text2=nombre remoto */
    SP_EV_CALL_STATE    = 3, /* acc_id, call_id, state=sp_call_state, code, text=razón */
    SP_EV_CALL_MEDIA    = 4, /* call_id, state=sp_media_state, secure=1 si SRTP activo */
    SP_EV_TRANSPORT     = 5, /* fallo TLS: state=0, text2=error de verificación del certificado */
    SP_EV_LOG           = 6, /* code=nivel (1 error .. 5 mensajes SIP), text=línea */
    SP_EV_TRANSFER_FAILED = 7, /* call_id, code (SIP o 0), text=razón; la llamada sigue */
};

enum sp_call_state {
    SP_CALL_CALLING      = 1,
    SP_CALL_INCOMING     = 2,
    SP_CALL_EARLY        = 3,
    SP_CALL_CONNECTING   = 4,
    SP_CALL_CONFIRMED    = 5,
    SP_CALL_DISCONNECTED = 6,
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
    int log_level;           /* 0 nada, 1 errores, 2 avisos, 3 info, 4 debug, 5 + mensajes SIP */
} sp_config;

typedef struct sp_account {
    /* Cuenta en formato baresip SIN contraseña, p. ej.
     * "\"Nombre\" <sip:1001@pbx.example.com;transport=tls>;regint=300;mediaenc=srtp-mand".
     * La construye y valida softphone-core. */
    const char *aor;
    const char *password; /* se asigna aparte para no pasar por el parser de la cadena */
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
/* Transferencia ciega (REFER) a dest_uri. Si sale bien, la llamada termina (CALL_STATE
 * DISCONNECTED); si no, llega SP_EV_TRANSFER_FAILED y la llamada sigue. */
int  sp_call_transfer(int call_id, const char *dest_uri);
void sp_hangup_all(void);

/* Dispositivos de audio: lista unificada de entradas y salidas por nombre. En móvil hay
 * un único dispositivo "por defecto" (el sistema decide la ruta). */
int  sp_audio_dev_count(void);
int  sp_audio_dev_info(int index, char *name, size_t name_len, int *input_count, int *output_count);
int  sp_audio_set_devs(int capture_dev, int playback_dev);

/* Añade certificados de CA (PEM) a los de confianza de TLS sin reiniciar el motor.
 * Sólo afecta a conexiones nuevas; para quitar una CA hay que reiniciar el motor. */
int  sp_tls_add_ca_pem(const char *pem);

/* Servidores DNS ("ip,ip,...") para SRV/NAPTR donde libre no los detecta (Android). */
int  sp_set_dns_servers(const char *servers);

/* Vuelve a crear los transportes y re-registra todas las cuentas (cambio de red). */
int  sp_network_changed(void);

/* Timbre de llamada entrante en el dispositivo de alertas (escritorio; en móvil suena el
 * sistema). Se repite hasta sp_ring_stop. */
int  sp_ring_start(void);
int  sp_ring_stop(void);

void sp_strerror(int status, char *buf, size_t len);

#ifdef __cplusplus
}
#endif

#endif
