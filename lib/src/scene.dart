import 'messages.g.dart';
import 'models.dart';

extension PointCodec on GeoPoint {
  WirePoint toWire() => WirePoint(latitude: latitude, longitude: longitude);
}

extension CameraCodec on MapCamera {
  WireCamera toWire() => WireCamera(center: center.toWire(), zoom: zoom);
}

Map<K, V> _index<K, V>(Iterable<V> items, K Function(V) keyOf) {
  final result = <K, V>{};
  for (final item in items) {
    final key = keyOf(item);
    if (result.containsKey(key)) {
      throw ArgumentError('Duplicate $K in map scene');
    }
    result[key] = item;
  }
  return Map.unmodifiable(result);
}

/// A synchronous snapshot: mutations to a caller's lists cannot change a pending patch.
final class Scene {
  Scene(
    this.options,
    Iterable<MapMarker> markers,
    Iterable<MapPolyline> polylines,
  ) : markers = _index(markers, (m) => m.id),
      lines = _index(polylines, (l) => l.id);

  final MapOptions options;
  final Map<MarkerId, MapMarker> markers;
  final Map<PolylineId, MapPolyline> lines;

  /// Null baseline means the provider state is unknown, so replace all owned overlays.
  WirePatch? diff(Scene? previous) {
    final patch = WirePatch(
      reset: previous == null,
      options: previous?.options == options
          ? null
          : WireOptions(
              layer: switch (options.layer) {
                MapBaseLayer.standard => WireLayer.standard,
                MapBaseLayer.satellite => WireLayer.satellite,
                MapBaseLayer.hybrid => WireLayer.hybrid,
              },
              appearance: switch (options.appearance) {
                MapAppearance.system => WireAppearance.system,
                MapAppearance.light => WireAppearance.light,
                MapAppearance.dark => WireAppearance.dark,
              },
            ),
      markers: [
        for (final marker in markers.values)
          if (previous?.markers[marker.id] != marker)
            WireMarker(
              id: marker.id.value,
              position: marker.position.toWire(),
              title: marker.title,
            ),
      ],
      removedMarkers: [
        if (previous != null)
          for (final id in previous.markers.keys)
            if (!markers.containsKey(id)) id.value,
      ],
      lines: [
        for (final line in lines.values)
          if (previous?.lines[line.id] != line)
            WireLine(
              id: line.id.value,
              points: line.points.map((p) => p.toWire()).toList(),
              argb: line.color.toARGB32(),
              width: line.width,
            ),
      ],
      removedLines: [
        if (previous != null)
          for (final id in previous.lines.keys)
            if (!lines.containsKey(id)) id.value,
      ],
    );
    if (patch.options == null &&
        patch.markers.isEmpty &&
        patch.removedMarkers.isEmpty &&
        patch.lines.isEmpty &&
        patch.removedLines.isEmpty) {
      return null;
    }
    return patch;
  }
}
