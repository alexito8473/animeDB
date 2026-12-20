package com.animedb.anime_multi_platform

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        NativePlayerBridge.attach(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
            flutterEngine.renderer,
        )
        DisplayModeController.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "animedb/native_player_view",
            NativePlayerViewFactory(),
        )
    }

    override fun onDestroy() {
        NativePlayerBridge.detach()
        DisplayModeController.detach()
        super.onDestroy()
    }
}
