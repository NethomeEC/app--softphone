package ec.nethome.librevoice

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Botones "Rechazar" / "Colgar" de las notificaciones. */
class CallActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val callId = intent.getIntExtra(MainActivity.EXTRA_CALL_ID, -1)
        if (intent.action == ACTION_END && callId >= 0) {
            Ringer.stop()
            CallNotifications.cancelIncoming(context, callId)
            SystemBridge.send("end", mapOf("callId" to callId))
        }
    }

    companion object {
        const val ACTION_END = "ec.nethome.librevoice.END_CALL"
    }
}
