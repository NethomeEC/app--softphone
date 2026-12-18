package ec.nethome.librevoice

import android.os.Bundle
import android.telecom.Connection
import android.telecom.ConnectionRequest
import android.telecom.ConnectionService
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager

/**
 * ConnectionService autogestionado: el sistema conoce nuestras llamadas (audio, Bluetooth,
 * coche, reloj, prioridad frente a llamadas móviles) pero la interfaz la pone la app.
 */
class SipConnectionService : ConnectionService() {

    private fun ConnectionRequest.callExtras(): Bundle {
        val extras = extras ?: Bundle()
        return extras.getBundle(TelecomManager.EXTRA_INCOMING_CALL_EXTRAS)
            ?: extras.getBundle(TelecomManager.EXTRA_OUTGOING_CALL_EXTRAS)
            ?: extras
    }

    override fun onCreateIncomingConnection(
        account: PhoneAccountHandle?,
        request: ConnectionRequest,
    ): Connection {
        val extras = request.callExtras()
        val callId = extras.getInt(SystemBridge.EXTRA_CALL_ID, -1)
        val number = extras.getString(SystemBridge.EXTRA_NUMBER) ?: ""
        val name = extras.getString(SystemBridge.EXTRA_NAME)
        return SipConnection(applicationContext, callId, number, name, incoming = true).also {
            SystemBridge.connectionCreated(callId, it)
        }
    }

    override fun onCreateOutgoingConnection(
        account: PhoneAccountHandle?,
        request: ConnectionRequest,
    ): Connection {
        val extras = request.callExtras()
        val callId = extras.getInt(SystemBridge.EXTRA_CALL_ID, -1)
        val number = extras.getString(SystemBridge.EXTRA_NUMBER) ?: request.address?.schemeSpecificPart ?: ""
        return SipConnection(applicationContext, callId, number, null, incoming = false).also {
            SystemBridge.connectionCreated(callId, it)
        }
    }

    override fun onCreateIncomingConnectionFailed(account: PhoneAccountHandle?, request: ConnectionRequest) {
        SystemBridge.connectionFailed(request.callExtras().getInt(SystemBridge.EXTRA_CALL_ID, -1))
    }

    override fun onCreateOutgoingConnectionFailed(account: PhoneAccountHandle?, request: ConnectionRequest) {
        SystemBridge.connectionFailed(request.callExtras().getInt(SystemBridge.EXTRA_CALL_ID, -1))
    }
}
