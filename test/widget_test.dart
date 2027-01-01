import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sensors/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('sensors/settings');
  Map<dynamic, dynamic>? saved;
  late Map<String, Object> stored;
  final pmField = find.widgetWithText(TextFormField, 'Pollution sensor ID (PM2.5 / PM10)');
  final tempField = find.widgetWithText(TextFormField, 'Temperature sensor ID');
  final warning = find.textContaining('Please check this ID');

  setUp(() {
    saved = null;
    stored = {'pmSensorId': '84388', 'tempSensorId': '', 'refreshMinutes': 60};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'load':
            return stored;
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

  String textOf(WidgetTester tester, Finder field) =>
      tester.widget<TextFormField>(field).controller!.text;

  Future<void> open(WidgetTester tester) async {
    // Phone-shaped screen, tall enough that the floating Save button doesn't cover the controls.
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SensorsApp());
    await tester.pumpAndSettle();
  }

  testWidgets('guesses the temperature ID, with a warning, until the user sets it', (tester) async {
    stored = {};
    await open(tester);
    expect(textOf(tester, tempField), '');
    expect(warning, findsNothing);

    await tester.enterText(pmField, '100');
    await tester.pump();
    expect(textOf(tester, tempField), '101');
    expect(warning, findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?['tempSensorId'], '101');

    await tester.enterText(tempField, '555');
    await tester.pump();
    expect(warning, findsNothing);
    await tester.enterText(pmField, '200');
    await tester.pump();
    expect(textOf(tester, tempField), '555');
    expect(warning, findsNothing);
  });

  testWidgets('keeps a stored temperature ID', (tester) async {
    stored = {'pmSensorId': '100', 'tempSensorId': '555'};
    await open(tester);
    expect(warning, findsNothing);
    await tester.enterText(pmField, '200');
    await tester.pump();
    expect(textOf(tester, tempField), '555');
  });

  testWidgets('does not save a guessed ID when no temperature sensor value is shown', (
    tester,
  ) async {
    stored = {'pmSensorId': '100', 'tempSensorId': '', 'showTemperature': false};
    await open(tester);
    expect(textOf(tester, tempField), '101');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?['pmSensorId'], '100');
    expect(saved?['tempSensorId'], '');
  });

  testWidgets('loads settings and requires a temperature ID when temperature is shown', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('84388'), findsOneWidget);
    expect(textOf(tester, tempField), '84389');
    expect(warning, findsOneWidget);

    await tester.enterText(tempField, '');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Needed to show temperature, humidity or pressure'), findsOneWidget);
    expect(saved, isNull);

    await tester.enterText(tempField, '84389');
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
