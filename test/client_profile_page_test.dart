import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/screens/profile_page_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('profile counts real sessions and hides Trainer Pack without it',
      (tester) async {
    final dog = DogsStore.instance
        .create(name: 'Profile Test Dog', breed: '', age: '', sex: '');
    SCStore.instance.saveSession(
      dog.name,
      SCSession(
        id: SCStore.instance.newId(),
        name: 'Sprints',
        at: DateTime.now(),
        durationSeconds: 600,
        entries: const [],
      ),
    );
    tester.view.physicalSize = const Size(400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: ProfilePageScreen(hasTrainerPack: false, hasSportPack: false)));
    await tester.pumpAndSettle();

    expect(find.text('TRAINER PACK'), findsNothing);
    expect(find.text('My Clients'), findsNothing);
    expect(find.text('1 Day'), findsOneWidget);

    await tester.tap(find.text('Current Training Streak'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 session · 10 min'), findsOneWidget);
    expect(find.textContaining('+1 Day Streak'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });
}
