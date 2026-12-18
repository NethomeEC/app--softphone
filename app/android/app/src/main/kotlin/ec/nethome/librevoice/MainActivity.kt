package ec.nethome.librevoice

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun getCachedEngineId(): String = LibreVoiceApp.ENGINE_ID

    /** El motor (y el registro SIP) sobrevive a la actividad. */
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleCallIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleCallIntent(intent)
    }

    /** Abierta desde la notificación de llamada: mostrar sobre la pantalla de bloqueo. */
    private fun handleCallIntent(intent: Intent?) {
        val callId = intent?.getIntExtra(EXTRA_CALL_ID, -1) ?: -1
        if (callId < 0) return
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        if (intent?.action == ACTION_ANSWER) SystemBridge.answerFromNotification(callId)
    }

    override fun onDestroy() {
        setShowWhenLocked(false)
        setTurnScreenOn(false)
        super.onDestroy()
    }

    companion object {
        const val ACTION_ANSWER = "ec.nethome.librevoice.ANSWER"
        const val ACTION_SHOW_CALL = "ec.nethome.librevoice.SHOW_CALL"
        const val EXTRA_CALL_ID = "callId"
    }
}
