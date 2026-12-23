import Flutter
import UIKit

/// Reads the device, its battery, storage, screen and sensors for the device tools.
/// Nothing here needs a prompt or identifies the device.
final class DeviceDetails: NSObject, FlutterStreamHandler {
  private static var shared: DeviceDetails?
  private var observers: [NSObjectProtocol] = []
  private let sensors: DeviceSensors

  private init(messenger: FlutterBinaryMessenger) {
    sensors = DeviceSensors(messenger: messenger)
  }

  static func register(with messenger: FlutterBinaryMessenger) {
    let details = DeviceDetails(messenger: messenger)
    shared = details
    FlutterMethodChannel(name: "com.ma.toolix/device", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "device": result(device())
        case "battery": result(battery())
        case "storage":
          // iOS may have to look for files it can clear.
          DispatchQueue.global(qos: .userInitiated).async {
            let answer = storage()
            DispatchQueue.main.async { result(answer) }
          }
        case "screen": result(screen())
        case "accelerometer", "gyroscope", "compass":
          result(
            details.sensors.facts(call.method)
              ?? FlutterError(code: "missing", message: nil, details: nil))
        default: result(FlutterMethodNotImplemented)
        }
      }
    FlutterEventChannel(name: "com.ma.toolix/device/battery", binaryMessenger: messenger)
      .setStreamHandler(details)
  }

  // MARK: Battery changes

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    _ = onCancel(withArguments: nil)
    UIDevice.current.isBatteryMonitoringEnabled = true
    observers = [
      UIDevice.batteryLevelDidChangeNotification,
      UIDevice.batteryStateDidChangeNotification,
      .NSProcessInfoPowerStateDidChange,
    ].map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
        events(nil)
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    UIDevice.current.isBatteryMonitoringEnabled = false
    return nil
  }

  // MARK: Reading

  private static func device() -> [String: Any?] {
    let device = UIDevice.current
    var code = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
    if code == nil {
      var info = utsname()
      uname(&info)
      code = withUnsafeBytes(of: &info.machine) { bytes in
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
      }
    }
    return [
      "model": device.model,
      "code": code,
      "manufacturer": "Apple",
      "system": device.systemName,
      "version": device.systemVersion,
    ]
  }

  private static func battery() -> [String: Any?] {
    let device = UIDevice.current
    // Without monitoring, iOS reports no level. The listener turns it off.
    if !device.isBatteryMonitoringEnabled { device.isBatteryMonitoringEnabled = true }
    let state: String? =
      switch device.batteryState {
      case .charging: "charging"
      case .full: "full"
      case .unplugged: "unplugged"
      default: nil
      }
    return [
      "level": device.batteryLevel < 0 ? nil : Int((device.batteryLevel * 100).rounded()),
      "state": state,
      "saver": ProcessInfo.processInfo.isLowPowerModeEnabled,
      // Since iOS 17, apps get the level in steps of about 5%.
      "rounded": ProcessInfo.processInfo.isOperatingSystemAtLeast(
        OperatingSystemVersion(majorVersion: 17, minorVersion: 0, patchVersion: 0)),
    ]
  }

  private static func storage() -> Any {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    guard
      let values = try? home.resourceValues(forKeys: [
        .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
        .volumeAvailableCapacityForImportantUsageKey,
      ]), let total = values.volumeTotalCapacity
    else { return FlutterError(code: "unavailable", message: nil, details: nil) }
    // Counts what iOS can clear on its own, as Settings does.
    let clearable = values.volumeAvailableCapacityForImportantUsage ?? 0
    let available = clearable > 0 ? clearable : Int64(values.volumeAvailableCapacity ?? 0)
    return ["total": Int64(total), "available": available]
  }

  private static func screen() -> [String: Any?] {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let screen = scenes.first?.screen ?? UIScreen.main
    let points = screen.fixedCoordinateSpace.bounds.size
    return [
      "width": Int(screen.nativeBounds.width),
      "height": Int(screen.nativeBounds.height),
      // Some phones draw at another size and scale it to the panel.
      "drawnWidth": Int((points.width * screen.scale).rounded()),
      "drawnHeight": Int((points.height * screen.scale).rounded()),
      "ratio": Double(screen.scale),
      "refresh": Double(screen.maximumFramesPerSecond),
    ]
  }
}
