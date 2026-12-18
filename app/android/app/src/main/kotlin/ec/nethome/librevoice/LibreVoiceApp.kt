package ec.nethome.librevoice

import android.app.Activity
import android.app.Application
import android.os.Bundle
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
        registerActivityLifecycleCallbacks(VisibilityTracker)
    }

    /** Cuántas actividades están visibles: con la app delante no hace falta aviso emergente. */
    private object VisibilityTracker : ActivityLifecycleCallbacks {
        override fun onActivityStarted(activity: Activity) { started++ }
        override fun onActivityStopped(activity: Activity) { started-- }
        override fun onActivityCreated(activity: Activity, state: Bundle?) {}
        override fun onActivityResumed(activity: Activity) {}
        override fun onActivityPaused(activity: Activity) {}
        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
        override fun onActivityDestroyed(activity: Activity) {}
    }

    companion object {
        const val ENGINE_ID = "main"

        @Volatile
        private var started = 0

        /** La interfaz de la app está a la vista. */
        val isInForeground: Boolean get() = started > 0
    }
}
