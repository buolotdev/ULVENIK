import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/app_settings.dart';
import 'package:ulvenik/l10n/app_strings.dart';
import 'package:ulvenik/screens/about_ulvenik_screen.dart';
import 'package:ulvenik/screens/contact_support_screen.dart';
import 'package:ulvenik/screens/help_centre_screen.dart';
import 'package:ulvenik/screens/homepage_screen.dart';
import 'package:ulvenik/screens/language_settings_screen.dart';
import 'package:ulvenik/screens/main_layout.dart';
import 'package:ulvenik/screens/skill_details_screen.dart';
import 'package:ulvenik/screens/skills_list_screen.dart';
import 'package:ulvenik/screens/training_screen.dart';

Widget _wrapWithLocalizedApp(Widget home) {
  return ListenableBuilder(
    listenable: AppSettings.instance,
    builder: (context, _) {
      final s = AppSettings.instance;
      return MaterialApp(
        locale: s.appLocale,
        supportedLocales: const [
          Locale('en', 'GB'),
          Locale('en', 'US'),
          Locale('de'),
          Locale('es'),
          Locale('fr'),
          Locale('sv'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => AppStringsScope(
          langCode: s.resolvedLanguageCode,
          child: child!,
        ),
        home: home,
      );
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.load();
    await AppSettings.instance.setLanguage('English (United Kingdom)');
  });

  test('AppSettings resolves all 6 languages and device fallback locales', () {
    expect(AppSettings.resolveLanguageCode('English (United Kingdom)'), 'en_GB');
    expect(AppSettings.resolveLanguageCode('English (United States)'), 'en_US');
    expect(AppSettings.resolveLanguageCode('Deutsch'), 'de');
    expect(AppSettings.resolveLanguageCode('Español'), 'es');
    expect(AppSettings.resolveLanguageCode('Français'), 'fr');
    expect(AppSettings.resolveLanguageCode('Svenska'), 'sv');

    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('de', 'DE')),
      'de',
    );
    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('es', 'ES')),
      'es',
    );
    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('fr', 'FR')),
      'fr',
    );
    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('sv', 'SE')),
      'sv',
    );
    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('en', 'US')),
      'en_US',
    );
    expect(
      AppSettings.resolveLanguageCode('Use device language', const Locale('ja', 'JP')),
      'en_GB',
    );
  });

  testWidgets('Selecting Deutsch on LanguageSettingsScreen translates UI live', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapWithLocalizedApp(const LanguageSettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Apply Language'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    await tester.ensureVisible(find.text('Deutsch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deutsch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply Language'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(AppSettings.instance.language, 'Deutsch');
    expect(AppSettings.instance.resolvedLanguageCode, 'de');
    expect(find.text('Sprache'), findsOneWidget);
    expect(find.text('Sprache anwenden'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Hunde'), findsOneWidget);
    expect(find.text('Chronik'), findsOneWidget);
    expect(find.text('Mehr'), findsOneWidget);
    expect(find.textContaining('isn\'t translated yet'), findsNothing);

    // Wait out the snackbar auto-dismiss timer so test binding stays clean.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('MainLayout bottom nav and tabs update across all supported languages', (tester) async {
    await tester.pumpWidget(_wrapWithLocalizedApp(const MainLayout()));
    await tester.pump();

    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('DOGS'), findsOneWidget);
    expect(find.text('MORE'), findsOneWidget);

    await AppSettings.instance.setLanguage('Español');
    await tester.pump();
    expect(find.text('INICIO'), findsOneWidget);
    expect(find.text('PERROS'), findsOneWidget);
    expect(find.text('ENTRENAMIENTO'), findsOneWidget);
    expect(find.text('HISTORIAL'), findsOneWidget);
    expect(find.text('MÁS'), findsOneWidget);

    await AppSettings.instance.setLanguage('Français');
    await tester.pump();
    expect(find.text('ACCUEIL'), findsOneWidget);
    expect(find.text('CHIENS'), findsOneWidget);
    expect(find.text('JOURNAL'), findsOneWidget);
    expect(find.text('PLUS'), findsOneWidget);

    await AppSettings.instance.setLanguage('Svenska');
    await tester.pump();
    expect(find.text('HEM'), findsOneWidget);
    expect(find.text('HUNDAR'), findsOneWidget);
    expect(find.text('TRÄNING'), findsOneWidget);
    expect(find.text('TIDSLINJE'), findsOneWidget);
    expect(find.text('MER'), findsOneWidget);

    await AppSettings.instance.setLanguage('English (United States)');
    await tester.pump();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('MORE'), findsOneWidget);
  });

  testWidgets('MainLayout bottom nav fits French and Spanish without overflow on 360px screen', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Français');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.25)),
        child: _wrapWithLocalizedApp(const MainLayout()),
      ),
    );
    await tester.pump();
    expect(find.text('ENTRAÎNEMENT'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await AppSettings.instance.setLanguage('Español');
    await tester.pump();
    expect(find.text('ENTRENAMIENTO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HelpCentreScreen translates internal UI cleanly in Deutsch without clipping overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Deutsch');
    await tester.pumpWidget(_wrapWithLocalizedApp(const HelpCentreScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Hilfecenter'), findsOneWidget);
    expect(find.text('SCHNELLAKTIONEN'), findsOneWidget);
    expect(find.text('Support kontaktieren'), findsOneWidget);
    expect(find.text('Fehler melden'), findsOneWidget);
    expect(find.text('Funktionswünsche'), findsOneWidget);
    expect(find.text('BELIEBT'), findsAtLeastNWidgets(1));
    expect(find.text('Erste Trainingseinheit erfassen'), findsOneWidget);
    expect(find.text('Synchronisierungsprobleme'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ContactSupportScreen Add Attachment bottom sheet does not overflow on compact screen', (tester) async {
    tester.view.physicalSize = const Size(360, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Deutsch');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.2)),
        child: _wrapWithLocalizedApp(const ContactSupportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final attachBtn = find.text('Anhang hinzufügen');
    await tester.scrollUntilVisible(
      attachBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(attachBtn, findsOneWidget);
    await tester.ensureVisible(attachBtn);
    await tester.pumpAndSettle();
    await tester.tap(attachBtn);
    await tester.pumpAndSettle();

    expect(find.text('timeline_diagnostics.json'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomepageScreen Add to Schedule sheet fits cleanly in Spanish on compact screen', (tester) async {
    tester.view.physicalSize = const Size(360, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Español');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.2)),
        child: _wrapWithLocalizedApp(const HomepageScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final addBtn = find.byTooltip('Añadir al calendario');
    expect(addBtn, findsOneWidget);
    await tester.ensureVisible(addBtn);
    await tester.pumpAndSettle();
    await tester.tap(addBtn);
    await tester.pumpAndSettle();

    expect(find.text('Abrir calendario completo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AppStrings dynamic rules and US spelling normalization work cleanly', () async {
    await AppSettings.instance.setLanguage('Español');
    expect(AppStrings.tr('4 Exercises'), '4 Ejercicios');
    expect(AppStrings.tr('1 Exercise'), '1 Ejercicio');
    expect(AppStrings.tr('Last trained yesterday'), 'Último entrenamiento: ayer');
    expect(AppStrings.tr('Last trained 4 weeks ago'), 'Último entreno: hace 4 semanas');
    expect(AppStrings.tr('Target: 95% success'), 'Meta: 95 % de éxito');
    expect(AppStrings.tr('Target: 80% success'), 'Objetivo: 80% de éxito');
    expect(AppStrings.tr('View All Goals ›'), 'Ver todos los objetivos ›');
    expect(AppStrings.tr('PROGRESS'), 'PROGRESO');
    expect(AppStrings.tr('Open Vaccinations'), 'Abrir Vacunas');

    await AppSettings.instance.setLanguage('English (United States)');
    expect(AppStrings.tr('Organised Workspace'), 'Organized Workspace');
    expect(AppStrings.tr('Customise Colours'), 'Customize Colors');
  });

  testWidgets('AboutUlvenikScreen translates prose and roles cleanly in Español and Deutsch', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Español');
    await tester.pumpWidget(_wrapWithLocalizedApp(const AboutUlvenikScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Acerca de Ulvenik'), findsOneWidget);
    expect(
      find.text(
        'Ulvenik es un diario premium de entrenamiento canino diseñado para ayudar a propietarios, adiestradores y guías de perros de trabajo a registrar cada paso del camino de su perro.',
      ),
      findsOneWidget,
    );

    final scroller = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('¿QUÉ ES ULVENIK?'), 250, scrollable: scroller);
    expect(find.text('¿QUÉ ES ULVENIK?'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Propietarios de perros'), 250, scrollable: scroller);
    expect(find.text('Propietarios de perros'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('NUESTRA FILOSOFÍA'), 250, scrollable: scroller);
    expect(find.text('NUESTRA FILOSOFÍA'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('NUESTRA VISIÓN'), 250, scrollable: scroller);
    expect(find.text('NUESTRA VISIÓN'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await AppSettings.instance.setLanguage('Deutsch');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('UNSERE PHILOSOPHIE'), -250, scrollable: scroller);
    expect(find.text('UNSERE PHILOSOPHIE'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Hundebesitzer'), -250, scrollable: scroller);
    expect(find.text('Hundebesitzer'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('WAS IST ULVENIK?'), -250, scrollable: scroller);
    expect(find.text('WAS IST ULVENIK?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SkillsListScreen translates filters, skills, exercise counts and recency in Español', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prevCatalog = TrainingSessionStore.skillCatalogNotifier.value;
    final prevSessions = TrainingSessionStore.sessionsNotifier.value;
    addTearDown(() {
      TrainingSessionStore.skillCatalogNotifier.value = prevCatalog;
      TrainingSessionStore.sessionsNotifier.value = prevSessions;
    });
    final now = DateTime.now();
    TrainingSessionStore.skillCatalogNotifier.value = const [
      SkillCatalogEntry(skillName: 'Recall', exercises: ['1', '2', '3', '4'], isCustom: true),
      SkillCatalogEntry(skillName: 'Heelwork', exercises: ['1', '2', '3'], isCustom: true),
      SkillCatalogEntry(skillName: 'Retrieve', exercises: ['1', '2'], isCustom: true),
    ];
    TrainingSessionStore.sessionsNotifier.value = [
      TrainingSession(
        id: 'test-recall',
        dogName: 'Koda',
        dogInitial: 'K',
        title: 'Recall Practice',
        dateLabel: 'Yesterday',
        date: DateTime(now.year, now.month, now.day - 1),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        status: SessionStatus.completed,
        dogColor: Colors.green,
        recordedSkills: const [RecordedSkillEntry(id: 'r1', skillName: 'Recall')],
      ),
      TrainingSession(
        id: 'test-heelwork',
        dogName: 'Koda',
        dogInitial: 'K',
        title: 'Heelwork Practice',
        dateLabel: '3 days ago',
        date: DateTime(now.year, now.month, now.day - 3),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        status: SessionStatus.completed,
        dogColor: Colors.green,
        recordedSkills: const [RecordedSkillEntry(id: 'r2', skillName: 'Heelwork')],
      ),
      TrainingSession(
        id: 'test-retrieve',
        dogName: 'Koda',
        dogInitial: 'K',
        title: 'Retrieve Practice',
        dateLabel: 'Last week',
        date: DateTime(now.year, now.month, now.day - 8),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        status: SessionStatus.completed,
        dogColor: Colors.green,
        recordedSkills: const [RecordedSkillEntry(id: 'r3', skillName: 'Retrieve')],
      ),
    ];

    await AppSettings.instance.setLanguage('Español');
    await tester.pumpWidget(
      _wrapWithLocalizedApp(
        const SkillsListScreen(dogName: 'Koda', breed: 'Belgian Malinois', hasData: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Añadir habilidad'), findsOneWidget);
    expect(find.text('Recientes'), findsOneWidget);
    expect(find.text('Áreas de enfoque'), findsOneWidget);
    expect(find.text('Llamada'), findsOneWidget);
    expect(find.text('Trabajo al pie'), findsOneWidget);
    expect(find.text('4 Ejercicios'), findsOneWidget);
    expect(find.text('Último entrenamiento: ayer'), findsOneWidget);
    expect(find.text('Último entrenamiento: hace 3 días'), findsOneWidget);
    expect(find.text('Último entrenamiento: la semana pasada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SkillDetailsScreen translates title, empty states and actions in Español', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await AppSettings.instance.setLanguage('Español');
    await tester.pumpWidget(
      _wrapWithLocalizedApp(const SkillDetailsScreen(skillName: 'Heelwork')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trabajo al pie'), findsOneWidget);
    expect(find.text('Añadir una descripción'), findsOneWidget);
    expect(find.text('Añadir ejercicio'), findsOneWidget);
    expect(find.text('Objetivo actual'), findsOneWidget);
    expect(find.text('Sin objetivo'), findsOneWidget);
    expect(find.text('Añadir objetivo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
