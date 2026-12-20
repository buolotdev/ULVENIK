import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/screens/app_settings_screen.dart';
import 'package:ulvenik/screens/backup_sync_screen.dart';
import 'package:ulvenik/screens/billing_history_screen.dart';
import 'package:ulvenik/screens/subscription_details_screen.dart';

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('SC-025 compatible units convert, unlike ones never mix', () {
    expect(scConvert(const SCValue(2, 'min'), 'sec'), 120);
    expect(scConvert(const SCValue(1500, 'm'), 'km'), 1.5);
    expect(scConvert(const SCValue(5, 'kg'), 'kg'), 5);
    expect(scConvert(const SCValue(1, 'kg'), 'm'), isNull);
    expect(scConvert(const SCValue(3, ''), 'sec'), isNull);
  });

  testWidgets('PRO-002 subscription shows no invented dates or usage', (tester) async {
    await _show(tester, const SubscriptionDetailsScreen(hasTrainerPack: true));
    expect(find.textContaining('2025'), findsNothing);
    expect(find.textContaining('2027'), findsNothing);
    expect(find.textContaining('Renewal date'), findsWidgets);
  });

  testWidgets('billing history has no sample receipts', (tester) async {
    await _show(tester, const BillingHistoryScreen());
    expect(find.textContaining('INV-'), findsNothing);
    expect(find.text('No billing history to show'), findsOneWidget);
  });

  testWidgets('PRO-004/005 storage and sync show real values', (tester) async {
    await _show(tester, const BackupSyncScreen());
    expect(find.text('Not synced yet'), findsOneWidget);
    expect(find.text('0 KB'), findsOneWidget);
  });

  testWidgets('account settings shows no sample account or devices', (tester) async {
    await _show(tester, const AppSettingsScreen());
    for (final sample in ['James Harlow', 'james@example.com', 'iPad Pro', 'iPhone 16 Pro', '2 devices']) {
      expect(find.textContaining(sample), findsNothing, reason: sample);
    }
  });
}
