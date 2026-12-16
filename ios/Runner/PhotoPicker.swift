import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Copies the file the system picker delivers. image_picker re-encodes every
/// photo on iOS, which inflates HEIC files and loses quality before we start.
/// The system itself can still re-encode some JPEGs before delivering them.
final class PhotoPicker: NSObject, PHPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private static let prefix = "toolix-pick-"
  private let presenter: () -> UIViewController?
  private var pending: FlutterResult?
  private var swept = false

  private init(presenter: @escaping () -> UIViewController?) {
    self.presenter = presenter
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let picker = PhotoPicker { [weak registrar] in registrar?.viewController }
    let channel = FlutterMethodChannel(
      name: "com.ma.toolix/photos", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "pick": picker.pick(result, limit: nil)
      case "pickMany":
        let limit = (call.arguments as? [String: Any])?["limit"] as? Int ?? 0
        guard limit > 1 else {
          return result(FlutterError(code: "io", message: nil, details: nil))
        }
        picker.pick(result, limit: limit)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  /// A nil [limit] picks one photo and replies with it alone. Otherwise the
  /// reply lists up to [limit] copies in the order chosen, with NSNull for
  /// each one that could not be copied.
  private var limit: Int?

  private func pick(_ result: @escaping FlutterResult, limit: Int?) {
    guard pending == nil, let presenter = presenter() else {
      return result(FlutterError(code: "io", message: nil, details: nil))
    }
    sweep()
    pending = result
    self.limit = limit
    // No library permission is needed: the picker runs outside the app.
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.preferredAssetRepresentationMode = .current
    if let limit {
      configuration.selectionLimit = limit
      configuration.selection = .ordered
    }
    let controller = PHPickerViewController(configuration: configuration)
    controller.delegate = self
    controller.presentationController?.delegate = self
    presenter.present(controller, animated: true)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(limit == nil ? nil : [Any]())
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard limit != nil else { return pickOne(results.first) }
    var copies = [Any](repeating: NSNull(), count: results.count)
    let group = DispatchGroup()
    let lock = NSLock()
    for (index, result) in results.enumerated() {
      group.enter()
      Self.load(result.itemProvider) { response in
        lock.lock()
        if !(response is FlutterError) { copies[index] = response }
        lock.unlock()
        group.leave()
      }
    }
    group.notify(queue: .main) { self.finish(copies) }
  }

  private func pickOne(_ result: PHPickerResult?) {
    guard let provider = result?.itemProvider else { return finish(nil) }
    Self.load(provider) { response in
      DispatchQueue.main.async { self.finish(response) }
    }
  }

  /// Replies with a copy's details or a FlutterError, on any queue.
  private static func load(_ provider: NSItemProvider, _ done: @escaping (Any) -> Void) {
    guard let type = provider.registeredTypeIdentifiers.first(where: {
      UTType($0)?.conforms(to: .image) == true
    }) else {
      return done(FlutterError(code: "io", message: nil, details: nil))
    }
    let title = provider.suggestedName
    provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
      // The system deletes its file when this closure returns.
      done(copy(url, title: title))
    }
  }

  private static func copy(_ url: URL?, title: String?) -> Any {
    guard let url, let caches = caches else {
      return FlutterError(code: "io", message: nil, details: nil)
    }
    let target = caches.appendingPathComponent(prefix + UUID().uuidString)
      .appendingPathExtension(url.pathExtension)
    do {
      try FileManager.default.copyItem(at: url, to: target)
      return ["path": target.path, "name": title]
    } catch {
      try? FileManager.default.removeItem(at: target)
      let full = (error as? CocoaError)?.code == .fileWriteOutOfSpace
      return FlutterError(code: full ? "ENOSPC" : "io", message: nil, details: nil)
    }
  }

  private func finish(_ response: Any?) {
    pending?(response)
    pending = nil
    limit = nil
  }

  /// Matches path_provider's temporary directory, where Dart may delete copies.
  private static var caches: URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
  }

  /// Removes copies left by a previous process, before this one makes any.
  private func sweep() {
    guard !swept, let caches = Self.caches else { return }
    swept = true
    let files = try? FileManager.default.contentsOfDirectory(
      at: caches, includingPropertiesForKeys: nil)
    for file in files ?? [] where file.lastPathComponent.hasPrefix(Self.prefix) {
      try? FileManager.default.removeItem(at: file)
    }
  }
}
