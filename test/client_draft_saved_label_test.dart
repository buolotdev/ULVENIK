import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/screens/dog_profile_screen.dart';
import 'package:ulvenik/screens/training_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('draft card shows when it was saved, not the session date',
      (tester) async {
    final now = DateTime.now();
    TrainingSessionStore.upsertSession(TrainingSession(
      id: 'saved-label',
      dogName: 'Luna',
      dogInitial: 'L',
      dogCategory: 'My Dogs',
      dogColor: Colors.green,
      title: 'Old date draft',
      dateLabel: 'Yesterday',
      date: now.subtract(const Duration(days: 1)),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      status: SessionStatus.draft,
      recordedSkills: const [],
      savedAt: now,
    ));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        const MaterialApp(home: DogProfileScreen(dogName: 'Luna')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved just now'), findsOneWidget);
    expect(find.textContaining('Saved yesterday'), findsNothing);
  });
}
