/*
 * Shim C sobre baresip/libre. Ver shim.h.
 *
 * Modelo de hilos: sp_init crea un hilo que inicializa libre y baresip y ejecuta
 * re_main(). Las funciones públicas entran en ese bucle con re_thread_enter/leave.
 * Los eventos de baresip (bevent) llegan en el hilo del bucle y se traducen a sp_event.
 *
 * Seguridad: TLS siempre verifica el certificado del servidor contra ca_file (y el
 * nombre del host, lo hace libre). La política SRTP va en cada cuenta (mediaenc=...).
 */
#include <errno.h>
#include <math.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <re.h>
#define DEBUG_MODULE "shim"
#define DEBUG_LEVEL 4
#include <re_dbg.h>
#include <baresip.h>

#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif

#include "shim.h"

#if defined(_MSC_VER)
#define strtok_r strtok_s /* misma firma en MSVC */
#endif

#if defined(__ANDROID__)
#define AUDIO_MOD "aaudio"
#elif defined(__APPLE__) && TARGET_OS_IPHONE
#define AUDIO_MOD "audiounit"
#elif defined(__APPLE__)
#define AUDIO_MOD "coreaudio"
#elif defined(_WIN32)
#define AUDIO_MOD "wasapi"
#else
#define AUDIO_MOD "pulse"
#endif

#define SP_MAX_ACC   8
#define SP_MAX_CALLS 8
#define DTMF_ON_MS   100
#define DTMF_OFF_MS  60

struct call_slot {
	int id;              /* 0 = libre */
	int acc;
	struct call *call;
	bool established;
	char dtmf[32];       /* dígitos pendientes */
	bool dtmf_pressed;
	struct tmr dtmf_tmr;
};

static struct {
	bool running;
	/* Hilos de libre (C11 o su emulación): también con MSVC, que no tiene pthread. */
	thrd_t thread;
	mtx_t mtx;
	cnd_t cond;
	bool sync_ready;
	bool init_done;
	int init_err;

	sp_event_cb cb;
	void *ud;
	int log_level;
	char ua_name[96];
	char ca_file[1024];

	struct tmr ready_tmr;
	struct tmr stop_tmr;
	struct tmr net_tmr;    /* vigila las direcciones locales (escritorio) */
	bool net_lost;         /* se fue una dirección: hay que rehacer los transportes */
	bool net_added;        /* apareció una */
	struct log logh;

	char tls_err[256];   /* último error de verificación TLS (de los logs de libre) */

	struct play *ring;   /* timbre de llamada entrante (escritorio) */

	struct ua *accs[SP_MAX_ACC];
	struct call_slot calls[SP_MAX_CALLS];
	int next_call_id;
} g;


/* ---------- eventos ---------- */

static void emit(int type, int acc, int call, int code, int state, int secure,
		 const char *text, const char *text2)
{
	sp_event ev = {
		.type = type, .acc_id = acc, .call_id = call, .code = code,
		.state = state, .secure = secure, .text = text, .text2 = text2,
	};
	if (g.cb)
		g.cb(&ev, g.ud);
}

static int acc_index(const struct ua *ua)
{
	if (!ua)
		return -1;
	for (int i = 0; i < SP_MAX_ACC; i++) {
		if (g.accs[i] == ua)
			return i;
	}
	return -1;
}

static struct call_slot *slot_by_call(const struct call *call)
{
	for (int i = 0; i < SP_MAX_CALLS; i++) {
		if (g.calls[i].id && g.calls[i].call == call)
			return &g.calls[i];
	}
	return NULL;
}

static struct call_slot *slot_by_id(int id)
{
	if (id <= 0)
		return NULL;
	for (int i = 0; i < SP_MAX_CALLS; i++) {
		if (g.calls[i].id == id)
			return &g.calls[i];
	}
	return NULL;
}

static struct call_slot *slot_new(struct call *call, int acc)
{
	struct call_slot *s = slot_by_call(call);
	if (s)
		return s;
	for (int i = 0; i < SP_MAX_CALLS; i++) {
		if (!g.calls[i].id) {
			s = &g.calls[i];
			memset(s, 0, sizeof(*s));
			tmr_init(&s->dtmf_tmr);
			s->id = ++g.next_call_id;
			s->acc = acc;
			s->call = call;
			return s;
		}
	}
	return NULL;
}

static void slot_free(struct call_slot *s)
{
	tmr_cancel(&s->dtmf_tmr);
	memset(s, 0, sizeof(*s));
}

static bool call_secure(const struct call *call)
{
	struct audio *au = call_audio(call);
	return au && stream_is_secure(audio_strm(au));
}

static void emit_media(struct call_slot *s, int state)
{
	emit(SP_EV_CALL_MEDIA, s->acc, s->id, 0, state,
	     call_secure(s->call) ? 1 : 0, NULL, NULL);
}

static void emit_call(struct call_slot *s, int state, int code, const char *reason)
{
	emit(SP_EV_CALL_STATE, s->acc, s->id, code, state, 0, reason, NULL);
}

/* "401 Unauthorized" -> 401; textos de error de transporte -> 0 */
static int leading_code(const char *txt)
{
	if (!txt || txt[0] < '1' || txt[0] > '6')
		return 0;
	int code = atoi(txt);
	return (code >= 100 && code < 700) ? code : 0;
}

static void event_handler(enum bevent_ev ev, struct bevent *event, void *arg)
{
	(void)arg;
	struct call *call = bevent_get_call(event);
	struct ua *ua = bevent_get_ua(event);
	const char *txt = bevent_get_text(event);
	struct call_slot *s = NULL;

	if (!ua && call)
		ua = call_get_ua(call);
	int acc = acc_index(ua);

	switch (ev) {

	case BEVENT_REGISTER_OK:
		g.tls_err[0] = '\0';
		emit(SP_EV_REG_STATE, acc, -1, 200, 1, 0, txt, NULL);
		break;

	case BEVENT_REGISTER_FAIL:
		if (!leading_code(txt) && g.tls_err[0]) {
			emit(SP_EV_TRANSPORT, acc, -1, 0, 0, 0, NULL, g.tls_err);
			g.tls_err[0] = '\0';
		}
		emit(SP_EV_REG_STATE, acc, -1, leading_code(txt), 0, 0, txt, NULL);
		break;

	case BEVENT_UNREGISTERING:
		emit(SP_EV_REG_STATE, acc, -1, 200, 0, 0, "Unregistered", NULL);
		break;

	case BEVENT_CALL_INCOMING:
		s = slot_new(call, acc);
		if (!s) {
			ua_hangup(ua, call, 486, "Busy Here");
			break;
		}
		emit(SP_EV_INCOMING_CALL, acc, s->id, 0, 0, 0,
		     call_peeruri(call), call_peername(call));
		emit_call(s, SP_CALL_INCOMING, 0, NULL);
		break;

	case BEVENT_CALL_OUTGOING:
		s = slot_new(call, acc);
		if (s)
			emit_call(s, SP_CALL_CALLING, 0, NULL);
		break;

	case BEVENT_CALL_RINGING:
	case BEVENT_CALL_PROGRESS:
		s = slot_by_call(call);
		if (s)
			emit_call(s, SP_CALL_EARLY,
				  ev == BEVENT_CALL_RINGING ? 180 : 183, NULL);
		break;

	case BEVENT_CALL_ANSWERED:
		s = slot_by_call(call);
		if (s)
			emit_call(s, SP_CALL_CONNECTING, 200, NULL);
		break;

	case BEVENT_CALL_ESTABLISHED:
		s = slot_by_call(call);
		if (s) {
			s->established = true;
			emit_call(s, SP_CALL_CONFIRMED, 200, NULL);
			emit_media(s, SP_MEDIA_ACTIVE);
		}
		break;

	case BEVENT_CALL_MENC:
	case BEVENT_CALL_RESUME:
		s = slot_by_call(call);
		if (s && s->established)
			emit_media(s, SP_MEDIA_ACTIVE);
		break;

	case BEVENT_CALL_HOLD:
		s = slot_by_call(call);
		if (s)
			emit_media(s, SP_MEDIA_REMOTE_HOLD);
		break;

	case BEVENT_AUDIO_ERROR:
		s = slot_by_call(call);
		if (s)
			emit_media(s, SP_MEDIA_ERROR);
		break;

	case BEVENT_CALL_TRANSFER_FAILED:
		s = slot_by_call(call);
		if (s)
			emit(SP_EV_TRANSFER_FAILED, s->acc, s->id, leading_code(txt), 0, 0, txt,
			     NULL);
		break;

	case BEVENT_CALL_CLOSED:
		s = slot_by_call(call);
		if (s) {
			emit_call(s, SP_CALL_DISCONNECTED, call_scode(call), txt);
			slot_free(s);
		}
		break;

	default:
		break;
	}
}


/* ---------- logs ---------- */

static void log_handler(uint32_t level, const char *msg)
{
	/* baresip: DEBUG=0 INFO=1 WARN=2 ERROR=3 -> sp: 4 3 2 1 */
	int lv = 4 - (int)level;
	if (lv < 1)
		lv = 1;
	if (lv > g.log_level)
		return;
	emit(SP_EV_LOG, -1, -1, lv, 0, 0, msg, NULL);
}

/* Salida de depuración de libre (DEBUG_WARNING...). Guarda el motivo de los fallos de
 * verificación TLS ("error_string = ...") para explicarlos al fallar el registro. */
static void dbg_handler(int level, const char *p, size_t len, void *arg)
{
	(void)arg;
	char line[512];
	size_t n = len < sizeof(line) - 1 ? len : sizeof(line) - 1;
	memcpy(line, p, n);
	line[n] = '\0';
	while (n && (line[n - 1] == '\n' || line[n - 1] == '\r'))
		line[--n] = '\0';

	const char *e = strstr(line, "error_string = ");
	if (e)
		str_ncpy(g.tls_err, e + strlen("error_string = "), sizeof(g.tls_err));

	int lv = level <= DBG_ERR ? 1 : (level <= DBG_WARNING ? 2 : 4);
	if (lv <= g.log_level)
		emit(SP_EV_LOG, -1, -1, lv, 0, 0, line, NULL);
}

static void sip_trace_handler(bool tx, enum sip_transp tp, const struct sa *src,
			      const struct sa *dst, const uint8_t *pkt, size_t len,
			      void *arg)
{
	(void)arg;
	char *line = NULL;
	if (re_sdprintf(&line, "%s %s %J -> %J\n%b", tx ? "TX" : "RX",
			sip_transp_name(tp), src, dst, pkt, len))
		return;
	emit(SP_EV_LOG, -1, -1, 5, 0, 0, line, NULL);
	mem_deref(line);
}


/* ---------- arranque y parada (hilo de baresip) ---------- */

static void init_signal(int err)
{
	mtx_lock(&g.mtx);
	g.init_err = err;
	g.init_done = true;
	cnd_broadcast(&g.cond);
	mtx_unlock(&g.mtx);
}

static void ready_handler(void *arg)
{
	(void)arg;
	/* Se ejecuta ya dentro de re_main: re_thread_enter funciona desde aquí. */
	init_signal(0);
}

static void stop_handler(void *arg)
{
	(void)arg;
	re_cancel();
}

static int setup(void)
{
	char *cfg = NULL;
	int err;

	/* La ruta de CAs NO va en el texto de configuración: el parser de baresip corta
	 * los valores en el primer espacio ("Application Support"). Se asigna después. */
	if (strlen(g.ca_file) >= sizeof(conf_config()->sip.cafile))
		return ENAMETOOLONG;

	err = re_sdprintf(&cfg,
		"sip_verify_server\tyes\n"
		"sip_transports\tudp,tcp,tls\n"
		"call_max_calls\t%d\n"
		"call_hold_other_calls\tno\n"
		/* Aceptar las entradas en la pila (180 Ringing): si no, baresip espera a que
		 * otra capa llame a ua_accept() y la llamada nunca llega a la app. */
		"call_accept\tyes\n"
		/* A/AAAA con el resolvedor del sistema (hosts, VPN, DNS privado). Los
		 * servidores para SRV/NAPTR los detecta libre o los pasa la app (Android). */
		"dns_getaddrinfo\tyes\n"
		"audio_player\t" AUDIO_MOD ",default\n"
		"audio_source\t" AUDIO_MOD ",default\n"
		"audio_alert\t" AUDIO_MOD ",default\n"
		"audio_jitter_buffer_type\tadaptive\n"
		"audio_jitter_buffer_ms\t60-300\n"
		"module_path\t.\n"
		"module\topus.so\n"
		"module\tg711.so\n"
		"module\tauconv.so\n"
		"module\tauresamp.so\n"
		"module\t" AUDIO_MOD ".so\n"
		"module\tsrtp.so\n"
		"module\tstun.so\n"
		"module\tturn.so\n"
		"module\tice.so\n",
		SP_MAX_CALLS);
	if (err)
		return err;

	err = conf_configure_buf((const uint8_t *)cfg, strlen(cfg));
	mem_deref(cfg);
	if (err)
		return err;

	struct config_sip *sipcfg = &conf_config()->sip;
	str_ncpy(sipcfg->cafile, g.ca_file, sizeof(sipcfg->cafile));
	sipcfg->capath[0] = '\0';
	sipcfg->verify_server = true; /* nunca se desactiva */

	err = baresip_init(conf_config());
	if (err)
		return err;

	err = ua_init(g.ua_name, true, true, true);
	if (err)
		return err;

	err = conf_modules();
	if (err)
		return err;

	err = bevent_register(event_handler, NULL);
	if (err)
		return err;

	if (g.log_level >= 5)
		sip_set_trace_handler(uag_sip(), sip_trace_handler);

	return 0;
}

/* ---------- red ---------- */

/* baresip sólo lee las direcciones locales al arrancar; las renueva su módulo netroam, que aquí no
 * va. Si la red cambia y no se renuevan, el REGISTER vuelve a funcionar, pero cada INVITE entrante
 * recibe «500 Call Error»: ninguna dirección guardada llega al otro extremo. */

static bool add_local_addr(const char *ifname, const struct sa *sa, void *arg)
{
	struct network *net = arg;

	if (net_ifaddr_filter(net, ifname, sa))
		(void)net_add_address_ifname(net, sa, ifname);
	return false;
}

static void refresh_local_addrs(void)
{
	struct network *net = baresip_network();

	(void)net_flush_addresses(net);
	(void)net_if_apply(add_local_addr, net);
}

#if !defined(__ANDROID__) && !(defined(__APPLE__) && TARGET_OS_IPHONE)
/* En el móvil avisa el sistema (sp_network_changed). En escritorio nadie avisa: se comparan las
 * direcciones cada pocos segundos, como hace netroam. */
#define NET_POLL_MS   5000
#define NET_SETTLE_MS 1000 /* tras un cambio llegan varios seguidos */

struct addr_find {
	const struct sa *sa;
	bool found;
};

static bool same_addr(const char *ifname, const struct sa *sa, void *arg)
{
	struct addr_find *f = arg;
	(void)ifname;

	f->found = f->found || sa_cmp(sa, f->sa, SA_ADDR);
	return f->found;
}

static bool addr_is_new(const char *ifname, const struct sa *sa, void *arg)
{
	struct addr_find f = {.sa = sa};
	bool *added = arg;

	if (net_ifaddr_filter(baresip_network(), ifname, sa)) {
		(void)net_laddr_apply(baresip_network(), same_addr, &f);
		*added = *added || !f.found;
	}
	return *added;
}

static bool addr_is_gone(const char *ifname, const struct sa *sa, void *arg)
{
	struct addr_find f = {.sa = sa};
	bool *lost = arg;
	(void)ifname;

	/* Si el sistema no da la lista, no se da por perdida. */
	if (0 == net_if_apply(same_addr, &f))
		*lost = *lost || !f.found;
	return *lost;
}

static void net_poll(void *arg)
{
	bool added = false, lost = false;
	(void)arg;

	(void)net_if_apply(addr_is_new, &added);
	(void)net_laddr_apply(baresip_network(), addr_is_gone, &lost);

	if (added || lost) {
		refresh_local_addrs();
		g.net_added |= added;
		g.net_lost |= lost;
		tmr_start(&g.net_tmr, NET_SETTLE_MS, net_poll, NULL);
		return;
	}

	/* Una dirección de más (una VPN) no corta una llamada en curso: espera a que termine. */
	if (g.net_lost || (g.net_added && !uag_call_count())) {
		(void)net_dns_refresh(baresip_network());
		if (0 == uag_reset_transp(true, true))
			g.net_lost = g.net_added = false;
	}
	tmr_start(&g.net_tmr, NET_POLL_MS, net_poll, NULL);
}
#endif

static void teardown(void)
{
	g.ring = mem_deref(g.ring);
	bevent_unregister(event_handler);
	ua_stop_all(true);
	ua_close();
	module_app_unload();
	conf_close();
	baresip_close();
	mod_close();
	log_unregister_handler(&g.logh);
	dbg_handler_set(NULL, NULL);
}

static int re_thread(void *arg)
{
	(void)arg;
	int err = libre_init();
	if (err) {
		init_signal(err);
		return 0;
	}

	dbg_init(DBG_WARNING, DBG_NONE);
	dbg_handler_set(dbg_handler, NULL);
	log_enable_stdout(false);
	log_enable_debug(g.log_level >= 4);
	g.logh.h = log_handler;
	log_register_handler(&g.logh);

	(void)re_thread_async_init(2);

	err = setup();
	if (err) {
		teardown();
		libre_close();
		init_signal(err);
		return 0;
	}

	tmr_init(&g.ready_tmr);
	tmr_init(&g.stop_tmr);
	tmr_init(&g.net_tmr);
	tmr_start(&g.ready_tmr, 0, ready_handler, NULL);
#if !defined(__ANDROID__) && !(defined(__APPLE__) && TARGET_OS_IPHONE)
	tmr_start(&g.net_tmr, NET_POLL_MS, net_poll, NULL);
#endif

	(void)re_main(NULL);

	tmr_cancel(&g.ready_tmr);
	tmr_cancel(&g.stop_tmr);
	tmr_cancel(&g.net_tmr);
	for (int i = 0; i < SP_MAX_CALLS; i++)
		tmr_cancel(&g.calls[i].dtmf_tmr);
	teardown();
	libre_close();
	return 0;
}

int sp_init(const sp_config *cfg, sp_event_cb cb, void *user_data)
{
	if (!cfg || !cfg->ca_file || !*cfg->ca_file)
		return EINVAL;
	if (g.running)
		return EALREADY;

	/* libre sólo avisa si no puede leer las CAs: aquí es un error, sin CAs no hay TLS. */
	FILE *ca = fopen(cfg->ca_file, "r");
	if (!ca)
		return errno ? errno : ENOENT;
	fclose(ca);

	g.cb = cb;
	g.ud = user_data;
	g.log_level = cfg->log_level;
	str_ncpy(g.ua_name, cfg->user_agent ? cfg->user_agent : "softphone",
		 sizeof(g.ua_name));
	str_ncpy(g.ca_file, cfg->ca_file, sizeof(g.ca_file));
	memset(g.accs, 0, sizeof(g.accs));
	memset(g.calls, 0, sizeof(g.calls));
	g.init_done = false;
	g.init_err = 0;

	if (!g.sync_ready) {
		if (mtx_init(&g.mtx, mtx_plain) != thrd_success || cnd_init(&g.cond) != thrd_success)
			return ENOMEM;
		g.sync_ready = true;
	}
	if (thrd_create(&g.thread, re_thread, NULL) != thrd_success)
		return EAGAIN;

	mtx_lock(&g.mtx);
	while (!g.init_done)
		cnd_wait(&g.cond, &g.mtx);
	int err = g.init_err;
	mtx_unlock(&g.mtx);

	if (err) {
		thrd_join(g.thread, NULL);
		g.cb = NULL;
		return err;
	}
	g.running = true;
	return 0;
}

int sp_destroy(void)
{
	if (!g.running)
		return 0;
	/* re_cancel() debe ejecutarse en el hilo del bucle: llamado entre enter/leave
	 * desactiva "polling" y re_thread_leave() ya no suelta el candado (bloqueo). */
	re_thread_enter();
	tmr_start(&g.stop_tmr, 0, stop_handler, NULL);
	re_thread_leave();
	thrd_join(g.thread, NULL);
	g.running = false;
	g.cb = NULL;
	g.ud = NULL;
	return 0;
}


/* ---------- cuentas ---------- */

#define ENTER() do { if (!g.running) return ENODEV; re_thread_enter(); } while (0)
#define LEAVE(v) do { re_thread_leave(); return (v); } while (0)

int sp_account_add(const sp_account *acc, int *acc_id)
{
	struct ua *ua = NULL;
	int slot = -1, err;

	if (!acc || !acc->aor || !acc_id)
		return EINVAL;
	ENTER();

	for (int i = 0; i < SP_MAX_ACC; i++) {
		if (!g.accs[i]) {
			slot = i;
			break;
		}
	}
	if (slot < 0)
		LEAVE(EOVERFLOW);

	err = ua_alloc(&ua, acc->aor);
	if (!err && acc->password && *acc->password)
		err = account_set_auth_pass(ua_account(ua), acc->password);
	if (err) {
		mem_deref(ua);
		LEAVE(err);
	}
	g.accs[slot] = ua;
	*acc_id = slot;

	if (account_regint(ua_account(ua)))
		err = ua_register(ua);
	LEAVE(err);
}

static struct ua *acc_ua(int acc_id)
{
	return (acc_id >= 0 && acc_id < SP_MAX_ACC) ? g.accs[acc_id] : NULL;
}

int sp_account_remove(int acc_id)
{
	ENTER();
	struct ua *ua = acc_ua(acc_id);
	if (!ua)
		LEAVE(ENOENT);
	/* El destructor emite UNREGISTERING y cierra las llamadas: el slot sigue
	 * asignado mientras tanto para que los eventos lleven el acc_id correcto. */
	mem_deref(ua);
	g.accs[acc_id] = NULL;
	LEAVE(0);
}

int sp_account_set_registration(int acc_id, int renew)
{
	ENTER();
	struct ua *ua = acc_ua(acc_id);
	if (!ua)
		LEAVE(ENOENT);
	if (renew) {
		LEAVE(ua_register(ua));
	}
	ua_unregister(ua);
	LEAVE(0);
}


/* ---------- llamadas ---------- */

int sp_call_make(int acc_id, const char *dest_uri, int *call_id)
{
	struct call *call = NULL;
	int err;

	if (!dest_uri || !call_id)
		return EINVAL;
	ENTER();
	struct ua *ua = acc_ua(acc_id);
	if (!ua)
		LEAVE(ENOENT);

	err = ua_connect(ua, &call, NULL, dest_uri, VIDMODE_OFF);
	if (err)
		LEAVE(err);

	/* BEVENT_CALL_OUTGOING puede haber creado ya el slot. */
	struct call_slot *s = slot_new(call, acc_id);
	if (!s) {
		ua_hangup(ua, call, 0, NULL);
		LEAVE(EOVERFLOW);
	}
	*call_id = s->id;
	LEAVE(0);
}

int sp_call_answer(int call_id, int code)
{
	(void)code;
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	LEAVE(ua_answer(call_get_ua(s->call), s->call, VIDMODE_OFF));
}

int sp_call_hangup(int call_id, int code)
{
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	/* ua_hangup emite CALL_CLOSED (libera el slot) y destruye la llamada. */
	ua_hangup(call_get_ua(s->call), s->call, (uint16_t)(code > 0 ? code : 0),
		  code == 486 ? "Busy Here" : NULL);
	LEAVE(0);
}

int sp_call_set_hold(int call_id, int hold)
{
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	int err = call_hold(s->call, hold != 0);
	if (!err)
		emit_media(s, hold ? SP_MEDIA_LOCAL_HOLD : SP_MEDIA_ACTIVE);
	LEAVE(err);
}

int sp_call_set_mute(int call_id, int mute)
{
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	audio_mute(call_audio(s->call), mute != 0);
	LEAVE(0);
}

/* Envía los dígitos pendientes uno a uno: pulsar DTMF_ON_MS, soltar DTMF_OFF_MS. */
static void dtmf_handler(void *arg)
{
	struct call_slot *s = arg;
	if (!s->id)
		return;
	if (s->dtmf_pressed) {
		(void)call_send_digit(s->call, KEYCODE_REL);
		s->dtmf_pressed = false;
		memmove(s->dtmf, s->dtmf + 1, strlen(s->dtmf));
		if (s->dtmf[0])
			tmr_start(&s->dtmf_tmr, DTMF_OFF_MS, dtmf_handler, s);
		return;
	}
	if (!s->dtmf[0])
		return;
	(void)call_send_digit(s->call, s->dtmf[0]);
	s->dtmf_pressed = true;
	tmr_start(&s->dtmf_tmr, DTMF_ON_MS, dtmf_handler, s);
}

int sp_call_transfer(int call_id, const char *dest_uri)
{
	if (!dest_uri || !*dest_uri)
		return EINVAL;
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	LEAVE(call_transfer(s->call, dest_uri));
}

int sp_call_dtmf(int call_id, const char *digits)
{
	if (!digits)
		return EINVAL;
	ENTER();
	struct call_slot *s = slot_by_id(call_id);
	if (!s)
		LEAVE(ENOENT);
	size_t used = strlen(s->dtmf);
	if (used + strlen(digits) >= sizeof(s->dtmf))
		LEAVE(EOVERFLOW);
	strcat(s->dtmf, digits);
	if (!tmr_isrunning(&s->dtmf_tmr))
		tmr_start(&s->dtmf_tmr, 0, dtmf_handler, s);
	LEAVE(0);
}

void sp_hangup_all(void)
{
	if (!g.running)
		return;
	re_thread_enter();
	for (int i = 0; i < SP_MAX_CALLS; i++) {
		struct call_slot *s = &g.calls[i];
		if (s->id)
			ua_hangup(call_get_ua(s->call), s->call, 0, NULL);
	}
	re_thread_leave();
}


/* ---------- audio ---------- */

struct dev_entry {
	const char *name;
	int inputs;
	int outputs;
};

static int dev_add(struct dev_entry *v, int n, int max, const char *name, bool input)
{
	for (int i = 0; i < n; i++) {
		if (0 == str_cmp(v[i].name, name)) {
			if (input) v[i].inputs++; else v[i].outputs++;
			return n;
		}
	}
	if (n >= max)
		return n;
	v[n].name = name;
	v[n].inputs = input ? 1 : 0;
	v[n].outputs = input ? 0 : 1;
	return n + 1;
}

/* Lista unificada; los nombres apuntan a memoria de baresip (válida con el hilo dentro). */
static int dev_list(struct dev_entry *v, int max)
{
	int n = 0;
	struct le *le, *de;

	LIST_FOREACH(baresip_auplayl(), le) {
		const struct auplay *ap = le->data;
		LIST_FOREACH(&ap->dev_list, de) {
			const struct mediadev *md = de->data;
			n = dev_add(v, n, max, md->name, false);
		}
	}
	LIST_FOREACH(baresip_ausrcl(), le) {
		const struct ausrc *as = le->data;
		LIST_FOREACH(&as->dev_list, de) {
			const struct mediadev *md = de->data;
			n = dev_add(v, n, max, md->name, true);
		}
	}
	if (n == 0) {
		v[0].name = "default";
		v[0].inputs = 1;
		v[0].outputs = 1;
		n = 1;
	}
	return n;
}

int sp_audio_dev_count(void)
{
	struct dev_entry v[64];
	if (!g.running)
		return 0;
	re_thread_enter();
	int n = dev_list(v, 64);
	re_thread_leave();
	return n;
}

int sp_audio_dev_info(int index, char *name, size_t name_len, int *input_count, int *output_count)
{
	struct dev_entry v[64];
	if (!name || !name_len)
		return EINVAL;
	ENTER();
	int n = dev_list(v, 64);
	if (index < 0 || index >= n)
		LEAVE(ENOENT);
	str_ncpy(name, v[index].name, name_len);
	if (input_count)
		*input_count = v[index].inputs;
	if (output_count)
		*output_count = v[index].outputs;
	LEAVE(0);
}

int sp_audio_set_devs(int capture_dev, int playback_dev)
{
	struct dev_entry v[64];
	ENTER();
	int n = dev_list(v, 64);
	if (capture_dev >= n || playback_dev >= n)
		LEAVE(ENOENT);
	const char *cap = capture_dev >= 0 ? v[capture_dev].name : "default";
	const char *play = playback_dev >= 0 ? v[playback_dev].name : "default";

	struct config_audio *a = &conf_config()->audio;
	str_ncpy(a->src_dev, cap, sizeof(a->src_dev));
	str_ncpy(a->play_dev, play, sizeof(a->play_dev));
	str_ncpy(a->alert_dev, play, sizeof(a->alert_dev));

	for (int i = 0; i < SP_MAX_CALLS; i++) {
		struct call_slot *s = &g.calls[i];
		if (!s->id || !call_audio(s->call))
			continue;
		(void)audio_set_source(call_audio(s->call), a->src_mod, a->src_dev);
		(void)audio_set_player(call_audio(s->call), a->play_mod, a->play_dev);
	}
	LEAVE(0);
}

int sp_tls_add_ca_pem(const char *pem)
{
	if (!pem || !*pem)
		return EINVAL;
	ENTER();
	struct tls *tls = uag_tls();
	if (!tls)
		LEAVE(ENOTSUP);
	LEAVE(tls_add_capem(tls, pem));
}

int sp_set_dns_servers(const char *servers)
{
	struct sa srvv[8];
	size_t n = 0;
	char buf[512];
	char *save = NULL;

	if (!servers || strlen(servers) >= sizeof(buf))
		return EINVAL;
	str_ncpy(buf, servers, sizeof(buf));
	for (char *tok = strtok_r(buf, ",", &save); tok && n < RE_ARRAY_SIZE(srvv);
	     tok = strtok_r(NULL, ",", &save)) {
		while (*tok == ' ')
			++tok;
		if (0 == sa_set_str(&srvv[n], tok, 53))
			++n;
	}
	if (!n)
		return EINVAL;
	ENTER();
	LEAVE(net_use_nameserver(baresip_network(), srvv, n));
}

/* ---------- timbre ---------- */

#define RING_SRATE 16000
#define RING_PI 3.14159265358979323846

/* Un ciclo de timbre: dos arpegios cortos (Mi5, Sol#5, Si5) con caída exponencial y un poco
 * de segundo armónico, y silencio hasta completar 3 s. Generado aquí para no depender de
 * archivos de sonido con licencia ajena. */
static struct mbuf *ring_tone(void)
{
	static const double notes[] = {659.25, 830.61, 987.77};
	const size_t total = RING_SRATE * 3;
	const size_t note_len = RING_SRATE * 18 / 100;
	struct mbuf *mb = mbuf_alloc(total * 2);
	if (!mb)
		return NULL;

	for (size_t i = 0; i < total; i++) {
		double v = 0;
		for (int burst = 0; burst < 2; burst++) {
			size_t start = (size_t)burst * RING_SRATE * 7 / 10;
			for (int n = 0; n < 3; n++) {
				size_t t0 = start + (size_t)n * note_len;
				if (i < t0 || i >= t0 + note_len * 3)
					continue;
				double t = (double)(i - t0) / RING_SRATE;
				double env = exp(-t * 9.0) * fmin(1.0, t * 400.0);
				v += env * (sin(2 * RING_PI * notes[n] * t) +
					    0.25 * sin(4 * RING_PI * notes[n] * t));
			}
		}
		double x = v * 0.30;
		if (x > 1.0)
			x = 1.0;
		if (x < -1.0)
			x = -1.0;
		(void)mbuf_write_u16(mb, (uint16_t)(int16_t)lrint(x * 32000));
	}
	mb->pos = 0;
	return mb;
}

int sp_ring_start(void)
{
	ENTER();
	if (g.ring)
		LEAVE(0);
	struct mbuf *mb = ring_tone();
	if (!mb)
		LEAVE(ENOMEM);
	struct config_audio *a = &conf_config()->audio;
	int err = play_tone(&g.ring, baresip_player(), mb, RING_SRATE, 1, -1, a->alert_mod,
			    a->alert_dev);
	mem_deref(mb);
	LEAVE(err);
}

int sp_ring_stop(void)
{
	ENTER();
	g.ring = mem_deref(g.ring);
	LEAVE(0);
}

int sp_network_changed(void)
{
	ENTER();
	refresh_local_addrs();
	LEAVE(uag_reset_transp(true, true));
}

void sp_strerror(int status, char *buf, size_t len)
{
	if (!buf || !len)
		return;
	(void)re_snprintf(buf, len, "%m", status);
}
