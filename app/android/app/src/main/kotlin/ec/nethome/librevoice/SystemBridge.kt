package ec.nethome.librevoice

import android.content.ComponentName
import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.telecom.DisconnectCause
import android.telecom.PhoneAccount
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Puente entre Dart (canal `librevoice/system`) y el sistema: Telecom (ConnectionService
 * autogestionado), notificaciones, servicio en primer plano y cambios de red.
 *
 * Todo se ejecuta en el hilo principal.
 */
object SystemBridge : MethodChannel.MethodCallHandler {
    private const val TAG = "LibreVoice"
    const val EXTRA_CALL_ID = "librevoice.callId"
    const val EXTRA_NUMBER = "librevoice.number"
    const val EXTRA_NAME = "librevoice.name"

    private lateinit var app: Context
    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    /** Conexiones de Telecom activas, por id de llamada SIP. */
    val connections = mutableMapOf<Int, SipConnection>()

    /** Llamadas que Dart reportó pero Telecom aún no ha creado (o rechazó). */
    private val pendingNames = mutableMapOf<Int, Pair<String, String?>>()

    /** "Contestar" pulsado en la notificación antes de que Dart estuviera listo. */
    private var pendingAnswer: Int? = null
    private var backgroundEnabled = false
    private var lastNetwork: Network? = null

    fun attach(context: Context, messenger: BinaryMessenger) {
        app = context.applicationContext
        channel = MethodChannel(messenger, "librevoice/system").also { it.setMethodCallHandler(this) }
        CallNotifications.createChannels(app)
    }

    val phoneAccountHandle: PhoneAccountHandle
        get() = PhoneAccountHandle(ComponentName(app, SipConnectionService::class.java), "librevoice")

    private val telecom: TelecomManager
        get() = app.getSystemService(TelecomManager::class.java)

    // ---------- Dart -> sistema ----------

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "init" -> {
                    registerPhoneAccount()
                    watchNetwork()
                    result.success(mapOf("dnsServers" to dnsServers()))
                }
                "reportIncoming" -> {
                    reportIncoming(call.id(), call.argument<String>("number") ?: "", call.argument("name"))
                    result.success(null)
                }
                "reportOutgoing" -> {
                    reportOutgoing(call.id(), call.argument<String>("number") ?: "")
                    result.success(null)
                }
                "reportConnected" -> {
                    connections[call.id()]?.markActive()
                    CallService.update(app)
                    result.success(null)
                }
                "reportEnded" -> {
                    reportEnded(call.id(), call.argument<String>("reason") ?: "remote")
                    result.success(null)
                }
                "reportHold" -> {
                    connections[call.id()]?.markHeld(call.argument<Boolean>("hold") == true)
                    result.success(null)
                }
                "reportMuted" -> result.success(null) // Telecom no expone silencio en llamadas propias
                "setAudioRoute" -> {
                    val route = call.argument<String>("route") ?: ""
                    connections.values.firstOrNull()?.requestRoute(route)
                    result.success(null)
                }
                "setBackgroundMode" -> {
                    backgroundEnabled = call.argument<Boolean>("enabled") == true
                    BackgroundPrefs.setEnabled(app, backgroundEnabled)
                    CallService.update(app)
                    result.success(null)
                }
                "takePendingAnswer" -> {
                    result.success(pendingAnswer)
                    pendingAnswer = null
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            Log.w(TAG, "${call.method}: $e")
            result.error("native", e.message, null)
        }
    }

    private fun MethodCall.id(): Int = (argument<Number>("callId") ?: -1).toInt()

    private fun registerPhoneAccount() {
        val account = PhoneAccount.builder(phoneAccountHandle, app.getString(R.string.app_name))
            .setCapabilities(PhoneAccount.CAPABILITY_SELF_MANAGED)
            .setSupportedUriSchemes(listOf(PhoneAccount.SCHEME_SIP, PhoneAccount.SCHEME_TEL))
            .build()
        telecom.registerPhoneAccount(account)
    }

    private fun reportIncoming(callId: Int, number: String, name: String?) {
        pendingNames[callId] = number to name
        val extras = Bundle().apply {
            putInt(EXTRA_CALL_ID, callId)
            putString(EXTRA_NUMBER, number)
            putString(EXTRA_NAME, name)
            putParcelable(TelecomManager.EXTRA_INCOMING_CALL_ADDRESS, Uri.fromParts(PhoneAccount.SCHEME_SIP, number, null))
        }
        try {
            telecom.addNewIncomingCall(phoneAccountHandle, extras)
        } catch (e: SecurityException) {
            // Sin cuenta de Telecom (p. ej. desactivada por el usuario): sólo la notificación.
            Log.w(TAG, "addNewIncomingCall: $e")
            CallNotifications.showIncoming(app, callId, number, name)
            Ringer.start(app)
        }
    }

    private fun reportOutgoing(callId: Int, number: String) {
        pendingNames[callId] = number to null
        val extras = Bundle().apply {
            putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, phoneAccountHandle)
            putBundle(TelecomManager.EXTRA_OUTGOING_CALL_EXTRAS, Bundle().apply {
                putInt(EXTRA_CALL_ID, callId)
                putString(EXTRA_NUMBER, number)
            })
        }
        try {
            telecom.placeCall(Uri.fromParts(PhoneAccount.SCHEME_SIP, number, null), extras)
        } catch (e: SecurityException) {
            Log.w(TAG, "placeCall: $e")
        }
        CallService.update(app)
    }

    private fun reportEnded(callId: Int, reason: String) {
        pendingNames.remove(callId)
        Ringer.stop()
        CallNotifications.cancelIncoming(app, callId)
        val cause = when (reason) {
            "local" -> DisconnectCause.LOCAL
            "rejected" -> DisconnectCause.REJECTED
            "missed" -> DisconnectCause.MISSED
            "failed" -> DisconnectCause.ERROR
            else -> DisconnectCause.REMOTE
        }
        connections.remove(callId)?.finish(cause)
        CallService.update(app)
    }

    // ---------- sistema -> Dart ----------

    fun hasActiveCalls(): Boolean = connections.isNotEmpty() || pendingNames.isNotEmpty()
    fun isBackgroundEnabled(): Boolean = backgroundEnabled || BackgroundPrefs.isEnabled(app)

    fun pendingCallInfo(callId: Int): Pair<String, String?>? = pendingNames[callId]

    fun connectionCreated(callId: Int, connection: SipConnection) {
        connections[callId] = connection
        CallService.update(app)
    }

    /** Telecom no admitió la llamada (p. ej. hay una llamada de emergencia en curso). */
    fun connectionFailed(callId: Int) {
        if (callId >= 0) send("end", mapOf("callId" to callId))
    }

    fun answerFromNotification(callId: Int) {
        Ringer.stop()
        CallNotifications.cancelIncoming(app, callId)
        if (channel == null) pendingAnswer = callId
        send("answer", mapOf("callId" to callId))
    }

    fun send(method: String, args: Map<String, Any?>) {
        main.post { channel?.invokeMethod(method, args) }
    }

    // ---------- red ----------

    private fun watchNetwork() {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        lastNetwork = cm.activeNetwork
        cm.registerDefaultNetworkCallback(object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) = changed(network)
            override fun onLinkPropertiesChanged(network: Network, lp: LinkProperties) = changed(network)
        })
    }

    private val notifyNetwork = Runnable { send("networkChanged", mapOf("dnsServers" to dnsServers())) }

    /** Servidores DNS de la red activa: libre no puede leerlos en Android (no hay resolv.conf). */
    private fun dnsServers(): List<String> {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val lp = cm.getLinkProperties(cm.activeNetwork) ?: return emptyList()
        return lp.dnsServers.mapNotNull { it.hostAddress?.substringBefore('%') }
    }

    private fun changed(network: Network) {
        if (network == lastNetwork) return
        lastNetwork = network
        // Espera a que la red se asiente (varias señales seguidas al cambiar de Wi-Fi a datos).
        main.removeCallbacks(notifyNetwork)
        main.postDelayed(notifyNetwork, 1500)
    }
}
