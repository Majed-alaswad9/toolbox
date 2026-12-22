import Flutter
import QuickLook
import UIKit

/// Copies a saved file to a place the user picks in the system's save dialog,
/// and shows one with Quick Look. The system reads the file in both cases, so
/// one of any size stays out of memory.
final class FileExporter: NSObject, UIDocumentPickerDelegate, QLPreviewControllerDataSource {
  private let presenter: () -> UIViewController?
  private var pending: FlutterResult?
  private var shown: NSURL?
  private var opening = false

  private init(presenter: @escaping () -> UIViewController?) {
    self.presenter = presenter
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let exporter = FileExporter { [weak registrar] in registrar?.viewController }
    let channel = FlutterMethodChannel(
      name: "com.ma.toolix/files", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      let path = (call.arguments as? [String: Any])?["path"] as? String
      switch call.method {
      case "export": exporter.export(path, result)
      case "open": exporter.open(path, result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Replies true once the copy is placed and false when the user cancels.
  private func export(_ path: String?, _ result: @escaping FlutterResult) {
    guard pending == nil, let path, FileManager.default.fileExists(atPath: path),
      let presenter = presenter()
    else {
      return result(FlutterError(code: "io", message: nil, details: nil))
    }
    pending = result
    let picker = UIDocumentPickerViewController(
      forExporting: [URL(fileURLWithPath: path)], asCopy: true)
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  /// Replies once the preview opens. Quick Look can't change the file.
  private func open(_ path: String?, _ result: @escaping FlutterResult) {
    // UIKit shows nothing, and says nothing, from a view without a window.
    guard !opening, let path, FileManager.default.fileExists(atPath: path),
      let presenter = presenter(), presenter.viewIfLoaded?.window != nil,
      presenter.presentedViewController == nil
    else {
      return result(FlutterError(code: "io", message: nil, details: nil))
    }
    let url = NSURL(fileURLWithPath: path)
    guard QLPreviewController.canPreview(url) else {
      return result(FlutterError(code: "noApp", message: nil, details: nil))
    }
    shown = url
    let preview = QLPreviewController()
    preview.dataSource = self
    opening = true
    // UIKit can hold a preview back until the app is active.
    presenter.present(preview, animated: true) { [weak self] in
      self?.opening = false
      result(nil)
    }
  }

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { shown == nil ? 0 : 1 }

  func previewController(
    _ controller: QLPreviewController, previewItemAt index: Int
  ) -> QLPreviewItem {
    shown!
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    finish(!urls.isEmpty)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(false)
  }

  private func finish(_ saved: Bool) {
    pending?(saved)
    pending = nil
  }
}
