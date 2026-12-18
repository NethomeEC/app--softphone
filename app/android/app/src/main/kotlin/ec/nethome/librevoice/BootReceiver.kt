package ec.nethome.librevoice

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Tras reiniciar el móvil (o actualizar la app): si el usuario activó "recibir llamadas en
 * segundo plano", arranca el servicio. El proceso crea el motor de Flutter (LibreVoiceApp),
 * que vuelve a registrar la cuenta guardada.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED ->
                if (BackgroundPrefs.isEnabled(context)) CallService.update(context)
        }
    }
}
