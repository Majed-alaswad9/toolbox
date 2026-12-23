import CoreLocation
import CoreMotion
import Flutter
import UIKit

/// Streams the motion sensors and the compass while a page listens. None of
/// them needs a prompt: the compass gives magnetic north without a location.
final class DeviceSensors {
  private let motion = CMMotionManager()
  private let compass = Compass()
  private var streams: [Stream] = []

  init(messenger: FlutterBinaryMessenger) {
    let motion = motion
    streams = [
      Stream(
        start: { sink in
          motion.accelerometerUpdateInterval = 1.0 / 15
          motion.startAccelerometerUpdates(to: .main) { data, _ in
            guard let force = data?.acceleration else { return }
            // iOS counts in g and points the other way than Android, which
            // reads +9.8 m/s² on the axis that points up.
            let scale = -9.80665
            sink(Stream.list(force.x * scale, force.y * scale, force.z * scale))
          }
        },
        stop: motion.stopAccelerometerUpdates),
      Stream(
        start: { sink in
          motion.gyroUpdateInterval = 1.0 / 15
          motion.startGyroUpdates(to: .main) { data, _ in
            guard let rate = data?.rotationRate else { return }
            sink(Stream.list(rate.x, rate.y, rate.z))
          }
        },
        stop: motion.stopGyroUpdates),
      Stream(start: compass.start, stop: compass.stop),
    ]
    for (name, stream) in zip(["accelerometer", "gyroscope", "compass"], streams) {
      FlutterEventChannel(name: "com.ma.toolix/device/\(name)", binaryMessenger: messenger)
        .setStreamHandler(stream)
    }
  }

  /// iOS names no sensors, so this only says whether there is one.
  func facts(_ name: String) -> [String: Any]? {
    let present =
      switch name {
      case "accelerometer": motion.isAccelerometerAvailable
      case "gyroscope": motion.isGyroAvailable
      default: CLLocationManager.headingAvailable()
      }
    return present ? [:] : nil
  }

  private final class Stream: NSObject, FlutterStreamHandler {
    private let start: (@escaping FlutterEventSink) -> Void
    private let stop: () -> Void

    init(start: @escaping (@escaping FlutterEventSink) -> Void, stop: @escaping () -> Void) {
      self.start = start
      self.stop = stop
    }

    static func list(_ values: Double...) -> FlutterStandardTypedData {
      FlutterStandardTypedData(float64: values.withUnsafeBufferPointer { Data(buffer: $0) })
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
      -> FlutterError?
    {
      start(events)
      return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
      stop()
      return nil
    }
  }

  private final class Compass: NSObject, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private var sink: FlutterEventSink?

    func start(_ events: @escaping FlutterEventSink) {
      stop()
      sink = events
      let manager = CLLocationManager()
      manager.delegate = self
      manager.headingFilter = 1
      manager.headingOrientation = held()
      manager.startUpdatingHeading()
      self.manager = manager
    }

    func stop() {
      manager?.stopUpdatingHeading()
      manager = nil
      sink = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
      let held = held()
      if manager.headingOrientation != held {
        // This reading still follows the way the phone was held before.
        manager.headingOrientation = held
        return
      }
      // A negative accuracy says the heading can't be trusted.
      sink?(["heading": heading.magneticHeading, "margin": heading.headingAccuracy])
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
      true
    }

    /// The edge of the phone that is at the top of the screen now.
    private func held() -> CLDeviceOrientation {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      return switch scenes.first?.interfaceOrientation {
      // The device's names are the interface's the other way around.
      case .landscapeLeft: .landscapeRight
      case .landscapeRight: .landscapeLeft
      case .portraitUpsideDown: .portraitUpsideDown
      default: .portrait
      }
    }
  }
}
