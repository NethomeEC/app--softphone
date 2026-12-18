package ec.nethome.librevoice

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.content.Context
import android.content.Intent
import android.os.Build

/** Canales y notificaciones: llamada entrante, llamada en curso y "disponible". */
object CallNotifications {
    const val CHANNEL_INCOMING = "incoming_calls"
    /** Llamada entrante con la app delante: sin aviso emergente (ya se ve en la app). */
    const val CHANNEL_INCOMING_QUIET = "incoming_calls_quiet"
    const val CHANNEL_ONGOING = "ongoing_calls"
    const val CHANNEL_SERVICE = "background_service"
    const val ID_SERVICE = 1
    private const val ID_INCOMING_BASE = 1000

    fun createChannels(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannels(listOf(
            NotificationChannel(CHANNEL_INCOMING, context.getString(R.string.channel_incoming),
                NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(null, null) // el timbre lo pone Ringer
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            },
            NotificationChannel(CHANNEL_INCOMING_QUIET, context.getString(R.string.channel_incoming),
                NotificationManager.IMPORTANCE_LOW).apply {
                setSound(null, null)
                enableVibration(false)
            },
            NotificationChannel(CHANNEL_ONGOING, context.getString(R.string.channel_ongoing),
                NotificationManager.IMPORTANCE_LOW),
            NotificationChannel(CHANNEL_SERVICE, context.getString(R.string.channel_service),
                NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) },
        ))
    }

    private fun activityIntent(context: Context, action: String, callId: Int, request: Int): PendingIntent =
        PendingIntent.getActivity(
            context, request,
            Intent(context, MainActivity::class.java)
                .setAction(action)
                .putExtra(MainActivity.EXTRA_CALL_ID, callId)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun endIntent(context: Context, callId: Int, request: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, request,
            Intent(context, CallActionReceiver::class.java)
                .setAction(CallActionReceiver.ACTION_END)
                .putExtra(MainActivity.EXTRA_CALL_ID, callId),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    fun showIncoming(context: Context, callId: Int, number: String, name: String?) {
        val title = if (name.isNullOrBlank()) number else name
        val open = activityIntent(context, MainActivity.ACTION_SHOW_CALL, callId, callId * 4)
        val answer = activityIntent(context, MainActivity.ACTION_ANSWER, callId, callId * 4 + 1)
        val decline = endIntent(context, callId, callId * 4 + 2)
        val quiet = LibreVoiceApp.isInForeground
        val builder = Notification.Builder(context, if (quiet) CHANNEL_INCOMING_QUIET else CHANNEL_INCOMING)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle(title)
            .setContentText(context.getString(R.string.incoming_call))
            .setCategory(Notification.CATEGORY_CALL)
            .setOngoing(true)
            .setContentIntent(open)
        if (!quiet) builder.setFullScreenIntent(open, true)
        // CallStyle exige pantalla completa o servicio de llamada: con la app delante, acciones
        // normales en la notificación silenciosa.
        if (Build.VERSION.SDK_INT >= 31 && !quiet) {
            val person = Person.Builder().setName(title).setImportant(true).build()
            builder.setStyle(Notification.CallStyle.forIncomingCall(person, decline, answer))
        } else {
            builder.addAction(Notification.Action.Builder(null, context.getString(R.string.decline), decline).build())
            builder.addAction(Notification.Action.Builder(null, context.getString(R.string.answer), answer).build())
        }
        context.getSystemService(NotificationManager::class.java)
            .notify(ID_INCOMING_BASE + callId, builder.build())
    }

    fun cancelIncoming(context: Context, callId: Int) {
        context.getSystemService(NotificationManager::class.java).cancel(ID_INCOMING_BASE + callId)
    }

    /** Notificación del servicio en primer plano: llamada en curso o "disponible". */
    fun service(context: Context, inCall: Boolean, callId: Int?): Notification {
        val open = activityIntent(context, MainActivity.ACTION_SHOW_CALL, callId ?: 0, 0)
        if (inCall && callId != null) {
            val builder = Notification.Builder(context, CHANNEL_ONGOING)
                .setSmallIcon(R.drawable.ic_stat_call)
                .setContentTitle(context.getString(R.string.ongoing_call))
                .setCategory(Notification.CATEGORY_CALL)
                .setOngoing(true)
                .setContentIntent(open)
            val hangup = endIntent(context, callId, callId * 4 + 3)
            if (Build.VERSION.SDK_INT >= 31) {
                val person = Person.Builder().setName(context.getString(R.string.ongoing_call)).build()
                builder.setStyle(Notification.CallStyle.forOngoingCall(person, hangup))
            } else {
                builder.addAction(Notification.Action.Builder(null, context.getString(R.string.hang_up), hangup).build())
            }
            return builder.build()
        }
        return Notification.Builder(context, CHANNEL_SERVICE)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle(context.getString(R.string.app_name))
            .setContentText(context.getString(R.string.service_available))
            .setOngoing(true)
            .setContentIntent(open)
            .build()
    }
}
