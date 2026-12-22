import Flutter
import UIKit
import UniformTypeIdentifiers

/// Copies a generated password. It stays on this device and leaves the
/// clipboard after two minutes.
enum SecretClipboard {
  private static let lifetime: TimeInterval = 120

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/clipboard", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "copySecret" else { return result(FlutterMethodNotImplemented) }
      guard let secret = call.arguments as? String else {
        return result(FlutterError(code: "arguments", message: nil, details: nil))
      }
      UIPasteboard.general.setItems(
        [[UTType.utf8PlainText.identifier: secret]],
        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(lifetime)])
      result(nil)
    }
  }
}
