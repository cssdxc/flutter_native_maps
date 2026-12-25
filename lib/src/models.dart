import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

void _range(double value, String name, num min, num max) {
  if (!value.isFinite || value < min || value > max) {
    throw ArgumentError.value(value, name, 'Expected $min … $max');
  }
}

/// A WGS-84 coordinate in degrees, latitude first.
@immutable
final class GeoPoint {
  GeoPoint(this.latitude, this.longitude) {
    _range(latitude, 'latitude', -90, 90);
    _range(longitude, 'longitude', -180, 180);
  }
  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      latitude == other.latitude &&
      longitude == other.longitude;
  @override
  int get hashCode => Object.hash(latitude, longitude);
}

/// West > east means the interval crosses the antimeridian.
@immutable
final class GeoBounds {
  GeoBounds({required this.southWest, required this.northEast}) {
    if (southWest.latitude > northEast.latitude) {
      throw ArgumentError('South latitude cannot exceed north latitude.');
    }
  }
  final GeoPoint southWest;
  final GeoPoint northEast;
}

/// North-up camera. Zoom 0 spans 256 logical pixels around the world.
/// Providers may clamp the requested zoom to their supported range.
@immutable
final class MapCamera {
  MapCamera({required this.center, required this.zoom}) {
    _range(zoom, 'zoom', 0, 22);
  }
  final GeoPoint center;
  final double zoom;
}

enum MapBaseLayer { standard, satellite, hybrid }

enum MapAppearance { system, light, dark }

enum CameraChangeReason { gesture, programmatic, unknown }

/// Appearance affects supported map labels and UI, not satellite imagery.
@immutable
final class MapOptions {
  const MapOptions({
    this.layer = MapBaseLayer.standard,
    this.appearance = MapAppearance.system,
  });
  final MapBaseLayer layer;
  final MapAppearance appearance;

  @override
  bool operator ==(Object other) =>
      other is MapOptions &&
      layer == other.layer &&
      appearance == other.appearance;
  @override
  int get hashCode => Object.hash(layer, appearance);
}

@immutable
sealed class _OverlayId {
  _OverlayId(this.value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, 'id', 'Must not be blank');
    }
  }
  final String value;
  @override
  bool operator ==(Object other) =>
      other is _OverlayId &&
      runtimeType == other.runtimeType &&
      value == other.value;
  @override
  int get hashCode => Object.hash(runtimeType, value);
}

final class MarkerId extends _OverlayId {
  MarkerId(super.value);
}

final class PolylineId extends _OverlayId {
  PolylineId(super.value);
}

@immutable
final class MapMarker {
  const MapMarker({required this.id, required this.position, this.title});
  final MarkerId id;
  final GeoPoint position;
  final String? title;

  @override
  bool operator ==(Object other) =>
      other is MapMarker &&
      id == other.id &&
      position == other.position &&
      title == other.title;
  @override
  int get hashCode => Object.hash(id, position, title);
}

@immutable
final class MapPolyline {
  MapPolyline({
    required this.id,
    required Iterable<GeoPoint> points,
    this.color = const Color(0xff2366dc),
    this.width = 5,
  }) : points = List.unmodifiable(points) {
    if (this.points.length < 2) {
      throw ArgumentError('A polyline requires at least two points.');
    }
    if (!width.isFinite || width <= 0) {
      throw ArgumentError.value(width, 'width');
    }
  }
  final PolylineId id;
  final List<GeoPoint> points;
  final Color color;

  /// Stroke width in logical pixels.
  final double width;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapPolyline &&
          id == other.id &&
          color == other.color &&
          width == other.width &&
          listEquals(points, other.points);
  @override
  int get hashCode => Object.hash(id, color, width, Object.hashAll(points));
}

enum MapErrorCode {
  configuration,
  serviceUnavailable,
  invalidViewport,
  disposed,
  platform,
}

final class MapException implements Exception {
  const MapException(this.code, this.message);
  final MapErrorCode code;
  final String message;
  @override
  String toString() => 'MapException(${code.name}): $message';
}
