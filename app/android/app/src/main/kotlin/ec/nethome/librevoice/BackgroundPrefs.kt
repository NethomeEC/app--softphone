package ec.nethome.librevoice

import android.content.Context

/** Preferencia "recibir llamadas en segundo plano", legible sin Flutter (al arrancar el móvil). */
object BackgroundPrefs {
    private const val FILE = "librevoice_native"
    private const val KEY = "background"

    fun setEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putBoolean(KEY, enabled).apply()
    }

    fun isEnabled(context: Context): Boolean =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getBoolean(KEY, false)
}
