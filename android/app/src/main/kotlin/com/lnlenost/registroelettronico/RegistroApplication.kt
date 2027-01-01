package com.lnlenost.registroelettronico

import be.tramckrijte.workmanager.WorkmanagerPlugin
import io.flutter.app.FlutterApplication
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.shim.ShimPluginRegistry
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugins.GeneratedPluginRegistrant

// workmanager 0.4.x: il task periodico gira su un FlutterEngine separato su
// cui NESSUN plugin viene registrato (lo shim v1 wrappa solo l'engine).
// Senza questo callback il background isolate muore in silenzio
// (shared_preferences/db/secure_storage inesistenti) => niente notifiche.
// ponytail: getEngine() via reflection perche' l'accessor non e' pubblico in
// tutte le versioni dell'embedding; da togliere se si aggiorna workmanager >=0.5.
class RegistroApplication : FlutterApplication(), PluginRegistry.PluginRegistrantCallback {
    override fun onCreate() {
        super.onCreate()
        WorkmanagerPlugin.setPluginRegistrantCallback(this)
    }

    override fun registerWith(registry: PluginRegistry) {
        val shim = registry as? ShimPluginRegistry ?: return
        val engine = ShimPluginRegistry::class.java
            .getMethod("getEngine").invoke(shim) as FlutterEngine
        GeneratedPluginRegistrant.registerWith(engine)
    }
}
