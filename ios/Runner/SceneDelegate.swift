import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      JsonInbox.receive(context.url)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    for context in URLContexts {
      JsonInbox.receive(context.url)
    }
  }
}

/// Handles the document association at launch and while the app is running.
/// The content is read under the security scope into memory, never saved by us.
enum JsonInbox {
  private static let limit = 1024 * 1024
  private static var channel: FlutterMethodChannel?
  private static var pending: [String: Any]?
  private static let reader = DispatchQueue(label: "com.ma.toolix.json-inbox")

  static func register(with messenger: FlutterBinaryMessenger) {
    let inbox = FlutterMethodChannel(name: "com.ma.toolix/json_inbox", binaryMessenger: messenger)
    channel = inbox
    inbox.setMethodCallHandler { call, result in
      guard call.method == "take" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let value = pending
      pending = nil
      result(value)
    }
  }

  static func receive(_ url: URL) {
    guard url.isFileURL, url.pathExtension.lowercased() == "json" else { return }
    // Acquire the temporary permission before passing the URL to the worker.
    let scoped = url.startAccessingSecurityScopedResource()
    reader.async {
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      let name = url.lastPathComponent
      var value: [String: Any] = ["name": name, "error": "unreadable"]
      // Coordinate reads of documents provided by Files or another app.
      var coordinationError: NSError?
      NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
        do {
          let handle = try FileHandle(forReadingFrom: readable)
          defer { try? handle.close() }
          var data = Data()
          while data.count <= limit {
            guard let chunk = try handle.read(upToCount: min(8192, limit + 1 - data.count)),
              !chunk.isEmpty else { break }
            data.append(chunk)
          }
          if data.count > limit {
            value = ["name": name, "error": "tooLarge"]
          } else {
            value = ["name": name, "bytes": FlutterStandardTypedData(bytes: data)]
          }
        } catch {
          // No file content or path in logs.
        }
      }
      let result = value
      DispatchQueue.main.async {
        pending = result
        channel?.invokeMethod("available", arguments: nil)
      }
    }
  }
}
