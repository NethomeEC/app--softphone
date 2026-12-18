package ec.nethome.librevoice

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * Servicio en primer plano. Sin llamada (y con "recibir en segundo plano" activo) mantiene
 * vivo el proceso para que la cuenta siga registrada: no hay servidor de push. Durante una
 * llamada declara phoneCall + microphone para poder usar el micrófono con la app cerrada.
 */
class CallService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!apply()) stopSelf()
        return START_STICKY
    }

    /** Devuelve false si ya no hace falta el servicio. */
    private fun apply(): Boolean {
        val inCall = SystemBridge.hasActiveCalls()
        if (!inCall && !SystemBridge.isBackgroundEnabled()) return false
        val callId = SystemBridge.connections.keys.firstOrNull()
        val notification = CallNotifications.service(this, inCall, callId)
        try {
            start(notification, if (inCall) callTypes() else idleType())
        } catch (e: Exception) {
            // Android puede negar el micrófono si la app no está en primer plano: seguir sin él.
            Log.w("LibreVoice", "startForeground: $e")
            try {
                start(notification, idleType())
            } catch (e2: Exception) {
                Log.w("LibreVoice", "startForeground (idle): $e2")
                return false
            }
        }
        return true
    }

    private fun start(notification: android.app.Notification, type: Int) {
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(CallNotifications.ID_SERVICE, notification, type)
        } else {
            startForeground(CallNotifications.ID_SERVICE, notification)
        }
    }

    private fun callTypes(): Int =
        if (Build.VERSION.SDK_INT >= 30) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        } else {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL
        }

    private fun idleType(): Int =
        if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        else ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL

    override fun onDestroy() {
        running = false
        super.onDestroy()
    }

    override fun onCreate() {
        super.onCreate()
        running = true
    }

    companion object {
        @Volatile private var running = false

        /** Arranca, actualiza o detiene el servicio según haya llamada o modo segundo plano. */
        fun update(context: Context) {
            val needed = SystemBridge.hasActiveCalls() || SystemBridge.isBackgroundEnabled()
            val intent = Intent(context, CallService::class.java)
            try {
                when {
                    needed -> context.startForegroundService(intent)
                    running -> context.stopService(intent)
                }
            } catch (e: Exception) {
                Log.w("LibreVoice", "CallService.update: $e")
            }
        }
    }
}
