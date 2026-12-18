import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/app_settings.dart';
import 'package:ulvenik/screens/onboarding_screen.dart';
import 'package:ulvenik/widgets/ulvenik_logo.dart';

void main() {
  testWidgets(
    'Onboarding keeps mountain-only logo centred with consistent size and subtle black gradient across all 3 steps',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark(),
          home: const OnboardingScreen(),
        ),
      );
      await tester.pumpAndSettle();

      Rect expectMountainLogoCenteredAndSameSize() {
        final logoFinder = find.byType(UlvenikLogo);
        expect(logoFinder, findsOneWidget);

        final svgFinder = find.descendant(
          of: logoFinder,
          matching: find.byType(SvgPicture),
        );
        final svg = tester.widget<SvgPicture>(svgFinder);
        expect(svg.bytesLoader, isA<SvgAssetLoader>());
        final assetName = (svg.bytesLoader as SvgAssetLoader).assetName;
        expect(assetName, 'assets/images/logo_mountain_white.svg');

        final rect = tester.getRect(logoFinder);
        expect(rect.center.dx, moreOrLessEquals(180.0, epsilon: 0.5));
        expect(rect.width, moreOrLessEquals(96.0, epsilon: 0.5));
        return rect;
      }

      // Check subtle black gradient overlay exists (clear center footage, dark bottom).
      final gradientBox = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox) return false;
        final dec = w.decoration;
        if (dec is! BoxDecoration || dec.gradient is! LinearGradient) {
          return false;
        }
        final grad = dec.gradient! as LinearGradient;
        return grad.colors.contains(const Color(0x00000000)) &&
            grad.colors.last == const Color(0xEB000000);
      });
      expect(gradientBox, findsOneWidget);

      // Step 1
      expect(find.text('Welcome to Ulvenik'), findsOneWidget);
      final step1Rect = expectMountainLogoCenteredAndSameSize();

      // Step 2
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Train your way'), findsOneWidget);
      final step2Rect = expectMountainLogoCenteredAndSameSize();
      expect(step2Rect, equals(step1Rect));

      // Step 3 (Skip fades out, Get started appears — logo must remain identical)
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Record the work. See the progress.'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      final step3Rect = expectMountainLogoCenteredAndSameSize();
      expect(step3Rect, equals(step1Rect));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UlvenikLogo renders and decodes all 6 SVG variants across dark and light modes',
    (WidgetTester tester) async {
      addTearDown(() async {
        SharedPreferences.setMockInitialValues({'app.themeMode': 'Dark'});
        await AppSettings.instance.load();
      });

      Future<void> verifyVariants({
        required String themeMode,
        required Map<String, String> expectedAssets,
      }) async {
        SharedPreferences.setMockInitialValues({'app.themeMode': themeMode});
        await AppSettings.instance.load();

        final specs = <String, Widget>{
          'full': const UlvenikLogo.full(width: 240),
          'mountain': const UlvenikLogo.mountain(width: 96),
          'wordmark': const UlvenikLogo.wordmark(height: 19),
        };

        for (final entry in specs.entries) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: Center(child: entry.value)),
            ),
          );
          await tester.pump();

          final svgFinder = find.descendant(
            of: find.byType(UlvenikLogo),
            matching: find.byType(SvgPicture),
          );
          expect(svgFinder, findsOneWidget);
          final svg = tester.widget<SvgPicture>(svgFinder);
          expect(svg.bytesLoader, isA<SvgAssetLoader>());
          final loader = svg.bytesLoader as SvgAssetLoader;
          expect(loader.assetName, expectedAssets[entry.key]);

          final rect = tester.getRect(find.byType(UlvenikLogo));
          expect(rect.width, greaterThan(0));
          expect(rect.height, greaterThan(0));

          final bytes = await loader.loadBytes(tester.element(svgFinder));
          expect(bytes.lengthInBytes, greaterThan(0));
          expect(tester.takeException(), isNull);
        }
      }

      await verifyVariants(
        themeMode: 'Dark',
        expectedAssets: const {
          'full': 'assets/images/logo_full.svg',
          'mountain': 'assets/images/logo_mountain_white.svg',
          'wordmark': 'assets/images/logo_wordmark.svg',
        },
      );

      await verifyVariants(
        themeMode: 'Light',
        expectedAssets: const {
          'full': 'assets/images/logo_full_dark.svg',
          'mountain': 'assets/images/logo_mountain_dark.svg',
          'wordmark': 'assets/images/logo_wordmark_dark.svg',
        },
      );
    },
  );
}
