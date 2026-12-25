import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_native_maps/flutter_native_maps.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('two independent native maps, camera, disposal', (tester) async {
    final controllers = <int, MapController>{};
    final errors = <MapException>[];
    final point = GeoPoint(37.8, -122.4);
    final camera = MapCamera(center: point, zoom: 12);
    Widget maps(List<int> ids) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          for (final id in ids)
            Expanded(
              key: ValueKey(id),
              child: NativeMap(
                initialCamera: camera,
                onReady: (c) => controllers[id] = c,
                onError: errors.add,
                markers: [MapMarker(id: MarkerId('pin'), position: point)],
                polylines: [
                  MapPolyline(
                    id: PolylineId('route'),
                    points: [point, GeoPoint(37.81, -122.42)],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    await tester.pumpWidget(maps([1, 2]));
    for (var i = 0; i < 150 && controllers.length < 2 && errors.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(errors, isEmpty);
    expect(controllers.length, 2);
    await controllers[1]!.moveCamera(camera);
    await tester.pumpWidget(maps([2]));
    await expectLater(
      controllers[1]!.moveCamera(camera),
      throwsA(isA<MapException>()),
    );
    await controllers[2]!.fitBounds(
      GeoBounds(southWest: point, northEast: GeoPoint(37.85, -122.3)),
      padding: 8,
    );
    await tester.pumpWidget(const SizedBox());
    expect(errors, isEmpty);
  });
}
