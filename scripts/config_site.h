/* config_site.h de pjproject para el softphone de Nethome.
 * Lo copian los scripts de build a pjlib/include/pj/config_site.h.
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

#if defined(__ANDROID__)
    /* No usamos el preset PJ_CONFIG_ANDROID: desactiva el punto flotante y fuerza el
     * audio por JNI. Nuestra librería se carga con dlopen (dart:ffi), así que
     * JNI_OnLoad no se ejecuta y no hay JavaVM: usamos OpenSL ES (100% nativo). */
#   define PJMEDIA_AUDIO_DEV_HAS_ANDROID_JNI   0
#   define PJMEDIA_AUDIO_DEV_HAS_OPENSL        1
#   define PJMEDIA_AUDIO_DEV_HAS_PORTAUDIO     0
#   define PJMEDIA_HAS_L16_CODEC               0
#   define PJSIP_MAX_TSX_COUNT                 31
#   define PJSIP_MAX_DIALOG_COUNT              31
#else
#   if defined(__APPLE__)
#       include <TargetConditionals.h>
#       if TARGET_OS_IPHONE
#           define PJ_CONFIG_IPHONE            1
#       endif
#   endif
    /* Configuración recomendada por pjproject para clientes; incluye el preset de iPhone. */
#   include <pj/config_site_sample.h>
#endif
