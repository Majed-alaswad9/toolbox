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
      guard call.method == "pick" else { return result(FlutterMethodNotImplemented) }
      picker.pick(result)
    }
  }

  private func pick(_ result: @escaping FlutterResult) {
    guard pending == nil, let presenter = presenter() else {
      return result(FlutterError(code: "io", message: nil, details: nil))
    }
    sweep()
    pending = result
    // No library permission is needed: the picker runs outside the app.
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.preferredAssetRepresentationMode = .current
    let controller = PHPickerViewController(configuration: configuration)
    controller.delegate = self
    controller.presentationController?.delegate = self
    presenter.present(controller, animated: true)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(nil)
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let provider = results.first?.itemProvider else { return finish(nil) }
    guard let type = provider.registeredTypeIdentifiers.first(where: {
      UTType($0)?.conforms(to: .image) == true
    }) else {
      return finish(FlutterError(code: "io", message: nil, details: nil))
    }
    let title = provider.suggestedName
    provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
      // The system deletes its file when this closure returns.
      let response = Self.copy(url, title: title)
      DispatchQueue.main.async { self.finish(response) }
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
