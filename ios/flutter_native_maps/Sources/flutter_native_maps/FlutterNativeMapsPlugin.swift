import Flutter
import MapKit

public final class FlutterNativeMapsPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    registrar.register(MapFactory(registrar.messenger()), withId: "dev.flutternativemaps/map")
  }
}

private final class MapFactory: NSObject, FlutterPlatformViewFactory {
  let messenger: FlutterBinaryMessenger
  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    PlatformMap(frame: frame, messenger: messenger, suffix: String(viewId))
  }
}

// Register the adapter, not this owner: messenger handlers retain their API.
// The platform view must be free to deinit and unregister those handlers.
private final class PlatformMap: NSObject, FlutterPlatformView {
  let adapter: AppleMap
  let messenger: FlutterBinaryMessenger
  let suffix: String

  init(frame: CGRect, messenger: FlutterBinaryMessenger, suffix: String) {
    self.messenger = messenger
    self.suffix = suffix
    adapter = AppleMap(
      frame: frame, events: MapEvents(binaryMessenger: messenger, messageChannelSuffix: suffix))
    super.init()
    MapHostSetup.setUp(binaryMessenger: messenger, api: adapter, messageChannelSuffix: suffix)
  }
  func view() -> UIView { adapter.map }
  deinit {
    MapHostSetup.setUp(binaryMessenger: messenger, api: nil, messageChannelSuffix: suffix)
    adapter.dispose()
  }
}
