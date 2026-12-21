import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/account_data.dart';
import 'data/app_settings.dart';
import 'l10n/app_strings.dart';
import 'data/dogs_store.dart';
import 'data/goals_store.dart';
import 'data/health_store.dart';
import 'data/item_library.dart';
import 'data/media_store.dart';
import 'data/sc_store.dart';
import 'data/sport_store.dart';
import 'data/timeline_store.dart';
import 'screens/app_lock.dart';
import 'screens/home_widgets.dart';
import 'screens/notifications_inbox_screen.dart';
import 'screens/session_templates_new.dart';
import 'screens/training_screen.dart';
import 'screens/media_links.dart';
import 'data/trainer_store.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'services/auth_session_store.dart';
import 'services/sync_engine.dart';
import 'services/sync_helpers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthSessionStore.instance.load();
  await AccountData.prepare(AuthSessionStore.instance.user?['id']?.toString());
  await AppSettings.instance.load();
  await ItemLibraryStore.instance.load();
  await TrainerStore.instance.load();
  await DogsStore.instance.load();
  await GoalsStore.instance.load();
  await TrainingSessionStore.load();
  await HealthStore.instance.load();
  await SCStore.instance.load();
  await SportStore.instance.load();
  await TimelineStore.instance.load();
  await HomeWidgetsStore.instance.load();
  await TemplateStore.instance.load();
  await InboxState.instance.load();
  MediaStore.linkResolver = MediaLinks.fromKey;
  await MediaStore.instance.load();
  SyncEngine.instance.onApplyDeltas = (changes) async {
    for (final change in changes) {
      final type = change['entity_type'] as String?;
      try {
        switch (type) {
          case 'dog':
            DogsStore.instance.applyCloudDelta(change);
            break;
          case 'goal':
            GoalsStore.instance.applyCloudDelta(change);
            break;
          case 'health_record':
            HealthStore.instance.applyHealthRecordDelta(change);
            break;
          case 'health_reminder':
            HealthStore.instance.applyHealthReminderDelta(change);
            break;
          case 'library_item':
            ItemLibraryStore.instance.applyCloudDelta(change);
            break;
          case 'sc_activity':
            SCStore.instance.applyActivityDelta(change);
            break;
          case 'milestone':
            TimelineStore.instance.applyMilestoneDelta(change);
            break;
          case 'smart_collection':
            TimelineStore.instance.applySmartCollectionDelta(change);
            break;
          case 'sport':
            SportStore.instance.applySportDelta(change);
            break;
          case 'skill_exercise':
            {
              // Sport-pack items carry their sport id in `notes`; everything
              // else is a core Training skill / exercise.
              final rawRec = change['record'];
              final notes = rawRec is Map ? rawRec['notes'] as String? : null;
              if (isValidUuid(notes)) {
                SportStore.instance.applySkillExerciseDelta(change);
              } else {
                TrainingSessionStore.applySkillExerciseDelta(change);
              }
            }
            break;
          case 'competition':
            SportStore.instance.applyCompetitionDelta(change);
            break;
          case 'session':
            TrainingSessionStore.applyCloudDelta(change);
            SCStore.instance.applySessionDelta(change);
            SportStore.instance.applySessionDelta(change);
            break;
          case 'trainer_client':
            TrainerStore.instance.applyClientDelta(change);
            break;
          case 'homework':
            TrainerStore.instance.applyHomeworkDelta(change);
            break;
          case 'trainer_note':
            TrainerStore.instance.applyNoteDelta(change);
            break;
          case 'trainer_profile':
            TrainerStore.instance.applyProfileDelta(change);
            break;
        }
      } catch (e) {
        debugPrint('Sync delta skipped for $type: $e');
      }
    }
  };
  SyncEngine.instance.onPostSync = () async {
    await DogsStore.instance.syncCoverPhotosWithBackend();
    await MediaStore.instance.syncAllDogsFromBackend();
  };
  await SyncEngine.instance.load();
  if (AuthSessionStore.instance.isAuthenticated) {
    SyncEngine.instance.syncNow();
  }
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SyncEngine.instance.startAutoSync(interval: const Duration(seconds: 15));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SyncEngine.instance.stopAutoSync();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        AuthSessionStore.instance.isAuthenticated) {
      SyncEngine.instance.syncNow();
    }
  }

  bool? _wasDark;

  // Widgets read AppColors directly, so const ones would keep the old theme's
  // colours: rebuild the whole tree once when light/dark changes.
  void _repaintOnThemeChange(bool dark) {
    if (_wasDark != null && _wasDark != dark) {
      void visit(Element e) {
        e.markNeedsBuild();
        e.visitChildren(visit);
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) (context as Element).visitChildren(visit);
      });
    }
    _wasDark = dark;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final s = AppSettings.instance;
        _repaintOnThemeChange(s.isDark);
        return MaterialApp(
          navigatorObservers: [_DropFocusOnPush()],
          title: 'Ulvenik',
          debugShowCheckedModeBanner: false,
          locale: s.appLocale,
          supportedLocales: const [
            Locale('en', 'GB'),
            Locale('en', 'US'),
            Locale('de'),
            Locale('es'),
            Locale('fr'),
            Locale('sv'),
          ],
          localizationsDelegates: [
            _WeekStartDelegate(s.weekStart),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.themeFor(s.isDark ? Brightness.dark : Brightness.light),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            // Text size multiplies the device's own accessibility scale.
            return MediaQuery(
              data: mq.copyWith(
                // Every time picker follows the app's clock setting.
                alwaysUse24HourFormat: s.clock24,
                textScaler: TextScaler.linear(mq.textScaler.scale(1) * s.textFactor),
                disableAnimations: mq.disableAnimations || s.reduceAnimations,
              ),
              child: AppStringsScope(
                langCode: s.resolvedLanguageCode,
                child: AppLockGate(child: child!),
              ),
            );
          },
          home: const SplashScreen(),
        );
      },
    );
  }
}

/// English calendars in every date picker start the week on the saved day.
class _WeekStartDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  final String weekStart;
  const _WeekStartDelegate(this.weekStart);

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(Locale('en', weekStart == 'Sunday' ? 'US' : 'GB'));

  @override
  bool shouldReload(_WeekStartDelegate old) => old.weekStart != weekStart;
}

/// Drops text focus when another screen, dialog or sheet opens, so the
/// keyboard does not come back by itself on return.
class _DropFocusOnPush extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      FocusManager.instance.primaryFocus?.unfocus();
}
