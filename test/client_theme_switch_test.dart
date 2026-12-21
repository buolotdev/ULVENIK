import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/app_settings.dart';
import 'package:ulvenik/main.dart';
import 'package:ulvenik/theme/app_colors.dart';

class _Probe extends StatelessWidget {
  const _Probe();
  @override
  Widget build(BuildContext context) =>
      ColoredBox(key: const Key('probe'), color: AppColors.cardsCarbon);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switching theme repaints const widgets', (tester) async {
    await AppSettings.instance.load();
    await AppSettings.instance.setThemeMode('Dark');
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(builder: (_) => const _Probe()));
    await tester.pumpAndSettle();
    Color colour() =>
        tester.widget<ColoredBox>(find.byKey(const Key('probe'))).color;
    final dark = colour();

    await AppSettings.instance.setThemeMode('Light');
    await tester.pumpAndSettle();
    expect(colour(), isNot(dark));
  });
}
