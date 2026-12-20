import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/screens/add_dog_screen.dart';
import 'package:ulvenik/screens/main_layout.dart';
import 'package:ulvenik/screens/training_screen.dart';
import 'package:ulvenik/screens/training_session_screen.dart';
import 'package:ulvenik/widgets/ulvenik_bottom_nav.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('system back after using a pushed page\'s bottom bar returns Home', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MainLayout()));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
            bottomNavigationBar: UlvenikBottomNav(activeTab: UlvenikNavTab.more))));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.byType(UlvenikBottomNav), matching: find.text('Dogs')));
    await tester.pumpAndSettle();
    // Unwound to the tab shell rather than replacing it.
    expect(find.byType(MainLayout), findsOneWidget);
    expect(navigator.canPop(), isFalse);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0);
  });

  testWidgets('a Core account is not offered Trainer Pack dog types', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AddDogScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Client'), findsNothing);
    expect(find.text("Enter your dog's breed"), findsOneWidget);
    expect(find.text("Enter your dog's age"), findsOneWidget);
  });

  testWidgets('a new session waits for Start Session before completing', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: TrainingSessionScreen(
            isNewSession: true,
            session: TrainingSession(
                id: 't1',
                dogName: 'Rex',
                dogInitial: 'R',
                title: 'Session',
                dateLabel: '',
                date: DateTime(2026, 12, 20),
                status: SessionStatus.draft,
                dogColor: Colors.green))));
    await tester.pumpAndSettle();
    expect(find.text('Complete Session'), findsNothing);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.text('Delete Draft'), findsNothing);

    await tester.tap(find.text('Start Session'));
    await tester.pumpAndSettle();
    expect(find.text('Complete Session'), findsOneWidget);
    expect(find.text('Not started'), findsNothing);
  });
}
