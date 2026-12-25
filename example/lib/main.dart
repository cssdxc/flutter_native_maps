import 'package:material_ui/material_ui.dart';
import 'package:flutter_native_maps/flutter_native_maps.dart';

void main() => runApp(const MapExample());

class MapExample extends StatelessWidget {
  const MapExample({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff10634f)),
    home: const _MapPage(),
  );
}

class _MapPage extends StatefulWidget {
  const _MapPage();
  @override
  State<_MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<_MapPage> {
  static final _start = GeoPoint(37.7956, -122.3933);
  static final _end = GeoPoint(37.8087, -122.4098);
  static final _camera = MapCamera(
    center: GeoPoint(37.802, -122.401),
    zoom: 13,
  );
  static final _line = MapPolyline(
    id: PolylineId('waterfront'),
    points: [
      _start,
      GeoPoint(37.8022, -122.3991),
      GeoPoint(37.8063, -122.4032),
      _end,
    ],
  );
  MapController? _controller;
  GeoPoint? _pin;
  bool _dark = false;
  String _status = 'Starting map…';

  void _error(MapException error) => setState(() => _status = error.message);

  Future<void> _fit() async {
    try {
      await _controller!.fitBounds(
        GeoBounds(
          southWest: GeoPoint(_start.latitude, _end.longitude),
          northEast: GeoPoint(_end.latitude, _start.longitude),
        ),
        padding: 44,
      );
    } on MapException catch (error) {
      if (mounted) _error(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Flutter Native Maps'),
      actions: [
        IconButton(
          tooltip: 'Toggle appearance',
          icon: Icon(_dark ? Icons.light_mode : Icons.dark_mode),
          onPressed: () => setState(() => _dark = !_dark),
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: NativeMap(
            initialCamera: _camera,
            options: MapOptions(
              appearance: _dark ? MapAppearance.dark : MapAppearance.light,
            ),
            markers: [
              MapMarker(id: MarkerId('Ferry Building'), position: _start),
              MapMarker(id: MarkerId('Pier 39'), position: _end),
              if (_pin case final pin?)
                MapMarker(id: MarkerId('Custom pin'), position: pin),
            ],
            polylines: [_line],
            onReady: (controller) => setState(() {
              _controller = controller;
              _status = 'Long press to drop a pin';
            }),
            onLongPress: (point) => setState(() {
              _pin = point;
              _status = 'Pin placed';
            }),
            onMarkerTap: (id) => setState(() => _status = id.value),
            onError: _error,
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(child: Text(_status)),
                FilledButton(
                  onPressed: _controller == null ? null : _fit,
                  child: const Text('Fit route'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
