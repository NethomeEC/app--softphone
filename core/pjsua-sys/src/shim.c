/*
 * Shim C sobre pjsua. Ver shim.h.
 *
 * Reglas:
 *  - Todas las funciones públicas llaman a ensure_thread() antes de tocar pjsua.
 *  - Los callbacks de pjsua sólo traducen a sp_event y llaman al callback de
 *    Rust; no bloquean.
 *  - SRTP es obligatorio: si una llamada activa su audio sin SRTP, se cuelga.
 */
#include "shim.h"

#include <pjsua-lib/pjsua.h>
#include <pjmedia/transport_srtp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define THIS_FILE "shim.c"

#if defined(_MSC_VER)
#  define SP_THREAD_LOCAL __declspec(thread)
#else
#  define SP_THREAD_LOCAL _Thread_local
#endif

static sp_event_cb g_cb;
static void       *g_user_data;
static int         g_running;
static int         g_mute[PJSUA_MAX_CALLS];

/* ------------------------------------------------------------------ */
/* Utilidades                                                          */
/* ------------------------------------------------------------------ */

static void ensure_thread(void)
{
    static SP_THREAD_LOCAL pj_thread_desc desc;
    static SP_THREAD_LOCAL pj_thread_t   *thread;

    if (!pj_thread_is_registered()) {
        pj_bzero(desc, sizeof(desc));
        pj_thread_register("sp_ext", desc, &thread);
    }
}

#define REQUIRE_RUNNING()                                   \
    do {                                                    \
        if (!g_running) return PJ_EINVALIDOP;               \
        ensure_thread();                                    \
    } while (0)

static void copy_pjstr(char *dst, size_t len, const pj_str_t *src)
{
    if (!len) return;
    if (!src || !src->ptr || src->slen <= 0) { dst[0] = '\0'; return; }
    snprintf(dst, len, "%.*s", (int)src->slen, src->ptr);
}

static void emit(sp_event *ev)
{
    if (g_cb) g_cb(ev, g_user_data);
}

static void init_event(sp_event *ev, int type)
{
    memset(ev, 0, sizeof(*ev));
    ev->type    = type;
    ev->acc_id  = -1;
    ev->call_id = -1;
}

static int valid_call(int call_id)
{
    return call_id >= 0 && call_id < (int)PJSUA_MAX_CALLS;
}

/* Conecta el audio de la llamada con el dispositivo respetando el mute. */
static void connect_call_audio(pjsua_call_id call_id)
{
    pjsua_conf_port_id slot = pjsua_call_get_conf_port(call_id);
    if (slot == PJSUA_INVALID_ID) return;

    pjsua_conf_connect(slot, 0);
    if (g_mute[call_id])
        pjsua_conf_disconnect(0, slot);
    else
        pjsua_conf_connect(0, slot);
}

/* ------------------------------------------------------------------ */
/* Callbacks de pjsua                                                  */
/* ------------------------------------------------------------------ */

static void on_log(int level, const char *data, int len)
{
    sp_event ev;
    char *line;

    if (!g_cb || len <= 0) return;
    line = (char *)malloc((size_t)len + 1);
    if (!line) return;
    memcpy(line, data, (size_t)len);
    /* Quitamos el salto de línea final. */
    while (len > 0 && (line[len - 1] == '\n' || line[len - 1] == '\r')) --len;
    line[len] = '\0';

    init_event(&ev, SP_EV_LOG);
    ev.code = level;
    ev.text = line;
    emit(&ev);
    free(line);
}

static void on_reg_state2(pjsua_acc_id acc_id, pjsua_reg_info *info)
{
    sp_event ev;
    char reason[256] = "";
    struct pjsip_regc_cbparam *p = info ? info->cbparam : NULL;

    init_event(&ev, SP_EV_REG_STATE);
    ev.acc_id = acc_id;

    if (p) {
        ev.code = p->code;
        if (p->status != PJ_SUCCESS) {
            sp_strerror(p->status, reason, sizeof(reason));
        } else {
            copy_pjstr(reason, sizeof(reason), &p->reason);
        }
        ev.state = (p->status == PJ_SUCCESS && p->code / 100 == 2 && p->expiration > 0) ? 1 : 0;
    }
    ev.text = reason;
    emit(&ev);
}

static void on_incoming_call(pjsua_acc_id acc_id, pjsua_call_id call_id, pjsip_rx_data *rdata)
{
    pjsua_call_info ci;
    sp_event ev;
    char remote[256], contact[256];

    PJ_UNUSED_ARG(rdata);
    if (pjsua_call_get_info(call_id, &ci) != PJ_SUCCESS) return;
    if (valid_call(call_id)) g_mute[call_id] = 0;

    copy_pjstr(remote, sizeof(remote), &ci.remote_info);
    copy_pjstr(contact, sizeof(contact), &ci.remote_contact);

    /* 180 Ringing inmediato; la UI decide contestar o rechazar. */
    pjsua_call_answer(call_id, 180, NULL, NULL);

    init_event(&ev, SP_EV_INCOMING_CALL);
    ev.acc_id  = acc_id;
    ev.call_id = call_id;
    ev.text    = remote;
    ev.text2   = contact;
    emit(&ev);
}

static void on_call_state(pjsua_call_id call_id, pjsip_event *e)
{
    pjsua_call_info ci;
    sp_event ev;
    char reason[256];

    PJ_UNUSED_ARG(e);
    if (pjsua_call_get_info(call_id, &ci) != PJ_SUCCESS) return;

    if (ci.state == PJSIP_INV_STATE_DISCONNECTED && valid_call(call_id))
        g_mute[call_id] = 0;

    copy_pjstr(reason, sizeof(reason), &ci.last_status_text);

    init_event(&ev, SP_EV_CALL_STATE);
    ev.acc_id  = ci.acc_id;
    ev.call_id = call_id;
    ev.state   = (int)ci.state;
    ev.code    = (int)ci.last_status;
    ev.text    = reason;
    emit(&ev);
}

static int media_is_secure(pjsua_call_id call_id, unsigned med_idx)
{
    pjmedia_transport_info tpinfo;
    pjmedia_srtp_info *srtp;

    pjmedia_transport_info_init(&tpinfo);
    if (pjsua_call_get_med_transport_info(call_id, med_idx, &tpinfo) != PJ_SUCCESS)
        return 0;
    srtp = (pjmedia_srtp_info *)
        pjmedia_transport_info_get_spc_info(&tpinfo, PJMEDIA_TRANSPORT_TYPE_SRTP);
    return srtp && srtp->active;
}

static void on_call_media_state(pjsua_call_id call_id)
{
    pjsua_call_info ci;
    sp_event ev;
    unsigned i;
    int state = SP_MEDIA_NONE, secure = 0;

    if (pjsua_call_get_info(call_id, &ci) != PJ_SUCCESS) return;

    for (i = 0; i < ci.media_cnt; ++i) {
        if (ci.media[i].type != PJMEDIA_TYPE_AUDIO) continue;

        switch (ci.media[i].status) {
        case PJSUA_CALL_MEDIA_ACTIVE:      state = SP_MEDIA_ACTIVE; break;
        case PJSUA_CALL_MEDIA_LOCAL_HOLD:  state = SP_MEDIA_LOCAL_HOLD; break;
        case PJSUA_CALL_MEDIA_REMOTE_HOLD: state = SP_MEDIA_REMOTE_HOLD; break;
        case PJSUA_CALL_MEDIA_ERROR:       state = SP_MEDIA_ERROR; break;
        default:                           state = SP_MEDIA_NONE; break;
        }
        secure = media_is_secure(call_id, i);
        break;
    }

    if ((state == SP_MEDIA_ACTIVE || state == SP_MEDIA_REMOTE_HOLD) && !secure) {
        /* Nunca debería pasar con use_srtp=MANDATORY, pero no dejamos audio en claro. */
        PJ_LOG(1, (THIS_FILE, "Call %d: media without SRTP, hanging up", call_id));
        pjsua_call_hangup(call_id, PJSIP_SC_NOT_ACCEPTABLE_HERE, NULL, NULL);
        state = SP_MEDIA_ERROR;
    } else if (state == SP_MEDIA_ACTIVE || state == SP_MEDIA_REMOTE_HOLD) {
        connect_call_audio(call_id);
    }

    init_event(&ev, SP_EV_CALL_MEDIA);
    ev.acc_id  = ci.acc_id;
    ev.call_id = call_id;
    ev.state   = state;
    ev.secure  = secure;
    emit(&ev);
}

static void on_transport_state(pjsip_transport *tp, pjsip_transport_state state,
                               const pjsip_transport_state_info *info)
{
    sp_event ev;
    char host[256] = "";
    char tls_errors[512] = "";
    size_t used = 0;

    if (state != PJSIP_TP_STATE_CONNECTED && state != PJSIP_TP_STATE_DISCONNECTED)
        return;

    copy_pjstr(host, sizeof(host), &tp->remote_name.host);

    if ((tp->flag & PJSIP_TRANSPORT_SECURE) && info && info->ext_info) {
        const pjsip_tls_state_info *tls = (const pjsip_tls_state_info *)info->ext_info;
        if (tls->ssl_sock_info && tls->ssl_sock_info->verify_status) {
            const char *errs[32];
            unsigned cnt = PJ_ARRAY_SIZE(errs), i;
            pj_ssl_cert_get_verify_status_strings(tls->ssl_sock_info->verify_status, errs, &cnt);
            for (i = 0; i < cnt && used < sizeof(tls_errors); ++i)
                used += (size_t)snprintf(tls_errors + used, sizeof(tls_errors) - used, "%s%s",
                                         i ? "; " : "", errs[i]);
        }
    }

    init_event(&ev, SP_EV_TRANSPORT);
    ev.state = state == PJSIP_TP_STATE_CONNECTED ? 1 : 0;
    ev.code  = info ? info->status : 0;
    ev.text  = host;
    ev.text2 = tls_errors[0] ? tls_errors : NULL;
    emit(&ev);
}

/* ------------------------------------------------------------------ */
/* API pública                                                         */
/* ------------------------------------------------------------------ */

static void set_codec_priority(const char *id, pj_uint8_t prio)
{
    pj_str_t s;
    pjsua_codec_set_priority(pj_cstr(&s, id), prio);
}

int sp_init(const sp_config *c, sp_event_cb cb, void *user_data)
{
    pjsua_config cfg;
    pjsua_logging_config log_cfg;
    pjsua_media_config med_cfg;
    pjsua_transport_config tcfg;
    pjsua_transport_id tid;
    pj_status_t st;

    if (g_running) return PJ_EEXISTS;
    if (!c || !c->ca_file || !c->ca_file[0]) return PJ_EINVAL;

    g_cb = cb;
    g_user_data = user_data;
    memset(g_mute, 0, sizeof(g_mute));

    /* Silencia los logs de pjlib a stdout hasta que pjsua_init instale nuestro callback. */
    pj_log_set_level(0);

    st = pjsua_create();
    if (st != PJ_SUCCESS) goto fail_nocreate;

    pjsua_config_default(&cfg);
    cfg.max_calls = PJSUA_MAX_CALLS;
    if (c->user_agent) cfg.user_agent = pj_str((char *)c->user_agent);
    if (c->stun_server && c->stun_server[0]) {
        cfg.stun_srv_cnt = 1;
        cfg.stun_srv[0] = pj_str((char *)c->stun_server);
    }
    cfg.use_srtp = PJMEDIA_SRTP_MANDATORY;
    cfg.srtp_secure_signaling = 1;
    cfg.cb.on_reg_state2       = &on_reg_state2;
    cfg.cb.on_incoming_call    = &on_incoming_call;
    cfg.cb.on_call_state       = &on_call_state;
    cfg.cb.on_call_media_state = &on_call_media_state;
    cfg.cb.on_transport_state  = &on_transport_state;

    pjsua_logging_config_default(&log_cfg);
    log_cfg.level         = (unsigned)c->log_level;
    log_cfg.console_level = 0;
    log_cfg.msg_logging   = PJ_TRUE;
    log_cfg.cb            = &on_log;

    pjsua_media_config_default(&med_cfg);
    med_cfg.no_vad = PJ_TRUE;

    st = pjsua_init(&cfg, &log_cfg, &med_cfg);
    if (st != PJ_SUCCESS) goto fail;

    /* Sólo TLS, verificando siempre el certificado del servidor. */
    pjsua_transport_config_default(&tcfg);
    tcfg.port = 0;
    tcfg.tls_setting.ca_list_file  = pj_str((char *)c->ca_file);
    tcfg.tls_setting.verify_server = PJ_TRUE;
    tcfg.tls_setting.proto         = PJ_SSL_SOCK_PROTO_TLS1_2 | PJ_SSL_SOCK_PROTO_TLS1_3;
    st = pjsua_transport_create(PJSIP_TRANSPORT_TLS, &tcfg, &tid);
    if (st != PJ_SUCCESS) goto fail;

    st = pjsua_start();
    if (st != PJ_SUCCESS) goto fail;

    /* Codecs: Opus > G.722 > G.711; el resto deshabilitado. */
    set_codec_priority("speex", 0);
    set_codec_priority("iLBC", 0);
    set_codec_priority("GSM", 0);
    set_codec_priority("G7221", 0);
    set_codec_priority("L16", 0);
    set_codec_priority("opus/48000/2", 250);
    set_codec_priority("G722/16000/1", 240);
    set_codec_priority("PCMU/8000/1", 230);
    set_codec_priority("PCMA/8000/1", 225);

    g_running = 1;
    return PJ_SUCCESS;

fail:
    pjsua_destroy();
fail_nocreate:
    g_cb = NULL;
    g_user_data = NULL;
    return st;
}

int sp_destroy(void)
{
    pj_status_t st;
    if (!g_running) return PJ_SUCCESS;
    ensure_thread();
    g_running = 0;
    st = pjsua_destroy();
    g_cb = NULL;
    g_user_data = NULL;
    return st;
}

int sp_account_add(const sp_account *a, int *acc_id)
{
    pjsua_acc_config cfg;
    pjsua_acc_id id;
    pj_status_t st;

    REQUIRE_RUNNING();
    if (!a || !a->id_uri || !a->registrar || !a->proxy || !a->username || !a->password)
        return PJ_EINVAL;

    pjsua_acc_config_default(&cfg);
    cfg.id          = pj_str((char *)a->id_uri);
    cfg.reg_uri     = pj_str((char *)a->registrar);
    cfg.proxy_cnt   = 1;
    cfg.proxy[0]    = pj_str((char *)a->proxy);
    cfg.reg_timeout = a->reg_timeout > 0 ? (unsigned)a->reg_timeout : 300;

    cfg.cred_count             = 1;
    cfg.cred_info[0].realm     = pj_str("*");
    cfg.cred_info[0].scheme    = pj_str("digest");
    cfg.cred_info[0].username  = pj_str((char *)a->username);
    cfg.cred_info[0].data_type = PJSIP_CRED_DATA_PLAIN_PASSWD;
    cfg.cred_info[0].data      = pj_str((char *)a->password);

    cfg.use_srtp              = PJMEDIA_SRTP_MANDATORY;
    cfg.srtp_secure_signaling = 1;

    st = pjsua_acc_add(&cfg, PJ_TRUE, &id);
    if (st == PJ_SUCCESS && acc_id) *acc_id = id;
    return st;
}

int sp_account_remove(int acc_id)
{
    REQUIRE_RUNNING();
    return pjsua_acc_del(acc_id);
}

int sp_account_set_registration(int acc_id, int renew)
{
    REQUIRE_RUNNING();
    return pjsua_acc_set_registration(acc_id, renew ? PJ_TRUE : PJ_FALSE);
}

int sp_call_make(int acc_id, const char *dest_uri, int *call_id)
{
    pjsua_call_setting opt;
    pj_str_t uri;
    pjsua_call_id cid;
    pj_status_t st;

    REQUIRE_RUNNING();
    if (!dest_uri) return PJ_EINVAL;

    pjsua_call_setting_default(&opt);
    opt.aud_cnt = 1;
    opt.vid_cnt = 0;

    uri = pj_str((char *)dest_uri);
    st = pjsua_call_make_call(acc_id, &uri, &opt, NULL, NULL, &cid);
    if (st == PJ_SUCCESS) {
        if (valid_call(cid)) g_mute[cid] = 0;
        if (call_id) *call_id = cid;
    }
    return st;
}

int sp_call_answer(int call_id, int code)
{
    REQUIRE_RUNNING();
    return pjsua_call_answer(call_id, (unsigned)code, NULL, NULL);
}

int sp_call_hangup(int call_id, int code)
{
    REQUIRE_RUNNING();
    return pjsua_call_hangup(call_id, (unsigned)code, NULL, NULL);
}

int sp_call_set_hold(int call_id, int hold)
{
    REQUIRE_RUNNING();
    if (hold) return pjsua_call_set_hold(call_id, NULL);
    return pjsua_call_reinvite(call_id, PJSUA_CALL_UNHOLD, NULL);
}

int sp_call_set_mute(int call_id, int mute)
{
    pjsua_conf_port_id slot;

    REQUIRE_RUNNING();
    if (!valid_call(call_id)) return PJ_EINVAL;
    g_mute[call_id] = mute ? 1 : 0;

    slot = pjsua_call_get_conf_port(call_id);
    if (slot == PJSUA_INVALID_ID) return PJ_SUCCESS; /* se aplica al activar el audio */
    if (mute) {
        pjsua_conf_disconnect(0, slot);
        return PJ_SUCCESS;
    }
    return pjsua_conf_connect(0, slot);
}

int sp_call_dtmf(int call_id, const char *digits)
{
    pjsua_call_send_dtmf_param p;
    pj_status_t st;

    REQUIRE_RUNNING();
    if (!digits || !digits[0]) return PJ_EINVAL;

    pjsua_call_send_dtmf_param_default(&p);
    p.digits = pj_str((char *)digits);
    p.method = PJSUA_DTMF_METHOD_RFC2833;
    st = pjsua_call_send_dtmf(call_id, &p);
    if (st == PJMEDIA_RTP_EREMNORFC2833) {
        p.method = PJSUA_DTMF_METHOD_SIP_INFO;
        st = pjsua_call_send_dtmf(call_id, &p);
    }
    return st;
}

void sp_hangup_all(void)
{
    if (!g_running) return;
    ensure_thread();
    pjsua_call_hangup_all();
}

int sp_audio_dev_count(void)
{
    if (!g_running) return 0;
    ensure_thread();
    return (int)pjmedia_aud_dev_count();
}

int sp_audio_dev_info(int index, char *name, size_t name_len, int *input_count, int *output_count)
{
    pjmedia_aud_dev_info info;
    pj_status_t st;

    REQUIRE_RUNNING();
    st = pjmedia_aud_dev_get_info(index, &info);
    if (st != PJ_SUCCESS) return st;
    if (name && name_len) snprintf(name, name_len, "%s", info.name);
    if (input_count)  *input_count  = (int)info.input_count;
    if (output_count) *output_count = (int)info.output_count;
    return PJ_SUCCESS;
}

int sp_audio_set_devs(int capture_dev, int playback_dev)
{
    REQUIRE_RUNNING();
    return pjsua_set_snd_dev(capture_dev, playback_dev);
}

void sp_strerror(int status, char *buf, size_t len)
{
    pj_str_t s;
    if (!buf || !len) return;
    s = pj_strerror(status, buf, len);
    buf[(size_t)s.slen < len ? (size_t)s.slen : len - 1] = '\0';
}
