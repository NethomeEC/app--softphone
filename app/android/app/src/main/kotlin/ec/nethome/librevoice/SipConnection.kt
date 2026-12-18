package ec.nethome.librevoice

import android.bluetooth.BluetoothDevice
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.OutcomeReceiver
import android.telecom.CallAudioState
import android.telecom.CallEndpoint
import android.telecom.CallEndpointException
import android.telecom.Connection
import android.telecom.DisconnectCause
import android.telecom.PhoneAccount
import android.telecom.TelecomManager

/** Una llamada SIP vista por Telecom. Las acciones del sistema se reenvían a Dart. */
class SipConnection(
    private val context: Context,
    val callId: Int,
    private val number: String,
    private val name: String?,
    incoming: Boolean,
) : Connection() {

    private var endpoints: List<CallEndpoint> = emptyList()

    init {
        connectionProperties = PROPERTY_SELF_MANAGED
        connectionCapabilities = CAPABILITY_HOLD or CAPABILITY_SUPPORT_HOLD or CAPABILITY_MUTE
        audioModeIsVoip = true
        setAddress(Uri.fromParts(PhoneAccount.SCHEME_SIP, number, null), TelecomManager.PRESENTATION_ALLOWED)
        if (!name.isNullOrBlank()) setCallerDisplayName(name, TelecomManager.PRESENTATION_ALLOWED)
        if (incoming) setRinging() else setDialing()
    }

    // ---------- Dart -> Telecom ----------

    fun markActive() {
        Ringer.stop()
        CallNotifications.cancelIncoming(context, callId)
        setActive()
    }

    fun markHeld(held: Boolean) = if (held) setOnHold() else setActive()

    fun finish(cause: Int) {
        Ringer.stop()
        CallNotifications.cancelIncoming(context, callId)
        setDisconnected(DisconnectCause(cause))
        destroy()
    }

    fun requestRoute(route: String) {
        if (Build.VERSION.SDK_INT >= 34) {
            val type = when (route) {
                "speaker" -> CallEndpoint.TYPE_SPEAKER
                "bluetooth" -> CallEndpoint.TYPE_BLUETOOTH
                "headset" -> CallEndpoint.TYPE_WIRED_HEADSET
                else -> CallEndpoint.TYPE_EARPIECE
            }
            val endpoint = endpoints.firstOrNull { it.endpointType == type } ?: return
            requestCallEndpointChange(endpoint, context.mainExecutor,
                object : OutcomeReceiver<Void, CallEndpointException> {
                    override fun onResult(result: Void?) {}
                    override fun onError(error: CallEndpointException) {}
                })
            return
        }
        @Suppress("DEPRECATION")
        when (route) {
            "speaker" -> setAudioRoute(CallAudioState.ROUTE_SPEAKER)
            "headset" -> setAudioRoute(CallAudioState.ROUTE_WIRED_HEADSET)
            "bluetooth" -> {
                val device = callAudioState?.supportedBluetoothDevices?.firstOrNull()
                if (device != null) requestBluetoothAudio(device) else setAudioRoute(CallAudioState.ROUTE_BLUETOOTH)
            }
            else -> setAudioRoute(CallAudioState.ROUTE_EARPIECE)
        }
    }

    // ---------- Telecom -> Dart ----------

    override fun onShowIncomingCallUi() {
        CallNotifications.showIncoming(context, callId, number, name)
        Ringer.start(context)
    }

    override fun onAnswer() {
        Ringer.stop()
        SystemBridge.send("answer", mapOf("callId" to callId))
    }

    override fun onAnswer(videoState: Int) = onAnswer()

    override fun onReject() {
        Ringer.stop()
        SystemBridge.send("end", mapOf("callId" to callId))
    }

    override fun onDisconnect() = SystemBridge.send("end", mapOf("callId" to callId))

    override fun onAbort() = SystemBridge.send("end", mapOf("callId" to callId))

    override fun onHold() = SystemBridge.send("hold", mapOf("callId" to callId, "hold" to true))

    override fun onUnhold() = SystemBridge.send("hold", mapOf("callId" to callId, "hold" to false))

    override fun onPlayDtmfTone(c: Char) = SystemBridge.send("dtmf", mapOf("callId" to callId, "digits" to c.toString()))

    override fun onSilence() = Ringer.stop()

    @Deprecated("Sustituido por onCallEndpointChanged en API 34")
    override fun onCallAudioStateChanged(state: CallAudioState) {
        if (Build.VERSION.SDK_INT >= 34) return
        val available = mutableListOf<String>()
        val mask = state.supportedRouteMask
        if (mask and CallAudioState.ROUTE_EARPIECE != 0) available += "earpiece"
        if (mask and CallAudioState.ROUTE_SPEAKER != 0) available += "speaker"
        if (mask and CallAudioState.ROUTE_BLUETOOTH != 0) available += "bluetooth"
        if (mask and CallAudioState.ROUTE_WIRED_HEADSET != 0) available += "headset"
        val current = when (state.route) {
            CallAudioState.ROUTE_SPEAKER -> "speaker"
            CallAudioState.ROUTE_BLUETOOTH -> "bluetooth"
            CallAudioState.ROUTE_WIRED_HEADSET -> "headset"
            else -> "earpiece"
        }
        val bt: BluetoothDevice? = state.activeBluetoothDevice ?: state.supportedBluetoothDevices.firstOrNull()
        sendRoutes(current, available, bluetoothName(bt))
    }

    override fun onAvailableCallEndpointsChanged(available: List<CallEndpoint>) {
        endpoints = available
        sendEndpoints(currentEndpoint)
    }

    private var currentEndpoint: CallEndpoint? = null

    override fun onCallEndpointChanged(endpoint: CallEndpoint) {
        currentEndpoint = endpoint
        sendEndpoints(endpoint)
    }

    private fun sendEndpoints(current: CallEndpoint?) {
        if (Build.VERSION.SDK_INT < 34) return
        fun type(e: CallEndpoint) = when (e.endpointType) {
            CallEndpoint.TYPE_SPEAKER -> "speaker"
            CallEndpoint.TYPE_BLUETOOTH -> "bluetooth"
            CallEndpoint.TYPE_WIRED_HEADSET -> "headset"
            else -> "earpiece"
        }
        val bt = endpoints.firstOrNull { it.endpointType == CallEndpoint.TYPE_BLUETOOTH }
        sendRoutes(current?.let(::type), endpoints.map(::type).distinct(), bt?.endpointName?.toString())
    }

    private fun sendRoutes(current: String?, available: List<String>, bluetoothName: String?) {
        SystemBridge.send(
            "audioRoutes",
            mapOf("callId" to callId, "current" to current, "available" to available, "bluetoothName" to bluetoothName),
        )
    }

    private fun bluetoothName(device: BluetoothDevice?): String? = try {
        device?.name
    } catch (_: SecurityException) {
        null // sin permiso BLUETOOTH_CONNECT: se muestra "Bluetooth"
    }
}
