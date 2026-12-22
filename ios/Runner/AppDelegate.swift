import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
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
    }
  }
}
