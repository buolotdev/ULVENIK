import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/media_store.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/screens/sc_activity_library_screen.dart';
import 'package:ulvenik/screens/sc_analytics.dart';
import 'package:ulvenik/screens/sc_record_session_screen.dart';
import 'package:ulvenik/screens/sc_session_details_screen.dart';
import 'package:ulvenik/screens/sc_tab.dart';
import 'package:ulvenik/screens/statistics_tab.dart';
import 'package:ulvenik/screens/training_screen.dart';
import 'package:ulvenik/widgets/chart_kit.dart';

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

TrainingSession _training(DateTime at) => TrainingSession(
      id: 't1',
      dogName: 'Rex',
      dogInitial: 'R',
      title: 'One session',
      dateLabel: '',
      date: at,
      status: SessionStatus.completed,
      recordedDurationMinutes: 45,
      location: 'Field',
      recordedSkills: const [
        RecordedSkillEntry(id: 'k', skillName: 'Recall', exercises: [
          RecordedExerciseEntry(id: 'e', name: 'Whistle', repetitions: 3),
        ]),
      ],
      dogColor: Colors.green,
    );

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingSessionStore.sessionsNotifier.value = [];
  });

  test('counts use singular and plural wording', () {
    expect(ChartKit.count(1, 'session'), '1 session');
    expect(ChartKit.count(0, 'session'), '0 sessions');
    expect(ChartKit.count(1, 'activity'), '1 activity');
    expect(ChartKit.count(2, 'activity'), '2 activities');
    expect(ChartKit.leaders(const [0, 2, 0, 0, 2, 0, 0]), [1, 4]);
    expect(ChartKit.leaders(List.filled(7, 0)), isEmpty);
  });

  testWidgets('training analytics report exactly the one recorded session', (tester) async {
    final at = DateTime.now();
    final day = _days[at.weekday - 1];
    TrainingSessionStore.sessionsNotifier.value = [_training(at)];
    await _show(tester, const StatisticsTab(hasData: true, dogName: 'Rex'));

    expect(find.text('45m'), findsOneWidget);
    expect(find.textContaining('Most active day: $day', findRichText: true), findsOneWidget);
    // A year view labels every month.
    for (final m in ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']) {
      expect(find.text(m), findsOneWidget, reason: m);
    }

    await tester.tap(find.byKey(ValueKey('weekday-${at.weekday - 1}')));
    await tester.pumpAndSettle();
    expect(find.text('$day · 1 session'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('heat-${at.year}-${at.month}-${at.day}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('${at.year} · 1 session'), findsOneWidget);

    for (final (tab, noun) in [('Skills', 'skill'), ('Exercises', 'exercise'), ('Locations', 'location')]) {
      await tester.ensureVisible(find.text(tab).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(tab).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('weekday-${at.weekday - 1}')));
      await tester.pumpAndSettle();
      expect(find.text('$day · 1 $noun'), findsOneWidget);
      expect(find.textContaining('trained'), findsWidgets);
      expect(find.text('1 session'), findsOneWidget, reason: '$tab ranking');
    }
  });

  test('a sync reply keeps seconds, rewards, equipment and attachments', () {
    final store = SCStore.instance;
    final dog = DogsStore.instance.dogNameForId('d');
    store.saveSession(
        dog,
        SCSession(
          id: 'keep',
          name: 'S',
          at: DateTime.now(),
          durationSeconds: 11,
          rewards: ['Ball'],
          equipment: ['Mat'],
          media: ['a.jpg'],
        ));
    // An older server record with none of the extra fields.
    store.applySessionDelta({
      'record_id': 'keep',
      'record_version': 2,
      'record': {'sessionType': 'SC', 'dogId': 'd', 'name': 'S', 'durationMinutes': 0, 'structuredEntries': []},
    });
    var s = store.session(dog, 'keep')!;
    expect(s.durationSeconds, 11);
    expect(s.rewards, ['Ball']);
    expect(s.equipment, ['Mat']);
    expect(s.media, ['a.jpg']);

    // Another device reads them from the first entry.
    store.applySessionDelta({
      'record_id': 'other',
      'record_version': 1,
      'record': {
        'sessionType': 'SC',
        'dogId': 'd',
        'name': 'O',
        'durationMinutes': 1,
        'structuredEntries': [
          {
            'id': 'x',
            'name': 'X',
            'values': {},
            'session': {'seconds': 80, 'rewards': ['Tug'], 'equipment': [], 'media': ['b.mp4']},
          }
        ],
      },
    });
    s = store.session(dog, 'other')!;
    expect(s.durationSeconds, 80);
    expect(s.rewards, ['Tug']);
    expect(s.media, ['b.mp4']);
    store.deleteSession(dog, 'keep');
    store.deleteSession(dog, 'other');
  });

  test('durations are shown exactly', () {
    expect(scDurationSeconds(11), '11s');
    expect(scDurationSeconds(80), '1m 20s');
    expect(scDurationSeconds(1500), '25m');
    expect(scDurationSeconds(3900), '1h 5m');
  });

  test('archives and documents cannot be attached as photos', () async {
    expect(await isPhotoOrVideo(const MediaFile('a.zip', null, 1)), isFalse);
    expect(await isPhotoOrVideo(const MediaFile('a.pdf', null, 1)), isFalse);
    expect(await isPhotoOrVideo(const MediaFile('a.jpg', null, 1)), isTrue);
    expect(await isPhotoOrVideo(const MediaFile('a.mp4', null, 1)), isTrue);
  });

  testWidgets('the timer keeps a typed duration unless the user replaces it', (tester) async {
    await _show(tester, const SCRecordSessionScreen(dogName: 'Timer'));
    final minutes = find.byKey(const ValueKey('duration-min'));
    String typed() => tester.widget<TextField>(minutes).controller!.text;

    await tester.enterText(minutes, '20');
    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('Cancel Timer'));
    await tester.pump();
    expect(typed(), '20');

    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 11));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep entered'));
    await tester.pumpAndSettle();
    expect(typed(), '20');

    await tester.enterText(minutes, '');
    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 11));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(typed(), '');
    expect(tester.widget<TextField>(find.byKey(const ValueKey('duration-sec'))).controller!.text, '11');
  });

  testWidgets('the S&C tab has no templates and the library remembers its sort', (tester) async {
    await _show(tester, const SCTab(dogName: 'Sorter'));
    expect(find.text('Session Templates'), findsNothing);
    expect(find.text('S&C Session Heatmap'), findsOneWidget);

    SCStore.instance.saveActivity('Sorter', SCActivity(id: 'z', name: 'Zig'));
    await _show(tester, const SCActivityLibraryScreen(dogName: 'Sorter'));
    await tester.tap(find.text('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alphabetical'));
    await tester.pumpAndSettle();

    await _show(tester, const SizedBox());
    await _show(tester, const SCActivityLibraryScreen(dogName: 'Sorter'));
    await tester.tap(find.text('Sort'));
    await tester.pumpAndSettle();
    final row = find.widgetWithText(ListTile, 'Alphabetical');
    expect(find.descendant(of: row, matching: find.byIcon(Icons.check)), findsOneWidget);
  });

  testWidgets('progress keeps same-day readings apart', (tester) async {
    final store = SCStore.instance;
    store.saveActivity('Prog', SCActivity(id: 'p', name: 'Poles', measures: {SCMeasure.reps}));
    final now = DateTime.now();
    for (final (id, hour, reps) in [('p1', 9, 6.0), ('p2', 15, 8.0)]) {
      store.saveSession(
          'Prog',
          SCSession(id: id, name: id, at: DateTime(now.year, now.month, now.day, hour), entries: [
            SCEntry('p', 'Poles', {SCMeasure.reps: SCValue(reps, '')}),
          ]));
    }
    await _show(tester, const SingleChildScrollView(child: SCAnalytics(dogName: 'Prog')));
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.textContaining('09:00'), findsOneWidget);
    expect(find.textContaining('15:00'), findsOneWidget);
    expect(find.text('6.5'), findsNothing);
  });

  test('a renamed archive or PDF is rejected by its contents', () async {
    final dir = await Directory.systemTemp.createTemp('media');
    Future<MediaFile> file(String name, List<int> bytes) async {
      final f = await File('${dir.path}/$name').writeAsBytes(bytes);
      return MediaFile(name, f.path, bytes.length);
    }

    expect(await isPhotoOrVideo(await file('zip.jpg', [0x50, 0x4b, 3, 4])), isFalse);
    expect(await isPhotoOrVideo(await file('doc.mp4', [0x25, 0x50, 0x44, 0x46])), isFalse);
    expect(await isPhotoOrVideo(await file('real.jpg', [0xff, 0xd8, 0xff, 0xe0])), isTrue);
    await dir.delete(recursive: true);
  });

  testWidgets('session details say when an upload failed or a file is missing', (tester) async {
    final media = MediaStore.instance;
    media.addFiles('Upload', const [MediaFile('failed.jpg', null, 1)]);
    media.items('Upload').single.uploadFailed = true;
    SCStore.instance.saveSession(
        'Upload', SCSession(id: 'u1', name: 'U', at: DateTime.now(), media: ['failed.jpg', 'gone.jpg']));
    await _show(tester, const SCSessionDetailsScreen(dogName: 'Upload', sessionId: 'u1'));
    expect(find.textContaining('Upload failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Not available on this device'), findsOneWidget);
  });
}
