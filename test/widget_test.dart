import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sensors/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('sensors/settings');
  Map<dynamic, dynamic>? saved;

  setUp(() {
    saved = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'load':
            return {'pmSensorId': '84388', 'tempSensorId': '', 'refreshMinutes': 60};
          case 'openedFromWidget':
            return false;
          case 'save':
            saved = call.arguments as Map;
            return null;
        }
        return null;
      },
    );
  });

  testWidgets('loads settings and requires a temperature ID when temperature is shown', (
    tester,
  ) async {
    // Phone-shaped screen, tall enough that the floating Save button doesn't cover the controls.
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SensorsApp());
    await tester.pumpAndSettle();
    expect(find.text('84388'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Needed to show temperature, humidity or pressure'), findsOneWidget);
    expect(saved, isNull);

    await tester.enterText(find.widgetWithText(TextFormField, 'Temperature sensor ID'), '84389');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?['tempSensorId'], '84389');
    expect(saved?['refreshMinutes'], 60);
    expect(saved?['timeFormat'], 'system');
    expect(saved?['textColorAuto'], true);
    expect(saved?['showHumidity'], false);

    await tester.ensureVisible(find.text('12 h AM/PM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12 h AM/PM'));
    await tester.ensureVisible(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.text('2:44 PM'), findsOneWidget); // preview follows the format
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?['timeFormat'], '12h');
    expect(saved?['textColorAuto'], false);
    expect(saved?['textColor'], 0xFFFFFFFF);
  });
}
