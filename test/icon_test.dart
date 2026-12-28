import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:ridge/main.dart';

void main() {
  testWidgets(
    'Launcher changes follow the selected theme only when automatic',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final sent = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Launcher.channel,
        (call) async {
          expect(call.method, 'set');
          sent.add(call.arguments as String);
          return null;
        },
      );
      await Launcher.black.apply(Look.lagoon);
      expect(await Launcher.stored(), Launcher.black);
      await Launcher.white.apply(Look.clay);
      for (final l in Look.values) {
        await Launcher.automatic.apply(l);
      }
      expect(sent, ['Black', 'White', 'Teal', 'Atlantic', 'Terracotta']);
      expect(await Launcher.stored(), Launcher.automatic);
      await tester.pumpWidget(const RidgeApp(preview: []));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('App icon'));
      await tester.pumpAndSettle();
      expect(find.text('Follow app theme'), findsOneWidget);
      await tester.tap(find.text('Black'));
      await tester.pumpAndSettle();
      expect(sent.last, 'Black');
    },
  );
}
