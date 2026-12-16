package com.ma.toolix

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var images: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        images = MethodChannel(
            messenger, "com.ma.toolix/images", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(ImageCodec(applicationContext)) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        images?.setMethodCallHandler(null)
        images = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
