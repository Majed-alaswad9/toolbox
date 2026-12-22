package com.ma.toolix

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var video: VideoProcessor? = null
    private var audio: AudioPreview? = null
    private var images: MethodChannel? = null
    private var network: NetworkInfo? = null
    private var pdf: MethodChannel? = null
    private var pages: PdfPages? = null
    private var clipboard: SecretClipboard? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        video = VideoProcessor(applicationContext, messenger)
        audio = AudioPreview(applicationContext, messenger)
        images = MethodChannel(
            messenger, "com.ma.toolix/images", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(ImageCodec(applicationContext)) }
        network = NetworkInfo(this, messenger)
        clipboard = SecretClipboard(applicationContext, messenger)
        pages = PdfPages()
        pdf = MethodChannel(
            messenger, "com.ma.toolix/pdf", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(pages) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (network?.onPermissionResult(requestCode) != true) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        video?.dispose()
        video = null
        audio?.dispose()
        audio = null
        images?.setMethodCallHandler(null)
        images = null
        network?.dispose()
        network = null
        clipboard?.dispose()
        clipboard = null
        pdf?.setMethodCallHandler(null)
        pdf = null
        pages = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
