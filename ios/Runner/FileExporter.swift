import Flutter
import UIKit

/// Copies a saved file to a place the user picks in the system's save dialog.
/// The system copies it, so a file of any size stays out of memory.
final class FileExporter: NSObject, UIDocumentPickerDelegate {
  private let presenter: () -> UIViewController?
  private var pending: FlutterResult?

  private init(presenter: @escaping () -> UIViewController?) {
    self.presenter = presenter
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let exporter = FileExporter { [weak registrar] in registrar?.viewController }
    let channel = FlutterMethodChannel(
      name: "com.ma.toolix/files", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "export" else { return result(FlutterMethodNotImplemented) }
      exporter.export((call.arguments as? [String: Any])?["path"] as? String, result)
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
