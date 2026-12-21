import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/screens/statistics_tab.dart';
import 'package:ulvenik/screens/training_screen.dart';
import 'package:ulvenik/screens/training_session_screen.dart';
import 'package:ulvenik/services/session_pdf.dart';
import 'package:ulvenik/services/weather.dart';

TrainingSession _session({
  String id = 's1',
  SessionStatus status = SessionStatus.draft,
  List<RecordedSkillEntry> skills = const [],
}) =>
    TrainingSession(
      id: id,
      dogName: 'Rex',
      dogInitial: 'R',
      title: 'Morning – recall',
      dateLabel: '',
      date: DateTime.now(),
      startTime: const TimeOfDay(hour: 0, minute: 0), // the 09:00 default is "in the future" before 9 am
      status: status,
      recordedDurationMinutes: status == SessionStatus.completed ? 45 : null,
      recordedSkills: skills,
      dogColor: Colors.green,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingSessionStore.sessionsNotifier.value = [];
  });

  test('weather shows the reading for the session hour, never a guess', () async {
    Weather.client = MockClient((_) async => http.Response(
        jsonEncode({
          'hourly': {
            'temperature_2m': List.generate(24, (h) => h + 0.4),
            'weather_code': List.filled(24, 3),
          }
        }),
        200));
    final now = DateTime.now();
    final ok = await Weather.at(51.5, -0.1, DateTime(now.year, now.month, now.day, 9));
    expect(ok.text, anyOf('9°C · Overcast', '9°F · Overcast'));

    Weather.client = MockClient((_) async => http.Response('down', 500));
    final failed = await Weather.at(51.5, -0.1, now);
    expect(failed.text, isNull);
    expect(failed.problem, isNotEmpty);
  });

  testWidgets('the timer starts with the session and can be paused', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: TrainingSessionScreen(isNewSession: true, session: _session())));
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsNothing);

    await tester.tap(find.text('Start Session'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);
    expect(TrainingSessionStore.findById('s1')!.pausedAt, isNotNull);
    expect(find.text('Record Video'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
  });

  test('renaming an exercise keeps its history and repetitions', () {
    TrainingSessionStore.sessionsNotifier.value = [
      _session(status: SessionStatus.completed, skills: const [
        RecordedSkillEntry(id: 'k', skillName: 'Recall', exercises: [
          RecordedExerciseEntry(id: 'e', name: 'Whistle', repetitions: 4),
        ]),
      ]),
    ];
    TrainingSessionStore.renameExercise('Recall', 'Whistle', 'Whistle Recall');
    TrainingSessionStore.renameSkill('Recall', 'Recalls');
    final skill = TrainingSessionStore.findById('s1')!.recordedSkills.single;
    expect(skill.skillName, 'Recalls');
    expect(skill.exercises.single.name, 'Whistle Recall');
    expect(skill.exercises.single.repetitions, 4);
  });

  testWidgets('statistics count only the sessions actually recorded', (tester) async {
    TrainingSessionStore.sessionsNotifier.value = [
      _session(status: SessionStatus.completed)
    ];
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: StatisticsTab(hasData: true, dogName: 'Rex')))));
    await tester.pumpAndSettle();
    expect(find.text('45m'), findsWidgets);
    expect(find.text('134'), findsNothing);
  });

  test('a completed session exports as a PDF file', () async {
    final bytes = await buildSessionPdf(_session(status: SessionStatus.completed));
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });
}
