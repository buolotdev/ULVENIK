import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/screens/sc_record_session_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('ticked activity appears in the S&C session', (tester) async {
    SCStore.instance.saveActivity(
        'Rex',
        SCActivity(
          id: 'a1',
          name: 'Sprint',
          measures: {SCMeasure.values.first},
          units: const {},
        ));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        const MaterialApp(home: SCRecordSessionScreen(dogName: 'Rex')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Activities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sprint'));
    await tester.pumpAndSettle();
    // The phone redraws the sheet while it is open (system bars, sync).
    tester.view.physicalSize = const Size(1080, 2340);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Sprint'), findsOneWidget);
  });
}
