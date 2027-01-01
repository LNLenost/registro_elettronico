package com.lnlenost.registroelettronico

import io.flutter.app.FlutterApplication
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugins.GeneratedPluginRegistrant

// workmanager 0.4.x: il task periodico gira su un engine che NON registra i
// plugin Flutter di default. Senza questo callback lo sfondo muore in silenzio
// (shared_preferences/db/firebase non esistono) => niente notifiche.
class RegistroApplication : FlutterApplication(), PluginRegistry.PluginRegistrantCallback {
    override fun register(engine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(engine)
    }
}
