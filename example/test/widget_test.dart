import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_native_maps/flutter_native_maps.dart';
import 'package:flutter_native_maps_example/main.dart';

void main() {
  testWidgets('the example shares one map across theme changes', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var creations = 0;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') creations++;
      return null;
    });
    await tester.pumpWidget(const MapExample());
    await tester.pump();
    final map = tester.element(find.byType(NativeMap));
    await tester.tap(find.byTooltip('Toggle appearance'));
    await tester.pump();
    expect(tester.element(find.byType(NativeMap)), same(map));
    expect(creations, 1);
  });
}
