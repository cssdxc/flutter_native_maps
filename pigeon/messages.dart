import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'flutter_native_maps',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/dev/flutternativemaps/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'dev.flutternativemaps'),
    swiftOut: [
      'ios/flutter_native_maps/Sources/flutter_native_maps/Messages.g.swift',
    ],
  ),
)
@HostApi()
abstract class MapHost {
  @async
  void initialize(WireCamera camera);
  void apply(WirePatch patch);
  void move(WireCamera camera, bool animated);
  void fit(
    WirePoint southWest,
    WirePoint northEast,
    double padding,
    bool animated,
  );
}

@FlutterApi()
abstract class MapEvents {
  void tapped(WirePoint point);
  void held(WirePoint point);
  void markerTapped(String id);
  void idle(WirePoint center, WireReason reason);
  void failed(String message);
}

enum WireReason { gesture, programmatic, unknown }

enum WireLayer { standard, satellite, hybrid }

enum WireAppearance { system, light, dark }

class WirePoint {
  WirePoint(this.latitude, this.longitude);
  double latitude;
  double longitude;
}

class WireCamera {
  WireCamera(this.center, this.zoom);
  WirePoint center;
  double zoom;
}

class WireOptions {
  WireOptions(this.layer, this.appearance);
  WireLayer layer;
  WireAppearance appearance;
}

class WireMarker {
  WireMarker(this.id, this.position, this.title);
  String id;
  WirePoint position;
  String? title;
}

class WireLine {
  WireLine(this.id, this.points, this.argb, this.width);
  String id;
  List<WirePoint> points;
  int argb;
  double width;
}

class WirePatch {
  WirePatch(
    this.reset,
    this.options,
    this.markers,
    this.removedMarkers,
    this.lines,
    this.removedLines,
  );
  bool reset;
  WireOptions? options;
  List<WireMarker> markers;
  List<String> removedMarkers;
  List<WireLine> lines;
  List<String> removedLines;
}
