/* config_site.h de pjproject para el softphone de Nethome.
 * Lo copian los scripts de build a third_party/pjproject/pjlib/include/pj/config_site.h.
 * Cualquier cambio aquí debe documentarse en CLAUDE.md (Reglas de pjproject). */
#pragma once

/* Señalización sólo sobre TLS; SRTP siempre disponible. */
#define PJ_HAS_SSL_SOCK            1
#define PJMEDIA_HAS_SRTP           1

/* Sin video en esta fase. */
#define PJMEDIA_HAS_VIDEO          0

/* Un softphone necesita pocas llamadas simultáneas. */
#define PJSUA_MAX_CALLS            4
#define PJSUA_MAX_ACC              4

/* Configuración recomendada por pjproject para clientes (menos memoria, más rendimiento). */
#include <pj/config_site_sample.h>
