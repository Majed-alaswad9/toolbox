import CoreLocation
import CoreTelephony
import Flutter
import Network
import NetworkExtension
import UIKit

/// Reads the device's connections for Network info. Everything except the
/// Wi-Fi name works without a prompt. The name needs precise location and the
/// Access Wi-Fi Information entitlement, and is asked for only on a tap.
final class NetworkInfo: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private static var shared: NetworkInfo?
  private let queue = DispatchQueue(label: "com.ma.toolix.network", qos: .userInitiated)
  private var monitor: NWPathMonitor?
  private var latest: Network.NWPath?
  private var sink: FlutterEventSink?
  private var location: CLLocationManager?
  private var asking: FlutterResult?

  static func register(with messenger: FlutterBinaryMessenger) {
    let info = NetworkInfo()
    shared = info
    let methods = FlutterMethodChannel(name: "com.ma.toolix/network", binaryMessenger: messenger)
    methods.setMethodCallHandler { call, result in info.handle(call, result) }
    FlutterEventChannel(name: "com.ma.toolix/network/changes", binaryMessenger: messenger)
      .setStreamHandler(info)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "snapshot":
      currentPaths { path, wifi, cellular in
        let snapshot = Self.snapshot(path, wifiPath: wifi, cellularPath: cellular)
        DispatchQueue.main.async { result(snapshot) }
      }
    case "wifiName":
      let ask = (call.arguments as? [String: Any])?["ask"] as? Bool ?? false
      wifiName(ask: ask, result)
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Changes

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { [weak self] path in
      self?.latest = path
      DispatchQueue.main.async { self?.sink?(nil) }
    }
    monitor.start(queue: queue)
    self.monitor = monitor
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    monitor?.cancel()
    monitor = nil
    queue.async { self.latest = nil }
    sink = nil
    return nil
  }

  /// The default path plus the Wi-Fi and mobile paths. A VPN hides the other
  /// two from the default path, so each gets its own short-lived monitor.
  private func currentPaths(
    _ done: @escaping (Network.NWPath, Network.NWPath?, Network.NWPath?) -> Void
  ) {
    queue.async {
      var main = self.latest
      var wifi: Network.NWPath?
      var cellular: Network.NWPath?
      let group = DispatchGroup()
      var monitors: [NWPathMonitor] = []
      func first(_ monitor: NWPathMonitor, _ keep: @escaping (Network.NWPath) -> Void) {
        group.enter()
        var answered = false
        monitor.pathUpdateHandler = { path in
          guard !answered else { return }
          answered = true
          keep(path)
          group.leave()
        }
        monitors.append(monitor)
        monitor.start(queue: self.queue)
      }
      // Set only while the screen watches for changes.
      if main == nil { first(NWPathMonitor()) { main = $0 } }
      first(NWPathMonitor(requiredInterfaceType: .wifi)) { wifi = $0 }
      first(NWPathMonitor(requiredInterfaceType: .cellular)) { cellular = $0 }
      group.notify(queue: self.queue) {
        monitors.forEach { $0.cancel() }
        done(main!, wifi, cellular)
      }
    }
  }

  // MARK: Snapshot

  private static func snapshot(
    _ path: Network.NWPath, wifiPath: Network.NWPath?, cellularPath: Network.NWPath?
  ) -> [String: Any?] {
    // Under a VPN these paths list their interface but report unsatisfied,
    // so presence is what counts.
    func present(_ own: Network.NWPath?, _ type: NWInterface.InterfaceType) -> NWInterface? {
      (own?.availableInterfaces ?? []).first { $0.type == type }
        ?? path.availableInterfaces.first { $0.type == type }
    }
    let wifi = present(wifiPath, .wifi)
    let cellular = present(cellularPath, .cellular)
    let primary = path.status == .satisfied ? path.availableInterfaces.first : nil
    // Tunnels show up as "other" interfaces named utun or ipsec.
    let vpn =
      primary.map {
        $0.type == .other && ($0.name.hasPrefix("utun") || $0.name.hasPrefix("ipsec"))
      } ?? false
    // A VPN reports its own gateway on every path.
    func gateway(_ own: Network.NWPath?) -> String? {
      vpn ? nil : own?.gateways.lazy.compactMap(address).first
    }
    var transports: [String] = []
    if let primary {
      if vpn {
        transports.append("vpn")
        if wifi != nil {
          transports.append("wifi")
        } else if cellular != nil {
          transports.append("cellular")
        } else if path.usesInterfaceType(.wiredEthernet) {
          transports.append("ethernet")
        }
      } else {
        transports.append(name(of: primary.type))
      }
    }
    let radio = currentRadio()
    return [
      "transports": transports,
      "interface": primary?.name,
      "online": path.status == .satisfied,
      "metered": path.isExpensive,
      "lowData": path.isConstrained,
      "wifi": wifi.map { interface -> [String: Any?] in
        [
          "interface": interface.name,
          "gateway": gateway(wifiPath),
        ]
      },
      "cellular": (cellular != nil || radio != nil)
        ? [
          "radio": radio,
          "interface": cellular?.name,
          "gateway": gateway(cellularPath),
        ] as [String: Any?] : nil,
    ]
  }

  private static func name(of type: NWInterface.InterfaceType) -> String {
    switch type {
    case .wifi: return "wifi"
    case .cellular: return "cellular"
    case .wiredEthernet: return "ethernet"
    default: return "other"
    }
  }

  private static func address(_ endpoint: Network.NWEndpoint) -> String? {
    guard case let .hostPort(host, _) = endpoint else { return nil }
    switch host {
    case .ipv4(let address): return "\(address)"
    case .ipv6(let address): return "\(address)"
    case .name(let name, _): return name
    @unknown default: return nil
    }
  }

  /// The radio carrying mobile data, such as CTRadioAccessTechnologyLTE.
  private static func currentRadio() -> String? {
    let telephony = CTTelephonyNetworkInfo()
    guard let radios = telephony.serviceCurrentRadioAccessTechnology else { return nil }
    if let data = telephony.dataServiceIdentifier, let radio = radios[data] { return radio }
    return radios.values.first
  }

  // MARK: Wi-Fi name

  private func wifiName(ask: Bool, _ result: @escaping FlutterResult) {
    queue.async {
      // Asking on the main thread can stall the interface.
      let enabled = CLLocationManager.locationServicesEnabled()
      DispatchQueue.main.async {
        guard enabled else { return result(Self.failure("locationOff")) }
        let manager = self.location ?? CLLocationManager()
        manager.delegate = self
        self.location = manager
        switch manager.authorizationStatus {
        case .notDetermined:
          guard ask else { return result(Self.failure("denied")) }
          guard self.asking == nil else { return result(Self.failure("busy")) }
          self.asking = result
          manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
          result(Self.failure(ask ? "blocked" : "denied"))
        default:
          self.readName(manager, result)
        }
      }
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard let result = asking, manager.authorizationStatus != .notDetermined else { return }
    asking = nil
    switch manager.authorizationStatus {
    case .denied, .restricted: result(Self.failure("denied"))
    default: readName(manager, result)
    }
  }

  private func readName(_ manager: CLLocationManager, _ result: @escaping FlutterResult) {
    guard manager.accuracyAuthorization == .fullAccuracy else {
      return result(Self.failure("imprecise"))
    }
    // Returns nothing without Wi-Fi, on the simulator, or when the app lacks
    // the Access Wi-Fi Information entitlement.
    NEHotspotNetwork.fetchCurrent { network in
      DispatchQueue.main.async {
        if let name = network?.ssid, !name.isEmpty {
          result(name)
        } else {
          result(Self.failure("unavailable"))
        }
      }
    }
  }

  private static func failure(_ code: String) -> FlutterError {
    FlutterError(code: code, message: nil, details: nil)
  }
}
