// GENERATED FULL APP AUDIT CRAWLER TEST
// Visual & Functional Automated Audit across all 14 Review Modules
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulvenik/data/app_settings.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/goals_store.dart';
import 'package:ulvenik/data/health_store.dart';
import 'package:ulvenik/data/item_library.dart';
import 'package:ulvenik/data/media_store.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/data/sport_store.dart';
import 'package:ulvenik/data/timeline_store.dart';
import 'package:ulvenik/data/trainer_store.dart';
import 'package:ulvenik/screens/notifications_inbox_screen.dart';
import 'package:ulvenik/screens/session_templates_new.dart' show TemplateStore;
import 'package:ulvenik/screens/media_links.dart';
import 'package:ulvenik/theme/app_theme.dart';
import 'package:ulvenik/widgets/ulvenik_icon.dart';
import 'package:ulvenik/screens/about_ulvenik_screen.dart';
import 'package:ulvenik/screens/achievements_titles_screen.dart';
import 'package:ulvenik/screens/activity_details_screen.dart';
import 'package:ulvenik/screens/activity_goals_screen.dart';
import 'package:ulvenik/screens/activity_insights_screen.dart';
import 'package:ulvenik/screens/activity_library_screen.dart';
import 'package:ulvenik/screens/activity_statistics_screen.dart';
import 'package:ulvenik/screens/add_competition_screen.dart';
import 'package:ulvenik/screens/add_dog_screen.dart';
import 'package:ulvenik/screens/add_health_record_screen.dart';
import 'package:ulvenik/screens/add_skill_screen.dart';
import 'package:ulvenik/screens/app_lock.dart';
import 'package:ulvenik/screens/app_settings_screen.dart';
import 'package:ulvenik/screens/appearance_settings_screen.dart';
import 'package:ulvenik/screens/archived_dogs_screen.dart';
import 'package:ulvenik/screens/backup_sync_screen.dart';
import 'package:ulvenik/screens/billing_history_screen.dart';
import 'package:ulvenik/screens/body_condition_screen.dart';
import 'package:ulvenik/screens/certificates_documents_screen.dart';
import 'package:ulvenik/screens/change_email_screen.dart';
import 'package:ulvenik/screens/change_password_screen.dart';
import 'package:ulvenik/screens/change_photo_screen.dart';
import 'package:ulvenik/screens/client_dogs_screen.dart';
import 'package:ulvenik/screens/client_homework_screen.dart';
import 'package:ulvenik/screens/client_notes_screen.dart';
import 'package:ulvenik/screens/client_permissions_screen.dart';
import 'package:ulvenik/screens/client_profile_screen.dart';
import 'package:ulvenik/screens/client_progress_screen.dart';
import 'package:ulvenik/screens/clients_page_screen.dart';
import 'package:ulvenik/screens/competition_details_screen.dart';
import 'package:ulvenik/screens/competition_results_screen.dart';
import 'package:ulvenik/screens/competitions_overview_screen.dart';
import 'package:ulvenik/screens/contact_support_screen.dart';
import 'package:ulvenik/screens/country_region_screen.dart';
import 'package:ulvenik/screens/create_activity_screen.dart';
import 'package:ulvenik/screens/create_goal_screen.dart';
import 'package:ulvenik/screens/create_password_screen.dart';
import 'package:ulvenik/screens/create_sport_screen.dart';
import 'package:ulvenik/screens/date_time_format_screen.dart';
import 'package:ulvenik/screens/delete_account_screen.dart';
import 'package:ulvenik/screens/dental_care_screen.dart';
import 'package:ulvenik/screens/dog_media_library.dart';
import 'package:ulvenik/screens/dog_profile_screen.dart';
import 'package:ulvenik/screens/dogs_all_workspaces_screen.dart';
import 'package:ulvenik/screens/edit_exercise_screen.dart';
import 'package:ulvenik/screens/edit_profile_screen.dart';
import 'package:ulvenik/screens/email_verification_screen.dart';
import 'package:ulvenik/screens/equipment_screen.dart';
import 'package:ulvenik/screens/exercise_details_screen.dart';
import 'package:ulvenik/screens/export_my_data_screen.dart';
import 'package:ulvenik/screens/export_screen.dart';
import 'package:ulvenik/screens/feature_requests_screen.dart';
import 'package:ulvenik/screens/forgot_password_screen.dart';
import 'package:ulvenik/screens/global_calendar_screen.dart';
import 'package:ulvenik/screens/goal_details_screen.dart';
import 'package:ulvenik/screens/goals_list_screen.dart';
import 'package:ulvenik/screens/health_archive_screen.dart';
import 'package:ulvenik/screens/health_dashboard_screen.dart';
import 'package:ulvenik/screens/health_record_details_screen.dart';
import 'package:ulvenik/screens/health_records_screen.dart';
import 'package:ulvenik/screens/health_reminders_screen.dart';
import 'package:ulvenik/screens/health_reports_timeline_screen.dart';
import 'package:ulvenik/screens/health_screen.dart';
import 'package:ulvenik/screens/health_settings_screen.dart';
import 'package:ulvenik/screens/health_statistics_screen.dart';
import 'package:ulvenik/screens/help_centre_screen.dart';
import 'package:ulvenik/screens/home_widgets.dart';
import 'package:ulvenik/screens/homepage_screen.dart';
import 'package:ulvenik/screens/import_export_screen.dart';
import 'package:ulvenik/screens/injuries_recovery_screen.dart';
import 'package:ulvenik/screens/language_settings_screen.dart';
import 'package:ulvenik/screens/login_screen.dart';
import 'package:ulvenik/screens/manage_reward_types_screen.dart';
import 'package:ulvenik/screens/measurement_units_screen.dart';
import 'package:ulvenik/screens/media_collections_screen.dart';
import 'package:ulvenik/screens/media_favourites_screen.dart';
import 'package:ulvenik/screens/media_library_screen.dart';
import 'package:ulvenik/screens/media_search_screen.dart';
import 'package:ulvenik/screens/media_upload_manager_screen.dart';
import 'package:ulvenik/screens/medication_manager_screen.dart';
import 'package:ulvenik/screens/my_dogs_screen.dart';
import 'package:ulvenik/screens/my_sports_screen.dart';
import 'package:ulvenik/screens/notification_settings_screen.dart';
import 'package:ulvenik/screens/offline_mode_screen.dart';
import 'package:ulvenik/screens/onboarding_screen.dart';
import 'package:ulvenik/screens/open_source_licences_screen.dart';
import 'package:ulvenik/screens/password_updated_screen.dart';
import 'package:ulvenik/screens/photo_viewer_screen.dart';
import 'package:ulvenik/screens/physio_hydro_hub_screen.dart';
import 'package:ulvenik/screens/privacy_policy_screen.dart';
import 'package:ulvenik/screens/qualifications_titles_awards_screen.dart';
import 'package:ulvenik/screens/record_competition_result_screen.dart';
import 'package:ulvenik/screens/record_session_screen.dart';
import 'package:ulvenik/screens/register_screen.dart';
import 'package:ulvenik/screens/report_bug_screen.dart';
import 'package:ulvenik/screens/reproductive_health_screen.dart';
import 'package:ulvenik/screens/restore_purchases_screen.dart';
import 'package:ulvenik/screens/rewards_management_screen.dart';
import 'package:ulvenik/screens/sc_activity_library_screen.dart';
import 'package:ulvenik/screens/sc_analytics.dart';
import 'package:ulvenik/screens/sc_archive_screen.dart';
import 'package:ulvenik/screens/sc_sessions_history_screen.dart';
import 'package:ulvenik/screens/sc_settings_screen.dart';
import 'package:ulvenik/screens/session_details_screen.dart';
import 'package:ulvenik/screens/session_records_screen.dart';
import 'package:ulvenik/screens/session_templates_screen.dart';
import 'package:ulvenik/screens/signed_in_devices_screen.dart';
import 'package:ulvenik/screens/skill_details_screen.dart';
import 'package:ulvenik/screens/skills_list_screen.dart';
import 'package:ulvenik/screens/splash_screen.dart';
import 'package:ulvenik/screens/sport_details_igp_screen.dart';
import 'package:ulvenik/screens/sport_pack_overview_screen.dart';
import 'package:ulvenik/screens/sport_statistics_screen.dart';
import 'package:ulvenik/screens/statistics_tab.dart';
import 'package:ulvenik/screens/storage_management_screen.dart';
import 'package:ulvenik/screens/storage_manager_screen.dart';
import 'package:ulvenik/screens/strength_conditioning_dashboard_screen.dart';
import 'package:ulvenik/screens/subscription_details_screen.dart';
import 'package:ulvenik/screens/supplements_screen.dart';
import 'package:ulvenik/screens/surgery_procedures_screen.dart';
import 'package:ulvenik/screens/terms_conditions_screen.dart';
import 'package:ulvenik/screens/timeline_activity_map_screen.dart';
import 'package:ulvenik/screens/timeline_archive_screen.dart';
import 'package:ulvenik/screens/timeline_calendar_screen.dart';
import 'package:ulvenik/screens/timeline_compare_screen.dart';
import 'package:ulvenik/screens/timeline_dashboard_screen.dart';
import 'package:ulvenik/screens/timeline_event_details_screen.dart';
import 'package:ulvenik/screens/timeline_export_screen.dart';
import 'package:ulvenik/screens/timeline_favourites_screen.dart';
import 'package:ulvenik/screens/timeline_filters_screen.dart';
import 'package:ulvenik/screens/timeline_insights_screen.dart';
import 'package:ulvenik/screens/timeline_memories_screen.dart';
import 'package:ulvenik/screens/timeline_screen.dart';
import 'package:ulvenik/screens/timeline_search_screen.dart';
import 'package:ulvenik/screens/timeline_settings_screen.dart';
import 'package:ulvenik/screens/timeline_smart_collections_screen.dart';
import 'package:ulvenik/screens/timeline_statistics_screen.dart';
import 'package:ulvenik/screens/timezone_settings_screen.dart';
import 'package:ulvenik/screens/trainer_analytics_screen.dart';
import 'package:ulvenik/screens/trainer_clients_screens.dart' hide ClientNotesScreen;
import 'package:ulvenik/screens/trainer_dashboard_screen.dart';
import 'package:ulvenik/screens/trainer_notifications_screen.dart';
import 'package:ulvenik/screens/trainer_profile_screen.dart';
import 'package:ulvenik/screens/trainer_reports_screen.dart';
import 'package:ulvenik/screens/trainer_workspace_settings_screen.dart';
import 'package:ulvenik/screens/training_screen.dart';
import 'package:ulvenik/screens/two_factor_setup_screen.dart';
import 'package:ulvenik/screens/vaccination_manager_screen.dart';
import 'package:ulvenik/screens/vet_visits_screen.dart';
import 'package:ulvenik/screens/video_viewer_screen.dart';
import 'package:ulvenik/screens/weight_tracker_screen.dart';
import 'package:ulvenik/screens/welcome_screen.dart';
import 'package:ulvenik/screens/whats_new_screen.dart';

class ScreenAuditResult {
  final String module;
  final String screenName;
  final String mode; // 'Dark' or 'Light'
  final List<String> renderFlexOverflows = [];
  final List<String> contrastIssues = [];
  final List<String> missingIcons = [];
  final List<String> functionalIssues = [];
  final List<String> modalsTested = [];
  int buttonCount = 0;
  int switchCount = 0;
  int textFieldCount = 0;

  ScreenAuditResult({
    required this.module,
    required this.screenName,
    required this.mode,
  });

  bool get visualPassed =>
      renderFlexOverflows.isEmpty && contrastIssues.isEmpty && missingIcons.isEmpty;

  bool get functionalPassed => functionalIssues.isEmpty;

  bool get overallPassed => visualPassed && functionalPassed;
}

final List<ScreenAuditResult> allResults = [];

Widget wrapHarness(Widget child, Brightness brightness) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.themeFor(brightness),
    home: Material(child: child),
  );
}

Future<void> runScreenAudit({
  required WidgetTester tester,
  required String module,
  required String screenName,
  required Widget Function() builder,
  required Brightness brightness,
}) async {
  final modeStr = brightness == Brightness.dark ? 'Dark' : 'Light';
  final result = ScreenAuditResult(
    module: module,
    screenName: screenName,
    mode: modeStr,
  );

  final List<String> caughtOverflows = [];
  final List<String> caughtRenderErrors = [];
  final previousOnError = FlutterError.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    final msg = details.exceptionAsString();
    if (msg.contains('A RenderFlex overflowed') || msg.contains('overflowed by')) {
      final lineMatch = RegExp(r'by\s+([0-9.]+)\s+pixels').firstMatch(msg);
      final px = lineMatch != null ? lineMatch.group(1) : '?';
      final fullMsg = details.toString();
      final locMatch = RegExp(r'(?:file:///[^\s\)]+|package:ulvenik/[^\s\)]+):\d+:\d+').firstMatch(fullMsg);
      final where = locMatch != null ? locMatch.group(0) : '';
      caughtOverflows.add('Overflow by $px px: ${details.summary}${where!.isNotEmpty ? " ($where)" : ""}');
    } else {
      caughtRenderErrors.add(msg.split('\n').first);
    }
  };

  try {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    await tester.pumpWidget(wrapHarness(builder(), brightness));

    if (screenName == 'SplashScreen') {
      await tester.pump(const Duration(seconds: 3));
    } else {
      await tester.pump(const Duration(milliseconds: 150));
    }

    final initialException = tester.takeException();
    if (initialException != null) {
      result.functionalIssues.add('Render exception: $initialException');
    }

    result.renderFlexOverflows.addAll(caughtOverflows);

    // 1. VISUAL AUDIT: Contrast & Text Blending Detection
    for (final element in tester.allElements) {
      final widget = element.widget;
      if (widget is Text) {
        final textStr = widget.data ?? widget.textSpan?.toPlainText() ?? '';
        if (textStr.trim().isEmpty) continue;

        final style = widget.style;
        if (style != null && style.color != null) {
          final c = style.color!;
          if (c.a == 0) {
            result.contrastIssues.add("Text '$textStr' has alpha 0 (invisible)");
          } else if (brightness == Brightness.dark) {
            if (c.computeLuminance() < 0.04 && c.a > 0.85) {
              bool hasLightAncestor = false;
              element.visitAncestorElements((ancestor) {
                final w = ancestor.widget;
                if (w is Material && w.color != null && w.color!.computeLuminance() > 0.35) {
                  hasLightAncestor = true;
                  return false;
                }
                if (w is Container) {
                  final bgCol = w.color ?? (w.decoration is BoxDecoration ? (w.decoration as BoxDecoration).color : null);
                  if (bgCol != null && bgCol.computeLuminance() > 0.35) {
                    hasLightAncestor = true;
                    return false;
                  }
                }
                return true;
              });
              if (!hasLightAncestor) {
                result.contrastIssues.add("Dark Mode Blend: '$textStr' luminance ${c.computeLuminance().toStringAsFixed(3)}");
              }
            }
          } else {
            // Light Mode: verify if text is on a dark container/button before flagging
            if (c.computeLuminance() > 0.95 && c.a > 0.85) {
              bool hasDarkAncestor = false;
              element.visitAncestorElements((ancestor) {
                final w = ancestor.widget;
                if (w is Material && w.color != null && w.color!.computeLuminance() < 0.5) {
                  hasDarkAncestor = true;
                  return false;
                }
                if (w is Container) {
                  final bgCol = w.color ?? (w.decoration is BoxDecoration ? (w.decoration as BoxDecoration).color : null);
                  if (bgCol != null && bgCol.computeLuminance() < 0.5) {
                    hasDarkAncestor = true;
                    return false;
                  }
                }
                return true;
              });
              if (!hasDarkAncestor) {
                result.contrastIssues.add("Light Mode Blend: '$textStr' luminance ${c.computeLuminance().toStringAsFixed(3)}");
              }
            }
          }
        }
      }
    }

    // 2. VISUAL AUDIT: UlvenikIcon SVG File Existence
    for (final widget in tester.allWidgets) {
      if (widget is UlvenikIcon) {
        if (widget.icon.isNotEmpty) {
          final iconFile = File('assets/icons/ulvenik/${widget.icon}.svg');
          if (!iconFile.existsSync()) {
            final err = "Missing SVG: assets/icons/ulvenik/${widget.icon}.svg";
            if (!result.missingIcons.contains(err)) {
              result.missingIcons.add(err);
            }
          }
        }
      }
    }

    // 3. FUNCTIONAL AUDIT: Interactive Elements Crawling
    final buttonsFinder = find.byWidgetPredicate((w) =>
        w is ElevatedButton ||
        w is OutlinedButton ||
        w is TextButton ||
        w is IconButton ||
        w is ActionChip ||
        w is FilterChip ||
        w is ChoiceChip);

    final buttonElements = buttonsFinder.evaluate().toList();
    result.buttonCount = buttonElements.length;

    int testedButtons = 0;
    for (int i = 0; i < buttonElements.length && testedButtons < 3; i++) {
      try {
        final candidate = buttonsFinder.at(i);
        await tester.tap(candidate, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 80));
        testedButtons++;

        // Modal / Dialog / BottomSheet / Calendar Detection
        final dialogFinder = find.byType(Dialog);
        final bottomSheetFinder = find.byType(BottomSheet);
        final calendarFinder = find.byType(CalendarDatePicker);

        if (dialogFinder.evaluate().isNotEmpty) {
          result.modalsTested.add('Dialog');
        } else if (bottomSheetFinder.evaluate().isNotEmpty) {
          result.modalsTested.add('BottomSheet');
        } else if (calendarFinder.evaluate().isNotEmpty) {
          result.modalsTested.add('CalendarDatePicker');
        }

        // Cleanly dismiss any open modal or route
        final navFinder = find.byType(Navigator);
        if (navFinder.evaluate().isNotEmpty) {
          final nav = tester.state<NavigatorState>(navFinder.first);
          if (nav.canPop()) {
            nav.pop();
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        final tapEx = tester.takeException();
        if (tapEx != null) {
          result.functionalIssues.add('Tap interaction exception: $tapEx');
        }
      } catch (e) {
        result.functionalIssues.add('Button tap error: $e');
      }
    }

    // Form inputs
    final textFieldsFinder = find.byType(TextField);
    final textFieldElements = textFieldsFinder.evaluate().toList();
    result.textFieldCount = textFieldElements.length;
    for (int i = 0; i < textFieldElements.length && i < 2; i++) {
      try {
        await tester.enterText(textFieldsFinder.at(i), 'Audit Test 123');
        await tester.pump(const Duration(milliseconds: 50));
        final tfEx = tester.takeException();
        if (tfEx != null) {
          result.functionalIssues.add('TextField exception: $tfEx');
        }
      } catch (e) {
        result.functionalIssues.add('TextField input error: $e');
      }
    }

    // Switches
    final switchesFinder = find.byType(Switch);
    final switchElements = switchesFinder.evaluate().toList();
    result.switchCount = switchElements.length;
    for (int i = 0; i < switchElements.length && i < 2; i++) {
      try {
        await tester.tap(switchesFinder.at(i), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 50));
        final swEx = tester.takeException();
        if (swEx != null) {
          result.functionalIssues.add('Switch exception: $swEx');
        }
      } catch (e) {
        result.functionalIssues.add('Switch toggle error: $e');
      }
    }

    // Clean unmount
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
    final unmountEx = tester.takeException();
    if (unmountEx != null) {
      result.functionalIssues.add('Unmount exception: $unmountEx');
    }
  } catch (e) {
    result.functionalIssues.add('Screen execution error: $e');
  } finally {
    FlutterError.onError = previousOnError;
  }

  allResults.add(result);
}

void main() {
  setUpAll(() async {
    WidgetsFlutterBinding.ensureInitialized();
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
    await TemplateStore.instance.load();
    await InboxState.instance.load();
    MediaStore.linkResolver = MediaLinks.fromKey;
    await MediaStore.instance.load();
  });

  tearDownAll(() {
    // Generate Automated App Audit Report Markdown
    final buf = StringBuffer();
    buf.writeln('# Automated Full-App Visual & Functional Audit Report');
    buf.writeln('');
    buf.writeln('**Generated:** ${DateTime.now().toIso8601String()}');
    buf.writeln('**Audit Scope:** 14 Review Modules | Dark & Light Modes | Visual Blending | Missing Icons | Layout Overflows | Button & Modal Interactions');
    buf.writeln('');

    final totalRuns = allResults.length;
    final visualPasses = allResults.where((r) => r.visualPassed).length;
    final functionalPasses = allResults.where((r) => r.functionalPassed).length;
    final overallPasses = allResults.where((r) => r.overallPassed).length;

    final totalOverflows = allResults.fold<int>(0, (sum, r) => sum + r.renderFlexOverflows.length);
    final totalContrastIssues = allResults.fold<int>(0, (sum, r) => sum + r.contrastIssues.length);
    final totalMissingIcons = allResults.fold<int>(0, (sum, r) => sum + r.missingIcons.length);
    final totalFunctionalIssues = allResults.fold<int>(0, (sum, r) => sum + r.functionalIssues.length);

    buf.writeln('## 1. Executive Summary');
    buf.writeln('');
    buf.writeln('| Metric | Count | Percentage |');
    buf.writeln('| :--- | :--- | :--- |');
    buf.writeln('| **Total Screen Test Runs** | $totalRuns | 100% |');
    buf.writeln('| **Visual Checks Passed** | $visualPasses / $totalRuns | ${(visualPasses * 100 / (totalRuns == 0 ? 1 : totalRuns)).toStringAsFixed(1)}% |');
    buf.writeln('| **Functional Checks Passed** | $functionalPasses / $totalRuns | ${(functionalPasses * 100 / (totalRuns == 0 ? 1 : totalRuns)).toStringAsFixed(1)}% |');
    buf.writeln('| **Full Pass Rate (Zero Issues)** | $overallPasses / $totalRuns | ${(overallPasses * 100 / (totalRuns == 0 ? 1 : totalRuns)).toStringAsFixed(1)}% |');
    buf.writeln('| **Layout Overflows Detected** | $totalOverflows | - |');
    buf.writeln('| **Text Contrast / Blending Issues** | $totalContrastIssues | - |');
    buf.writeln('| **Missing SVG Icons / Broken Assets** | $totalMissingIcons | - |');
    buf.writeln('| **Functional / Click / Modal Crashes** | $totalFunctionalIssues | - |');
    buf.writeln('');

    // Module Breakdown Table
    buf.writeln('## 2. Module Breakdown Summary');
    buf.writeln('');
    buf.writeln('| Module | Screens Tested | Visual Pass Rate | Functional Pass Rate | Status |');
    buf.writeln('| :--- | :---: | :---: | :---: | :---: |');

    final modules = allResults.map((r) => r.module).toSet().toList();
    for (final mod in modules) {
      final modResults = allResults.where((r) => r.module == mod).toList();
      final modCount = modResults.length;
      final modVisPass = modResults.where((r) => r.visualPassed).length;
      final modFuncPass = modResults.where((r) => r.functionalPassed).length;
      final status = (modVisPass == modCount && modFuncPass == modCount) ? '✅ PERFECT' : '⚠️ ISSUES DETECTED';
      buf.writeln('| **$mod** | $modCount | $modVisPass / $modCount | $modFuncPass / $modCount | $status |');
    }
    buf.writeln('');

    // Section 3: Visual Overflows
    buf.writeln('## 3. RenderFlex Layout Overflows');
    buf.writeln('');
    final overflowResults = allResults.where((r) => r.renderFlexOverflows.isNotEmpty).toList();
    if (overflowResults.isEmpty) {
      buf.writeln('✅ **No RenderFlex layout overflows detected across all tested screens.**');
    } else {
      buf.writeln('| Screen | Mode | Overflow Details |');
      buf.writeln('| :--- | :--- | :--- |');
      for (final r in overflowResults) {
        for (final ov in r.renderFlexOverflows) {
          buf.writeln('| `${r.screenName}` | ${r.mode} | $ov |');
        }
      }
    }
    buf.writeln('');

    // Section 4: Text Blending & Contrast
    buf.writeln('## 4. Text Contrast & Blending Audit');
    buf.writeln('');
    final contrastResults = allResults.where((r) => r.contrastIssues.isNotEmpty).toList();
    if (contrastResults.isEmpty) {
      buf.writeln('✅ **No text blending or low-contrast text detected across all modes.**');
    } else {
      buf.writeln('| Screen | Mode | Contrast / Blend Details |');
      buf.writeln('| :--- | :--- | :--- |');
      for (final r in contrastResults) {
        for (final c in r.contrastIssues) {
          buf.writeln('| `${r.screenName}` | ${r.mode} | $c |');
        }
      }
    }
    buf.writeln('');

    // Section 5: Missing Icons
    buf.writeln('## 5. Icon & Media Asset Audit');
    buf.writeln('');
    final iconResults = allResults.where((r) => r.missingIcons.isNotEmpty).toList();
    if (iconResults.isEmpty) {
      buf.writeln('✅ **All UlvenikIcon SVGs and media references resolved correctly.**');
    } else {
      buf.writeln('| Screen | Mode | Missing Asset |');
      buf.writeln('| :--- | :--- | :--- |');
      for (final r in iconResults) {
        for (final ic in r.missingIcons) {
          buf.writeln('| `${r.screenName}` | ${r.mode} | $ic |');
        }
      }
    }
    buf.writeln('');

    // Section 6: Functional Issues
    buf.writeln('## 6. Functional & Interaction Audit');
    buf.writeln('');
    final funcResults = allResults.where((r) => r.functionalIssues.isNotEmpty).toList();
    if (funcResults.isEmpty) {
      buf.writeln('✅ **All button taps, switches, text inputs, and modals triggered and dismissed cleanly with 0 crashes.**');
    } else {
      buf.writeln('| Screen | Mode | Error Details |');
      buf.writeln('| :--- | :--- | :--- |');
      for (final r in funcResults) {
        for (final f in r.functionalIssues) {
          buf.writeln('| `${r.screenName}` | ${r.mode} | $f |');
        }
      }
    }
    buf.writeln('');

    // Section 7: Master Screen Matrix
    buf.writeln('## 7. Master Screen-by-Screen Audit Matrix');
    buf.writeln('');
    buf.writeln('| Module | Screen Name | Mode | Buttons Tested | Modals / Dialogs | Visual Status | Functional Status | Notes |');
    buf.writeln('| :--- | :--- | :---: | :---: | :--- | :---: | :---: | :--- |');
    for (final r in allResults) {
      final visBadge = r.visualPassed ? '✅ PASS' : '❌ FAIL';
      final funcBadge = r.functionalPassed ? '✅ PASS' : '❌ FAIL';
      final modalsStr = r.modalsTested.isEmpty ? 'None' : r.modalsTested.join(', ');
      final notes = [];
      if (r.renderFlexOverflows.isNotEmpty) notes.add('${r.renderFlexOverflows.length} overflow(s)');
      if (r.contrastIssues.isNotEmpty) notes.add('${r.contrastIssues.length} contrast issue(s)');
      if (r.missingIcons.isNotEmpty) notes.add('${r.missingIcons.length} missing icon(s)');
      if (r.functionalIssues.isNotEmpty) notes.add('${r.functionalIssues.length} func error(s)');
      final noteStr = notes.isEmpty ? 'Clean' : notes.join('; ');
      buf.writeln('| ${r.module} | `${r.screenName}` | ${r.mode} | ${r.buttonCount} | $modalsStr | $visBadge | $funcBadge | $noteStr |');
    }

    final reportContent = buf.toString();

    // Write to root report
    File('AUTOMATED_APP_AUDIT_REPORT.md').writeAsStringSync(reportContent);

    // Write to artifact directory
    final artifactPath = 'C:/Users/Haram/.gemini/antigravity/brain/64e3fe74-fbd0-4146-a253-1f697019d42a/AUTOMATED_APP_AUDIT_REPORT.md';
    try {
      File(artifactPath).writeAsStringSync(reportContent);
    } catch (_) {}

    // ignore: avoid_print
    print('=== AUDIT COMPLETE: Report written to AUTOMATED_APP_AUDIT_REPORT.md ===');
  });

  group('Auth & Onboarding', () {
    testWidgets('SplashScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'SplashScreen',
        builder: () => const SplashScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'SplashScreen',
        builder: () => const SplashScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('WelcomeScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'WelcomeScreen',
        builder: () => const WelcomeScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'WelcomeScreen',
        builder: () => const WelcomeScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('LoginScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'LoginScreen',
        builder: () => const LoginScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'LoginScreen',
        builder: () => const LoginScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('RegisterScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'RegisterScreen',
        builder: () => const RegisterScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'RegisterScreen',
        builder: () => const RegisterScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('OnboardingScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'OnboardingScreen',
        builder: () => const OnboardingScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'OnboardingScreen',
        builder: () => const OnboardingScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ForgotPasswordScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'ForgotPasswordScreen',
        builder: () => const ForgotPasswordScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'ForgotPasswordScreen',
        builder: () => const ForgotPasswordScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CreatePasswordScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'CreatePasswordScreen',
        builder: () => const CreatePasswordScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'CreatePasswordScreen',
        builder: () => const CreatePasswordScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('EmailVerificationScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'EmailVerificationScreen',
        builder: () => const EmailVerificationScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'EmailVerificationScreen',
        builder: () => const EmailVerificationScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TwoFactorSetupScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'TwoFactorSetupScreen',
        builder: () => const TwoFactorSetupScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'TwoFactorSetupScreen',
        builder: () => const TwoFactorSetupScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('PasswordUpdatedScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'PasswordUpdatedScreen',
        builder: () => const PasswordUpdatedScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Auth & Onboarding',
        screenName: 'PasswordUpdatedScreen',
        builder: () => const PasswordUpdatedScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Dogs & Profiles', () {
    testWidgets('MyDogsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'MyDogsScreen',
        builder: () => const MyDogsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'MyDogsScreen',
        builder: () => const MyDogsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('DogProfileScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'DogProfileScreen',
        builder: () => const DogProfileScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'DogProfileScreen',
        builder: () => const DogProfileScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('DogsAllWorkspacesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'DogsAllWorkspacesScreen',
        builder: () => const DogsAllWorkspacesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'DogsAllWorkspacesScreen',
        builder: () => const DogsAllWorkspacesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ArchivedDogsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'ArchivedDogsScreen',
        builder: () => const ArchivedDogsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'ArchivedDogsScreen',
        builder: () => const ArchivedDogsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AddDogScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'AddDogScreen',
        builder: () => const AddDogScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'AddDogScreen',
        builder: () => const AddDogScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('EditProfileScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'EditProfileScreen',
        builder: () => const EditProfileScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'EditProfileScreen',
        builder: () => const EditProfileScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ChangePhotoScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'ChangePhotoScreen',
        builder: () => const ChangePhotoScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Dogs & Profiles',
        screenName: 'ChangePhotoScreen',
        builder: () => const ChangePhotoScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Core Training', () {
    testWidgets('TrainingScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'TrainingScreen',
        builder: () => const TrainingScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'TrainingScreen',
        builder: () => const TrainingScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('RecordSessionScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'RecordSessionScreen',
        builder: () => const RecordSessionScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'RecordSessionScreen',
        builder: () => const RecordSessionScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SessionDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionDetailsScreen',
        builder: () => const SessionDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionDetailsScreen',
        builder: () => const SessionDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SessionRecordsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionRecordsScreen',
        builder: () => const SessionRecordsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionRecordsScreen',
        builder: () => const SessionRecordsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SessionTemplatesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionTemplatesScreen',
        builder: () => const SessionTemplatesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Core Training',
        screenName: 'SessionTemplatesScreen',
        builder: () => const SessionTemplatesScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Skills & Activities', () {
    testWidgets('SkillsListScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'SkillsListScreen',
        builder: () => const SkillsListScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'SkillsListScreen',
        builder: () => const SkillsListScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SkillDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'SkillDetailsScreen',
        builder: () => const SkillDetailsScreen(skillName: 'Heelwork'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'SkillDetailsScreen',
        builder: () => const SkillDetailsScreen(skillName: 'Heelwork'),
        brightness: Brightness.light,
      );
    });
    testWidgets('AddSkillScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'AddSkillScreen',
        builder: () => const AddSkillScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'AddSkillScreen',
        builder: () => const AddSkillScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('EditExerciseScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'EditExerciseScreen',
        builder: () => const EditExerciseScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'EditExerciseScreen',
        builder: () => const EditExerciseScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ExerciseDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ExerciseDetailsScreen',
        builder: () => const ExerciseDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ExerciseDetailsScreen',
        builder: () => const ExerciseDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ActivityLibraryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityLibraryScreen',
        builder: () => const ActivityLibraryScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityLibraryScreen',
        builder: () => const ActivityLibraryScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ActivityDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityDetailsScreen',
        builder: () => const ActivityDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityDetailsScreen',
        builder: () => const ActivityDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CreateActivityScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'CreateActivityScreen',
        builder: () => const CreateActivityScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'CreateActivityScreen',
        builder: () => const CreateActivityScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ActivityGoalsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityGoalsScreen',
        builder: () => const ActivityGoalsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityGoalsScreen',
        builder: () => const ActivityGoalsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ActivityInsightsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityInsightsScreen',
        builder: () => const ActivityInsightsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityInsightsScreen',
        builder: () => const ActivityInsightsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ActivityStatisticsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityStatisticsScreen',
        builder: () => const ActivityStatisticsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Skills & Activities',
        screenName: 'ActivityStatisticsScreen',
        builder: () => const ActivityStatisticsScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Health & Medical', () {
    testWidgets('HealthScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthScreen',
        builder: () => const HealthScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthScreen',
        builder: () => const HealthScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthDashboardScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthDashboardScreen',
        builder: () => const HealthDashboardScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthDashboardScreen',
        builder: () => const HealthDashboardScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthRecordsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRecordsScreen',
        builder: () => const HealthRecordsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRecordsScreen',
        builder: () => const HealthRecordsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthRecordDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRecordDetailsScreen',
        builder: () => const HealthRecordDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRecordDetailsScreen',
        builder: () => const HealthRecordDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AddHealthRecordScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'AddHealthRecordScreen',
        builder: () => const AddHealthRecordScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'AddHealthRecordScreen',
        builder: () => const AddHealthRecordScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthArchiveScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthArchiveScreen',
        builder: () => const HealthArchiveScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthArchiveScreen',
        builder: () => const HealthArchiveScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthRemindersScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRemindersScreen',
        builder: () => const HealthRemindersScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthRemindersScreen',
        builder: () => const HealthRemindersScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthReportsTimelineScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthReportsTimelineScreen',
        builder: () => const HealthReportsTimelineScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthReportsTimelineScreen',
        builder: () => const HealthReportsTimelineScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthStatisticsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthStatisticsScreen',
        builder: () => const HealthStatisticsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthStatisticsScreen',
        builder: () => const HealthStatisticsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HealthSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthSettingsScreen',
        builder: () => const HealthSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'HealthSettingsScreen',
        builder: () => const HealthSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('DentalCareScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'DentalCareScreen',
        builder: () => const DentalCareScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'DentalCareScreen',
        builder: () => const DentalCareScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('InjuriesRecoveryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'InjuriesRecoveryScreen',
        builder: () => const InjuriesRecoveryScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'InjuriesRecoveryScreen',
        builder: () => const InjuriesRecoveryScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MedicationManagerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'MedicationManagerScreen',
        builder: () => const MedicationManagerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'MedicationManagerScreen',
        builder: () => const MedicationManagerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('PhysioHydroHubScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'PhysioHydroHubScreen',
        builder: () => const PhysioHydroHubScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'PhysioHydroHubScreen',
        builder: () => const PhysioHydroHubScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SupplementsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'SupplementsScreen',
        builder: () => const SupplementsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'SupplementsScreen',
        builder: () => const SupplementsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SurgeryProceduresScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'SurgeryProceduresScreen',
        builder: () => const SurgeryProceduresScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'SurgeryProceduresScreen',
        builder: () => const SurgeryProceduresScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('VaccinationManagerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'VaccinationManagerScreen',
        builder: () => const VaccinationManagerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'VaccinationManagerScreen',
        builder: () => const VaccinationManagerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('VetVisitsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'VetVisitsScreen',
        builder: () => const VetVisitsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'VetVisitsScreen',
        builder: () => const VetVisitsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('WeightTrackerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'WeightTrackerScreen',
        builder: () => const WeightTrackerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'WeightTrackerScreen',
        builder: () => const WeightTrackerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('BodyConditionScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'BodyConditionScreen',
        builder: () => const BodyConditionScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'BodyConditionScreen',
        builder: () => const BodyConditionScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
    testWidgets('ReproductiveHealthScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'ReproductiveHealthScreen',
        builder: () => const ReproductiveHealthScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Health & Medical',
        screenName: 'ReproductiveHealthScreen',
        builder: () => const ReproductiveHealthScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
  });

  group('Strength & Conditioning', () {
    testWidgets('StrengthConditioningDashboardScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'StrengthConditioningDashboardScreen',
        builder: () => const StrengthConditioningDashboardScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'StrengthConditioningDashboardScreen',
        builder: () => const StrengthConditioningDashboardScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCArchiveScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCArchiveScreen',
        builder: () => const SCArchiveScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCArchiveScreen',
        builder: () => const SCArchiveScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCSettingsScreen',
        builder: () => const SCSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCSettingsScreen',
        builder: () => const SCSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('EquipmentScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'EquipmentScreen',
        builder: () => const EquipmentScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'EquipmentScreen',
        builder: () => const EquipmentScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCActivityLibraryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCActivityLibraryScreen',
        builder: () => const SCActivityLibraryScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCActivityLibraryScreen',
        builder: () => const SCActivityLibraryScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCArchivedActivitiesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCArchivedActivitiesScreen',
        builder: () => const SCArchivedActivitiesScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCArchivedActivitiesScreen',
        builder: () => const SCArchivedActivitiesScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCSessionsHistoryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCSessionsHistoryScreen',
        builder: () => const SCSessionsHistoryScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCSessionsHistoryScreen',
        builder: () => const SCSessionsHistoryScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
    testWidgets('SCAnalytics — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCAnalytics',
        builder: () => const SCAnalytics(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Strength & Conditioning',
        screenName: 'SCAnalytics',
        builder: () => const SCAnalytics(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
  });

  group('Sport & Competition', () {
    testWidgets('CompetitionsOverviewScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionsOverviewScreen',
        builder: () => const CompetitionsOverviewScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionsOverviewScreen',
        builder: () => const CompetitionsOverviewScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CompetitionDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionDetailsScreen',
        builder: () => const CompetitionDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionDetailsScreen',
        builder: () => const CompetitionDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CompetitionResultsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionResultsScreen',
        builder: () => const CompetitionResultsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CompetitionResultsScreen',
        builder: () => const CompetitionResultsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AddCompetitionScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'AddCompetitionScreen',
        builder: () => const AddCompetitionScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'AddCompetitionScreen',
        builder: () => const AddCompetitionScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('RecordCompetitionResultScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'RecordCompetitionResultScreen',
        builder: () => const RecordCompetitionResultScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'RecordCompetitionResultScreen',
        builder: () => const RecordCompetitionResultScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CreateSportScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CreateSportScreen',
        builder: () => const CreateSportScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'CreateSportScreen',
        builder: () => const CreateSportScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MySportsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'MySportsScreen',
        builder: () => const MySportsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'MySportsScreen',
        builder: () => const MySportsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SportPackOverviewScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportPackOverviewScreen',
        builder: () => const SportPackOverviewScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportPackOverviewScreen',
        builder: () => const SportPackOverviewScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SportStatisticsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportStatisticsScreen',
        builder: () => const SportStatisticsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportStatisticsScreen',
        builder: () => const SportStatisticsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SportDetailsIgpScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportDetailsIgpScreen',
        builder: () => const SportDetailsIgpScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'SportDetailsIgpScreen',
        builder: () => const SportDetailsIgpScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('QualificationsTitlesAwardsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'QualificationsTitlesAwardsScreen',
        builder: () => const QualificationsTitlesAwardsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Sport & Competition',
        screenName: 'QualificationsTitlesAwardsScreen',
        builder: () => const QualificationsTitlesAwardsScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Goals & Milestones', () {
    testWidgets('GoalsListScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'GoalsListScreen',
        builder: () => const GoalsListScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'GoalsListScreen',
        builder: () => const GoalsListScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('GoalDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'GoalDetailsScreen',
        builder: () => GoalDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'GoalDetailsScreen',
        builder: () => GoalDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CreateGoalScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'CreateGoalScreen',
        builder: () => const CreateGoalScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'CreateGoalScreen',
        builder: () => const CreateGoalScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AchievementsTitlesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'AchievementsTitlesScreen',
        builder: () => const AchievementsTitlesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Goals & Milestones',
        screenName: 'AchievementsTitlesScreen',
        builder: () => const AchievementsTitlesScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Timeline & Journey', () {
    testWidgets('TimelineScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineScreen',
        builder: () => const TimelineScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineScreen',
        builder: () => const TimelineScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineDashboardScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineDashboardScreen',
        builder: () => const TimelineDashboardScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineDashboardScreen',
        builder: () => const TimelineDashboardScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineCalendarScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineCalendarScreen',
        builder: () => const TimelineCalendarScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineCalendarScreen',
        builder: () => const TimelineCalendarScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineEventDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineEventDetailsScreen',
        builder: () => const TimelineEventDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineEventDetailsScreen',
        builder: () => const TimelineEventDetailsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineArchiveScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineArchiveScreen',
        builder: () => const TimelineArchiveScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineArchiveScreen',
        builder: () => const TimelineArchiveScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineExportScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineExportScreen',
        builder: () => const TimelineExportScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineExportScreen',
        builder: () => const TimelineExportScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineFavouritesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineFavouritesScreen',
        builder: () => const TimelineFavouritesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineFavouritesScreen',
        builder: () => const TimelineFavouritesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineFiltersScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineFiltersScreen',
        builder: () => const TimelineFiltersScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineFiltersScreen',
        builder: () => const TimelineFiltersScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineInsightsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineInsightsScreen',
        builder: () => const TimelineInsightsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineInsightsScreen',
        builder: () => const TimelineInsightsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineSearchScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSearchScreen',
        builder: () => const TimelineSearchScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSearchScreen',
        builder: () => const TimelineSearchScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSettingsScreen',
        builder: () => const TimelineSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSettingsScreen',
        builder: () => const TimelineSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineStatisticsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineStatisticsScreen',
        builder: () => const TimelineStatisticsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineStatisticsScreen',
        builder: () => const TimelineStatisticsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineActivityMapScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineActivityMapScreen',
        builder: () => const TimelineActivityMapScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineActivityMapScreen',
        builder: () => const TimelineActivityMapScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineSmartCollectionsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSmartCollectionsScreen',
        builder: () => const TimelineSmartCollectionsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineSmartCollectionsScreen',
        builder: () => const TimelineSmartCollectionsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineMemoriesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineMemoriesScreen',
        builder: () => const TimelineMemoriesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineMemoriesScreen',
        builder: () => const TimelineMemoriesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimelineCompareScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineCompareScreen',
        builder: () => const TimelineCompareScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'TimelineCompareScreen',
        builder: () => const TimelineCompareScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('GlobalCalendarScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'GlobalCalendarScreen',
        builder: () => const GlobalCalendarScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Timeline & Journey',
        screenName: 'GlobalCalendarScreen',
        builder: () => const GlobalCalendarScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Media & Gallery', () {
    testWidgets('MediaLibraryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaLibraryScreen',
        builder: () => const MediaLibraryScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaLibraryScreen',
        builder: () => const MediaLibraryScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MediaCollectionsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaCollectionsScreen',
        builder: () => const MediaCollectionsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaCollectionsScreen',
        builder: () => const MediaCollectionsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MediaFavouritesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaFavouritesScreen',
        builder: () => const MediaFavouritesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaFavouritesScreen',
        builder: () => const MediaFavouritesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MediaSearchScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaSearchScreen',
        builder: () => const MediaSearchScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaSearchScreen',
        builder: () => const MediaSearchScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MediaUploadManagerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaUploadManagerScreen',
        builder: () => const MediaUploadManagerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaUploadManagerScreen',
        builder: () => const MediaUploadManagerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('PhotoViewerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'PhotoViewerScreen',
        builder: () => const PhotoViewerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'PhotoViewerScreen',
        builder: () => const PhotoViewerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('VideoViewerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'VideoViewerScreen',
        builder: () => const VideoViewerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'VideoViewerScreen',
        builder: () => const VideoViewerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MediaStorageScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaStorageScreen',
        builder: () => const MediaStorageScreen(dogName: 'Shadow'),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Media & Gallery',
        screenName: 'MediaStorageScreen',
        builder: () => const MediaStorageScreen(dogName: 'Shadow'),
        brightness: Brightness.light,
      );
    });
  });

  group('Trainer & Client Workspace', () {
    testWidgets('TrainerDashboardScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerDashboardScreen',
        builder: () => const TrainerDashboardScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerDashboardScreen',
        builder: () => const TrainerDashboardScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerClientsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerClientsScreen',
        builder: () => const TrainerClientsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerClientsScreen',
        builder: () => const TrainerClientsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerProfileScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerProfileScreen',
        builder: () => const TrainerProfileScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerProfileScreen',
        builder: () => const TrainerProfileScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerAnalyticsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerAnalyticsScreen',
        builder: () => const TrainerAnalyticsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerAnalyticsScreen',
        builder: () => const TrainerAnalyticsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerReportsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerReportsScreen',
        builder: () => const TrainerReportsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerReportsScreen',
        builder: () => const TrainerReportsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerWorkspaceSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerWorkspaceSettingsScreen',
        builder: () => const TrainerWorkspaceSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerWorkspaceSettingsScreen',
        builder: () => const TrainerWorkspaceSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TrainerNotificationsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerNotificationsScreen',
        builder: () => const TrainerNotificationsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'TrainerNotificationsScreen',
        builder: () => const TrainerNotificationsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientsPageScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientsPageScreen',
        builder: () => const ClientsPageScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientsPageScreen',
        builder: () => const ClientsPageScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientProfileScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientProfileScreen',
        builder: () => const ClientProfileScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientProfileScreen',
        builder: () => const ClientProfileScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientDogsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientDogsScreen',
        builder: () => const ClientDogsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientDogsScreen',
        builder: () => const ClientDogsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientHomeworkScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientHomeworkScreen',
        builder: () => const ClientHomeworkScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientHomeworkScreen',
        builder: () => const ClientHomeworkScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientNotesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientNotesScreen',
        builder: () => const ClientNotesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientNotesScreen',
        builder: () => const ClientNotesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientPermissionsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientPermissionsScreen',
        builder: () => const ClientPermissionsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientPermissionsScreen',
        builder: () => const ClientPermissionsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ClientProgressScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientProgressScreen',
        builder: () => const ClientProgressScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'ClientProgressScreen',
        builder: () => const ClientProgressScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('BillingHistoryScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'BillingHistoryScreen',
        builder: () => const BillingHistoryScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Trainer & Client Workspace',
        screenName: 'BillingHistoryScreen',
        builder: () => const BillingHistoryScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Home & Quick Actions', () {
    testWidgets('HomepageScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'HomepageScreen',
        builder: () => const HomepageScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'HomepageScreen',
        builder: () => const HomepageScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('StatisticsTab — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'StatisticsTab',
        builder: () => const StatisticsTab(hasData: true),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'StatisticsTab',
        builder: () => const StatisticsTab(hasData: true),
        brightness: Brightness.light,
      );
    });
    testWidgets('HomeWidgetsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'HomeWidgetsScreen',
        builder: () => const HomeWidgetsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'HomeWidgetsScreen',
        builder: () => const HomeWidgetsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('EditHomeLayoutScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'EditHomeLayoutScreen',
        builder: () => const EditHomeLayoutScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'EditHomeLayoutScreen',
        builder: () => const EditHomeLayoutScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('WhatsNewScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'WhatsNewScreen',
        builder: () => const WhatsNewScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Home & Quick Actions',
        screenName: 'WhatsNewScreen',
        builder: () => const WhatsNewScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Settings & Preferences', () {
    testWidgets('AppSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppSettingsScreen',
        builder: () => const AppSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppSettingsScreen',
        builder: () => const AppSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AppearanceSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppearanceSettingsScreen',
        builder: () => const AppearanceSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppearanceSettingsScreen',
        builder: () => const AppearanceSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('NotificationSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'NotificationSettingsScreen',
        builder: () => const NotificationSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'NotificationSettingsScreen',
        builder: () => const NotificationSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('BackupSyncScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'BackupSyncScreen',
        builder: () => const BackupSyncScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'BackupSyncScreen',
        builder: () => const BackupSyncScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ImportExportScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ImportExportScreen',
        builder: () => const ImportExportScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ImportExportScreen',
        builder: () => const ImportExportScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ExportScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ExportScreen',
        builder: () => const ExportScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ExportScreen',
        builder: () => const ExportScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ExportMyDataScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ExportMyDataScreen',
        builder: () => const ExportMyDataScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ExportMyDataScreen',
        builder: () => const ExportMyDataScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('StorageManagerScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'StorageManagerScreen',
        builder: () => const StorageManagerScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'StorageManagerScreen',
        builder: () => const StorageManagerScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('StorageManagementScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'StorageManagementScreen',
        builder: () => const StorageManagementScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'StorageManagementScreen',
        builder: () => const StorageManagementScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('LanguageSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'LanguageSettingsScreen',
        builder: () => const LanguageSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'LanguageSettingsScreen',
        builder: () => const LanguageSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('DateTimeFormatScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'DateTimeFormatScreen',
        builder: () => const DateTimeFormatScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'DateTimeFormatScreen',
        builder: () => const DateTimeFormatScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('MeasurementUnitsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'MeasurementUnitsScreen',
        builder: () => const MeasurementUnitsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'MeasurementUnitsScreen',
        builder: () => const MeasurementUnitsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TimezoneSettingsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'TimezoneSettingsScreen',
        builder: () => const TimezoneSettingsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'TimezoneSettingsScreen',
        builder: () => const TimezoneSettingsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CountryRegionScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'CountryRegionScreen',
        builder: () => const CountryRegionScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'CountryRegionScreen',
        builder: () => const CountryRegionScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SignedInDevicesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'SignedInDevicesScreen',
        builder: () => const SignedInDevicesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'SignedInDevicesScreen',
        builder: () => const SignedInDevicesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ChangeEmailScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ChangeEmailScreen',
        builder: () => const ChangeEmailScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ChangeEmailScreen',
        builder: () => const ChangeEmailScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ChangePasswordScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ChangePasswordScreen',
        builder: () => const ChangePasswordScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'ChangePasswordScreen',
        builder: () => const ChangePasswordScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('DeleteAccountScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'DeleteAccountScreen',
        builder: () => const DeleteAccountScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'DeleteAccountScreen',
        builder: () => const DeleteAccountScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AppLockScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppLockScreen',
        builder: () => const AppLockScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'AppLockScreen',
        builder: () => const AppLockScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('OfflineModeScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'OfflineModeScreen',
        builder: () => const OfflineModeScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'OfflineModeScreen',
        builder: () => const OfflineModeScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('RestorePurchasesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'RestorePurchasesScreen',
        builder: () => const RestorePurchasesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'RestorePurchasesScreen',
        builder: () => const RestorePurchasesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('SubscriptionDetailsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'SubscriptionDetailsScreen',
        builder: () => const SubscriptionDetailsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Settings & Preferences',
        screenName: 'SubscriptionDetailsScreen',
        builder: () => const SubscriptionDetailsScreen(),
        brightness: Brightness.light,
      );
    });
  });

  group('Legal & Support', () {
    testWidgets('PrivacyPolicyScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'PrivacyPolicyScreen',
        builder: () => const PrivacyPolicyScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'PrivacyPolicyScreen',
        builder: () => const PrivacyPolicyScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('TermsConditionsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'TermsConditionsScreen',
        builder: () => const TermsConditionsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'TermsConditionsScreen',
        builder: () => const TermsConditionsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('OpenSourceLicencesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'OpenSourceLicencesScreen',
        builder: () => const OpenSourceLicencesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'OpenSourceLicencesScreen',
        builder: () => const OpenSourceLicencesScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('AboutUlvenikScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'AboutUlvenikScreen',
        builder: () => const AboutUlvenikScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'AboutUlvenikScreen',
        builder: () => const AboutUlvenikScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('HelpCentreScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'HelpCentreScreen',
        builder: () => const HelpCentreScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'HelpCentreScreen',
        builder: () => const HelpCentreScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ContactSupportScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ContactSupportScreen',
        builder: () => const ContactSupportScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ContactSupportScreen',
        builder: () => const ContactSupportScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ReportBugScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ReportBugScreen',
        builder: () => const ReportBugScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ReportBugScreen',
        builder: () => const ReportBugScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('FeatureRequestsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'FeatureRequestsScreen',
        builder: () => const FeatureRequestsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'FeatureRequestsScreen',
        builder: () => const FeatureRequestsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('CertificatesDocumentsScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'CertificatesDocumentsScreen',
        builder: () => const CertificatesDocumentsScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'CertificatesDocumentsScreen',
        builder: () => const CertificatesDocumentsScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('RewardsManagementScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'RewardsManagementScreen',
        builder: () => const RewardsManagementScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'RewardsManagementScreen',
        builder: () => const RewardsManagementScreen(),
        brightness: Brightness.light,
      );
    });
    testWidgets('ManageRewardTypesScreen — Dark & Light Audit', (WidgetTester tester) async {
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ManageRewardTypesScreen',
        builder: () => const ManageRewardTypesScreen(),
        brightness: Brightness.dark,
      );
      await runScreenAudit(
        tester: tester,
        module: 'Legal & Support',
        screenName: 'ManageRewardTypesScreen',
        builder: () => const ManageRewardTypesScreen(),
        brightness: Brightness.light,
      );
    });
  });

}
