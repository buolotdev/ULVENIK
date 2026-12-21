import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulvenik/data/sport_store.dart';
import 'package:ulvenik/screens/billing_history_screen.dart';
import 'package:ulvenik/screens/sport_competition_screens.dart';
import 'package:ulvenik/screens/sport_progress_screen.dart';
import 'package:ulvenik/screens/subscription_details_screen.dart';
import 'package:ulvenik/screens/sport_items_screens.dart';
import 'package:ulvenik/screens/sport_screens.dart';
import 'package:ulvenik/screens/sport_session_screens.dart';

/// Liv's Part 3 tracker rows, on test data only.
const dog = 'Part3 Dog';
final store = SportStore.instance;

Future<void> show(WidgetTester tester, Widget screen) async {
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}

Competition comp(String id, DateTime date, {String? reminder, String status = 'Upcoming'}) => Competition(
    id: id, name: 'Trial $id', sportId: 'p3s', sportName: 'Agility', date: date, reminder: reminder, status: status);

void main() {
  setUpAll(() {
    store.saveSport(dog, Sport(id: 'p3s', name: 'Agility'));
    store.saveItem(dog, SportItem(id: 'p3k', sportId: 'p3s', kind: SportItemKind.skill, name: 'Weaves'));
    store.saveItem(
        dog,
        SportItem(
            id: 'p3e', sportId: 'p3s', kind: SportItemKind.exercise, name: 'Channel', skillId: 'p3k'));
  });

  test('REM-033/034 reminder times', () {
    final day = DateTime(2031, 5, 10);
    expect(comp('a', day, reminder: '1 Day Before').reminderAt, DateTime(2031, 5, 9, 9));
    expect(comp('a', day, reminder: 'At Event Time').reminderAt, isNull, reason: 'no invented event time');
    expect(comp('a', DateTime(2031, 5, 10, 14, 30), reminder: '1 Hour Before').reminderAt, DateTime(2031, 5, 10, 13, 30));
    expect(comp('a', day, reminder: 'Custom|2031-05-01T08:15:00').reminderAt, DateTime(2031, 5, 1, 8, 15));
    expect(comp('a', day, reminder: '1 Day Before', status: 'Cancelled').reminderAt, isNull);
  });

  test('CMP-030 past events leave Upcoming by themselves', () {
    final now = DateTime.now();
    expect(comp('b', now.subtract(const Duration(days: 1))).isUpcoming, isFalse);
    expect(comp('b', now.subtract(const Duration(days: 1))).status, 'Upcoming', reason: 'status stays truthful');
    expect(comp('b', now.add(const Duration(days: 2))).isUpcoming, isTrue);
  });

  test('SES-019 per-item values are kept on the entry', () {
    store.saveSession(
        dog,
        SportSession(id: 'p3x', name: 'Run', at: DateTime(2026, 3, 1), entries: const [
          SportEntry('p3s', 'Agility', ['p3e'], ['Channel'], null, reps: {'p3e': 4}, results: {'p3e': '12 sec'}),
        ]));
    final e = store.session(dog, 'p3x')!.entries.single;
    expect(e.reps['p3e'], 4);
    expect(e.results['p3e'], '12 sec');
    store.deleteSession(dog, 'p3x');
  });

  testWidgets('SES-017 from an exercise, sport, skill and exercise are preselected', (tester) async {
    await show(tester, const SportRecordSessionScreen(dogName: dog, sportId: 'p3s', itemId: 'p3e'));
    expect(find.text('Agility'), findsWidgets);
    expect(find.text('Weaves'), findsOneWidget);
    expect(find.text('Channel'), findsOneWidget);
    expect(find.text('Reps'), findsNWidgets(2), reason: 'measurements are never prefilled');
  });

  testWidgets('SES-016 main entry starts with no sport selected', (tester) async {
    await show(tester, const SportRecordSessionScreen(dogName: dog));
    expect(find.text('Add Sports'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Add Sports')).dy, lessThan(tester.getTopLeft(find.text('Time (optional)')).dy));
  });

  testWidgets('SPT-009 Record button sits above the three cards', (tester) async {
    await show(tester, const Scaffold(body: SportTab(dogName: dog)));
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(find.text('Record Sport Session'), findsOneWidget);
    expect(y('Record Sport Session'), lessThan(y('My Sports')));
    expect(y('My Sports'), lessThan(y('Competitions & Trials')));
    expect(y('Competitions & Trials'), lessThan(y('Sport Sessions')));
  });

  testWidgets('SKL-014 search matches the parent skill and can be empty', (tester) async {
    await show(tester, const SportItemsScreen(dogName: dog, sportId: 'p3s'));
    await tester.enterText(find.byType(TextField), 'weav');
    await tester.pumpAndSettle();
    expect(find.text('Channel'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching skills or exercises.'), findsOneWidget);
  });

  testWidgets('REM-032/033 and CMP-027 competition form', (tester) async {
    await show(tester, const CompetitionFormScreen(dogName: dog, sportId: 'p3s'));
    expect(find.text('Add Competition or Trial'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Enter level or class'), 200, scrollable: list);
    expect(find.text('Enter level or class'), findsOneWidget);
  });

  testWidgets('CAL-035 Complete only proposes Completed until saved', (tester) async {
    final c = comp('p3c', DateTime.now().add(const Duration(days: 9)));
    store.saveCompetition(dog, c);
    await show(tester, CompetitionFormScreen(dogName: dog, competition: c, initialStatus: 'Completed'));
    expect(store.competition(dog, 'p3c')!.status, 'Upcoming');
    await tester.tap(find.text('Save Competition'));
    await tester.pumpAndSettle();
    expect(store.competition(dog, 'p3c')!.status, 'Completed');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('changed screens lay out on a narrow phone, scrolled to the end', (tester) async {
    const long = 'A very long name that somebody might really type for this';
    store.saveSport(dog, Sport(id: 'n', name: long, description: long));
    store.saveItem(dog, SportItem(id: 'nk', sportId: 'n', kind: SportItemKind.skill, name: long, notes: long));
    store.saveItem(
        dog, SportItem(id: 'ne', sportId: 'n', kind: SportItemKind.exercise, name: '$long 2', skillId: 'nk'));
    store.saveSession(
        dog,
        SportSession(id: 'ns', name: long, at: DateTime.now(), durationMinutes: 90, entries: const [
          SportEntry('n', long, ['nk', 'ne'], [long, long], 40, reps: {'nk': 120}, results: {'ne': long}),
          SportEntry('p3s', 'Agility', ['p3e'], ['Channel'], 30),
        ]));
    final c = Competition(
        id: 'nc',
        name: long,
        sportId: 'n',
        sportName: long,
        date: DateTime.now().add(const Duration(days: 3, hours: 1)),
        location: long,
        placement: long,
        reminder: '1 Day Before',
        custom: [CompetitionResult(long, long)]);
    store.saveCompetition(dog, c);

    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final screens = <String, Widget>{
      'tab': const Scaffold(body: SportTab(dogName: dog)),
      'my sports': const MySportsScreen(dogName: dog),
      'sport': const SportDetailScreen(dogName: dog, sportId: 'n'),
      'items': const SportItemsScreen(dogName: dog, sportId: 'n'),
      'skill': const SportItemDetailsScreen(dogName: dog, itemId: 'nk'),
      'exercise': const SportItemDetailsScreen(dogName: dog, itemId: 'ne'),
      'item form': const SportItemFormScreen(dogName: dog, sportId: 'n', kind: SportItemKind.exercise),
      'record': const SportRecordSessionScreen(dogName: dog, sportId: 'n', itemId: 'ne'),
      'session': const SportSessionDetailsScreen(dogName: dog, sessionId: 'ns'),
      'history': const SportSessionsHistoryScreen(dogName: dog),
      'progress': const SportProgressScreen(dogName: dog, sportId: 'n'),
      'competitions': const CompetitionsScreen(dogName: dog),
      'competition': const CompetitionDetailsScreen(dogName: dog, competitionId: 'nc'),
      'competition form': CompetitionFormScreen(dogName: dog, competition: c),
      'subscription': const SubscriptionDetailsScreen(),
      'billing': const BillingHistoryScreen(),
    };
    final broken = <String>[];
    for (final e in screens.entries) {
      await tester.pumpWidget(MaterialApp(key: ValueKey(e.key), home: e.value));
      await tester.pump(const Duration(seconds: 1));
      var error = tester.takeException();
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      for (var i = 0; i < 12 && error == null && list.evaluate().isNotEmpty; i++) {
        await tester.drag(list.first, const Offset(0, -500), warnIfMissed: false);
        await tester.pump(const Duration(seconds: 1));
        error = tester.takeException();
      }
      if (error != null) {
        broken.add('${e.key}');
        debugPrint(error is FlutterError ? error.toStringDeep() : '$error');
      }
    }
    expect(broken, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
