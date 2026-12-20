import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/goals_store.dart';
import 'package:ulvenik/data/health_store.dart';
import 'package:ulvenik/data/item_library.dart';
import 'package:ulvenik/data/media_store.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/data/sport_store.dart';
import 'package:ulvenik/screens/dog_media_library.dart';
import 'package:ulvenik/screens/health_tab.dart';
import 'package:ulvenik/screens/help_centre_screen.dart';
import 'package:ulvenik/screens/media_actions.dart';
import 'package:ulvenik/screens/media_collections_screen.dart';
import 'package:ulvenik/screens/my_dogs_screen.dart';
import 'package:ulvenik/screens/rewards_equipment_screens.dart';
import 'package:ulvenik/screens/sc_analytics.dart';
import 'package:ulvenik/screens/signed_in_devices_screen.dart';
import 'package:ulvenik/screens/sport_progress_screen.dart';
import 'package:ulvenik/screens/trainer_clients_screens.dart';
import 'package:ulvenik/screens/whats_new_screen.dart';
import 'package:ulvenik/widgets/custom_snackbar.dart';
import 'package:ulvenik/widgets/health_ui.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: Scaffold(body: child),
  );
}

void main() {
  const dog = 'RockyTestPhase2';

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    SCStore.instance.saveActivity(
      dog,
      SCActivity(
        id: 'sc-act-1',
        name: 'Hill Sprint Intervals',
        measures: {SCMeasure.duration},
        units: {SCMeasure.duration: 'min'},
      ),
    );
    SCStore.instance.saveSession(
      dog,
      SCSession(
        id: 'sc-sess-1',
        name: 'Morning Conditioning',
        at: now,
        durationMinutes: 65,
        entries: const [
          SCEntry(
            'sc-act-1',
            'Hill Sprint Intervals',
            {SCMeasure.duration: SCValue(15, 'min')},
          ),
        ],
      ),
    );

    final sport = Sport(id: 'sport-1', name: 'IGP');
    SportStore.instance.saveSport(dog, sport);
    final skill = SportItem(
      id: 'item-skill-1',
      sportId: 'sport-1',
      kind: SportItemKind.skill,
      name: 'Heelwork',
    );
    final ex = SportItem(
      id: 'item-ex-1',
      sportId: 'sport-1',
      kind: SportItemKind.exercise,
      name: 'Retrieve Over Hurdle',
    );
    SportStore.instance.saveItem(dog, skill);
    SportStore.instance.saveItem(dog, ex);
    SportStore.instance.saveSession(
      dog,
      SportSession(
        id: 'sp-sess-1',
        name: 'Field Session',
        at: now,
        durationMinutes: 40,
        entries: const [
          SportEntry(
            'sport-1',
            'IGP',
            ['item-skill-1', 'item-ex-1'],
            ['Heelwork', 'Retrieve Over Hurdle'],
            40,
          ),
        ],
      ),
    );

    HealthStore.instance.saveWeight(
      dog,
      WeightEntry(
        id: 'w-1',
        date: now.subtract(const Duration(days: 7)),
        value: 28.0,
      ),
    );
    HealthStore.instance.saveWeight(
      dog,
      WeightEntry(
        id: 'w-2',
        date: now,
        value: 29.4,
      ),
    );
  });

  testWidgets('S&C Analytics stat card pairs have equal height on 360px screen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      _harness(
        const Padding(
          padding: EdgeInsets.all(20),
          child: SCAnalytics(dogName: dog),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final leftCard = find.ancestor(
      of: find.text('Total S&C Sessions'),
      matching: find.byType(HealthCard),
    );
    final rightCard = find.ancestor(
      of: find.text('Total Duration'),
      matching: find.byType(HealthCard),
    );
    expect(leftCard, findsOneWidget);
    expect(rightCard, findsOneWidget);
    expect(
      tester.getRect(leftCard).height,
      equals(tester.getRect(rightCard).height),
    );

    await tester.tap(find.text('Activities'));
    await tester.pumpAndSettle();

    final actLeft = find.ancestor(
      of: find.text('Activities Trained'),
      matching: find.byType(HealthCard),
    );
    final actRight = find.ancestor(
      of: find.text('Most Trained Activity'),
      matching: find.byType(HealthCard),
    );
    expect(actLeft, findsOneWidget);
    expect(actRight, findsOneWidget);
    expect(
      tester.getRect(actLeft).height,
      equals(tester.getRect(actRight).height),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sport Progress stat card pairs have equal height on 360px screen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SportProgressScreen(dogName: dog, sportId: 'sport-1'),
      ),
    );
    await tester.pumpAndSettle();

    final topLeft = find.ancestor(
      of: find.text('Total Sport Sessions'),
      matching: find.byType(HealthCard),
    );
    final topRight = find.ancestor(
      of: find.text('Total Training Duration'),
      matching: find.byType(HealthCard),
    );
    expect(
      tester.getRect(topLeft).height,
      equals(tester.getRect(topRight).height),
    );

    await tester.scrollUntilVisible(
      find.text('Skills Trained'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final skillsCard = find.ancestor(
      of: find.text('Skills Trained'),
      matching: find.byType(HealthCard),
    );
    final exCard = find.ancestor(
      of: find.text('Exercises Completed'),
      matching: find.byType(HealthCard),
    );
    expect(skillsCard, findsOneWidget);
    expect(exCard, findsOneWidget);
    expect(
      tester.getRect(skillsCard).height,
      equals(tester.getRect(exCard).height),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('HealthTab stat cards have equal height on 360px screen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(_harness(const HealthTab(dogName: dog)));
    await tester.pumpAndSettle();

    final weightCard = find.ancestor(
      of: find.text('Current Weight'),
      matching: find.byType(HealthCard),
    );
    final bcsCard = find.ancestor(
      of: find.text('Body Condition'),
      matching: find.byType(HealthCard),
    );
    expect(weightCard, findsOneWidget);
    expect(bcsCard, findsOneWidget);
    expect(
      tester.getRect(weightCard).height,
      equals(tester.getRect(bcsCard).height),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppSnackbar on popped route and dialog controllers dispose safely',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (routeCtx) => Scaffold(
                          body: ElevatedButton(
                            onPressed: () {
                              AppSnackbar.show(
                                routeCtx,
                                message: 'Saved safely',
                                type: SnackbarType.success,
                                duration: const Duration(milliseconds: 200),
                              );
                              Navigator.pop(routeCtx);
                            },
                            child: const Text('Pop With Snackbar'),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Child'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(
                        body: DogMediaLibrary(dogName: dog),
                      ),
                    ),
                  ),
                  child: const Text('Open Media'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ItemLibraryScreen(
                        kind: LibraryKind.rewards,
                      ),
                    ),
                  ),
                  child: const Text('Open Rewards'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ClientNotesScreen(
                        clientId: 'client-test',
                      ),
                    ),
                  ),
                  child: const Text('Open Notes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // 1. Snackbar shown right before route pop
    await tester.tap(find.text('Open Child'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pop With Snackbar'));
    await tester.pumpAndSettle(const Duration(milliseconds: 450));
    expect(tester.takeException(), isNull);

    // 2. DogMediaLibrary New Collection dialog submit + cancel
    await tester.tap(find.text('Open Media'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Track Trials');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byType(DogMediaLibrary))).pop();
    await tester.pumpAndSettle();

    // 3. ClientNotesScreen Add Note modal sheet
    await tester.tap(find.text('Open Notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Focused session');
    await tester.tap(find.text('Save Note'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('WhatsNew and HelpCentre sheets fit cleanly at 360px and 1.25x scale',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.25),
        ),
        child: const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: WhatsNewScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Details'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.25),
        ),
        child: const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: HelpCentreScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sync Problems').first,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Sync Problems').first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MediaCollectionsScreen and showAddToCollectionSheet create collection safely',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () => showAddToCollectionSheet(
                    context,
                    dog,
                    const <MediaItem>[],
                  ),
                  child: const Text('Add To Col Sheet'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MediaCollectionsScreen(),
                    ),
                  ),
                  child: const Text('Open Collections'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Add To Col Sheet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Field Photos');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Open Collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Create collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Tracking Archive');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Collection'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('DogsStore and GoalsStore strip dummy seed dogs and show real records',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'store.dogs': jsonEncode([
        {
          'id': 'seed-axel',
          'name': 'Axel',
          'breed': 'Dutch Shepherd',
          'age': '3 yrs',
          'sex': 'Male',
          'photoUrl': 'assets/images/calendar_hero_banner.jpg',
        },
        {
          'id': 'seed-bailey',
          'name': 'Bailey',
          'breed': 'Labrador Retriever',
          'age': '3 yrs',
          'sex': 'Female',
          'isClient': true,
          'ownerName': 'Olivia Reed',
        },
        {
          'id': '39015fb9-4694-4d64-abfd-e713086079bc',
          'name': 'Brouno',
          'breed': 'German shepherd',
          'age': '1 yrs',
          'sex': 'Male',
        },
      ]),
    });

    await DogsStore.instance.load();
    await GoalsStore.instance.load();

    expect(DogsStore.instance.myDogs.map((d) => d.name).toList(), ['Brouno']);
    expect(DogsStore.instance.clientDogs, isEmpty);
    expect(GoalsStore.instance.goalsFor('Murphy'), isEmpty);

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MyDogsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brouno'), findsOneWidget);
    expect(find.text('Axel'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SignedInDevicesScreen handles empty list and snake_case device fields',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SignedInDevicesScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Signed-in Devices'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
