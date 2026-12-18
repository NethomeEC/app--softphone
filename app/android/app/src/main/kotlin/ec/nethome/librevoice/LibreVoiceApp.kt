package ec.nethome.librevoice

import android.app.Application
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Crea el motor de Flutter al arrancar el proceso y lo guarda en caché: así el motor SIP
 * (Dart + Rust) sigue vivo aunque se cierre la actividad, mientras el servicio en primer
 * plano mantenga el proceso. La actividad se engancha a este mismo motor.
 */
class LibreVoiceApp : Application() {
    override fun onCreate() {
        super.onCreate()
        val engine = FlutterEngine(this)
        SystemBridge.attach(this, engine.dartExecutor.binaryMessenger)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
    }

    companion object {
        const val ENGINE_ID = "main"
    }
}
