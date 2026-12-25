import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'messages.g.dart';
import 'models.dart';
import 'scene.dart';
import 'session.dart';

const _viewType = 'dev.flutternativemaps/map';

/// A native map with declarative overlays. Change the key to recreate the view.
final class NativeMap extends StatefulWidget {
  NativeMap({
    super.key,
    required this.initialCamera,
    MapOptions options = const MapOptions(),
    Iterable<MapMarker> markers = const [],
    Iterable<MapPolyline> polylines = const [],
    this.onReady,
    this.onTap,
    this.onLongPress,
    this.onMarkerTap,
    this.onCameraIdle,
    required this.onError,
  }) : _scene = Scene(options, markers, polylines);

  /// Read only when the platform view is created, never on ordinary rebuilds.
  final MapCamera initialCamera;
  final Scene _scene;
  final ValueChanged<MapController>? onReady;
  final ValueChanged<GeoPoint>? onTap;
  final ValueChanged<GeoPoint>? onLongPress;
  final ValueChanged<MarkerId>? onMarkerTap;
  final void Function(GeoPoint center, CameraChangeReason reason)? onCameraIdle;

  /// Creation, rendering and synchronization failures. Commands throw instead.
  final ValueChanged<MapException> onError;

  @override
  State<NativeMap> createState() => _NativeMapState();
}

final class _NativeMapState extends State<NativeMap> implements MapEvents {
  String? _suffix;
  MapSession? _session;

  void _disconnect() {
    _session?.dispose();
    _session = null;
    if (_suffix case final suffix?) {
      MapEvents.setUp(null, messageChannelSuffix: suffix);
    }
    _suffix = null;
  }

  void _connect(int id) {
    if (!mounted) return;
    _disconnect();
    final suffix = _suffix = id.toString();
    MapEvents.setUp(this, messageChannelSuffix: suffix);
    final session = _session = MapSession(
      MapHost(messageChannelSuffix: suffix),
      (controller) => widget.onReady?.call(controller),
      (error) => widget.onError(error),
    );
    unawaited(session.start(widget.initialCamera, widget._scene));
  }

  @override
  void didUpdateWidget(NativeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session?.update(widget._scene);
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (defaultTargetPlatform) {
    TargetPlatform.iOS when !kIsWeb => UiKitView(
      viewType: _viewType,
      onPlatformViewCreated: _connect,
    ),
    // The SDK may attach a SurfaceView *after* the Flutter view was created.
    // Request hybrid composition up front rather than relying on surface detection.
    TargetPlatform.android when !kIsWeb => PlatformViewLink(
      viewType: _viewType,
      surfaceFactory: (_, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: const {},
        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
      ),
      onCreatePlatformView: (params) {
        final controller =
            PlatformViewsService.initExpensiveAndroidView(
                id: params.id,
                viewType: params.viewType,
                layoutDirection: Directionality.of(context),
                onFocus: () => params.onFocusChanged(true),
              )
              ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
              ..addOnPlatformViewCreatedListener(_connect);
        unawaited(controller.create());
        return controller;
      },
    ),
    _ => throw UnsupportedError('NativeMap requires iOS or Android.'),
  };

  @override
  void tapped(WirePoint point) => widget.onTap?.call(point.decodePoint());
  @override
  void held(WirePoint point) => widget.onLongPress?.call(point.decodePoint());
  @override
  void markerTapped(String id) => widget.onMarkerTap?.call(MarkerId(id));
  @override
  void idle(WirePoint center, WireReason reason) =>
      widget.onCameraIdle?.call(center.decodePoint(), switch (reason) {
        WireReason.gesture => CameraChangeReason.gesture,
        WireReason.programmatic => CameraChangeReason.programmatic,
        WireReason.unknown => CameraChangeReason.unknown,
      });
  @override
  void failed(String message) =>
      widget.onError(MapException(MapErrorCode.platform, message));
}

extension on WirePoint {
  GeoPoint decodePoint() => GeoPoint(latitude, longitude);
}
