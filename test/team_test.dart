import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';

void main() {
  test('Speech separates labelled enquiry fields', () {
    expect(
      spokenFields(
        'name Ramani phone 98765 43210 location Chennai area 400',
      )['phone'],
      '9876543210',
    );
    expect(
      spokenFields('പേര് രമണി സ്ഥലം ചെന്നൈ വിസ്തീർണം 400 നിരക്ക് 80 കൂലി 300'),
      {
        'name': 'രമണി',
        'site': 'ചെന്നൈ',
        'area': '400',
        'rate': '80',
        'labour': '300',
      },
    );
    expect(
      spokenFields(
        'area 400 rate 80 size 6 coverage 5.2 labour 300 minimum 800 maximum 1,600',
      )['max'],
      '1600',
    );
  });
  testWidgets('Start with company setup on a narrow display', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(const RidgeApp());
    await tester.pumpAndSettle();
    expect(find.text('Activate employee account'), findsOneWidget);
    expect(find.text('Company name'), findsOneWidget);
    expect(find.text('Register company'), findsOneWidget);
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    expect(find.text('Team sign in'), findsOneWidget);
    await tester.tap(find.text('Activate employee account').first);
    await tester.pumpAndSettle();
    expect(find.text('Activate employee'), findsOneWidget);
  });
}
