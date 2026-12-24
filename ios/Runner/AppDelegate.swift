import Flutter
import UIKit
import UserNotifications
import background_downloader

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Taps on download notifications reach the downloader through this.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// iOS can wake the app for a finished download before any scene, and so
  /// any plugin, exists.
  override func application(
    _ application: UIApplication,
    handleEventsForBackgroundURLSession identifier: String,
    completionHandler: @escaping () -> Void
  ) {
    if BDPlugin.handleEventsForBackgroundURLSession(
      identifier: identifier, completionHandler: completionHandler)
    {
      return
    }
    super.application(
      application, handleEventsForBackgroundURLSession: identifier,
      completionHandler: completionHandler)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ToolixImages") {
      ImageCodec.register(with: registrar.messenger())
      PhotoPicker.register(with: registrar)
      VideoProcessor.register(with: registrar.messenger())
      AudioPreview.register(with: registrar.messenger())
      NetworkInfo.register(with: registrar.messenger())
      PdfPages.register(with: registrar.messenger())
      TextModels.register(with: registrar.messenger())
      Speech.register(with: registrar.messenger())
      SoundRecorder.register(with: registrar.messenger())
      FileExporter.register(with: registrar)
      JsonInbox.register(with: registrar.messenger())
      SecretClipboard.register(with: registrar.messenger())
      DeviceDetails.register(with: registrar.messenger())
    }
  }
}
