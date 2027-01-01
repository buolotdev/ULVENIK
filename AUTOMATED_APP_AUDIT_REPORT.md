# Automated Full-App Visual & Functional Audit Report

**Generated:** 2027-01-01T23:44:48.741392
**Audit Scope:** 14 Review Modules | Dark & Light Modes | Visual Blending | Missing Icons | Layout Overflows | Button & Modal Interactions

## 1. Executive Summary

| Metric | Count | Percentage |
| :--- | :--- | :--- |
| **Total Screen Test Runs** | 310 | 100% |
| **Visual Checks Passed** | 308 / 310 | 99.4% |
| **Functional Checks Passed** | 310 / 310 | 100.0% |
| **Full Pass Rate (Zero Issues)** | 308 / 310 | 99.4% |
| **Layout Overflows Detected** | 2 | - |
| **Text Contrast / Blending Issues** | 0 | - |
| **Missing SVG Icons / Broken Assets** | 0 | - |
| **Functional / Click / Modal Crashes** | 0 | - |

## 2. Module Breakdown Summary

| Module | Screens Tested | Visual Pass Rate | Functional Pass Rate | Status |
| :--- | :---: | :---: | :---: | :---: |
| **Auth & Onboarding** | 20 | 20 / 20 | 20 / 20 | ✅ PERFECT |
| **Dogs & Profiles** | 14 | 14 / 14 | 14 / 14 | ✅ PERFECT |
| **Core Training** | 10 | 10 / 10 | 10 / 10 | ✅ PERFECT |
| **Skills & Activities** | 22 | 22 / 22 | 22 / 22 | ✅ PERFECT |
| **Health & Medical** | 42 | 42 / 42 | 42 / 42 | ✅ PERFECT |
| **Strength & Conditioning** | 16 | 16 / 16 | 16 / 16 | ✅ PERFECT |
| **Sport & Competition** | 22 | 22 / 22 | 22 / 22 | ✅ PERFECT |
| **Goals & Milestones** | 8 | 8 / 8 | 8 / 8 | ✅ PERFECT |
| **Timeline & Journey** | 34 | 34 / 34 | 34 / 34 | ✅ PERFECT |
| **Media & Gallery** | 16 | 16 / 16 | 16 / 16 | ✅ PERFECT |
| **Trainer & Client Workspace** | 30 | 30 / 30 | 30 / 30 | ✅ PERFECT |
| **Home & Quick Actions** | 10 | 10 / 10 | 10 / 10 | ✅ PERFECT |
| **Settings & Preferences** | 44 | 42 / 44 | 44 / 44 | ⚠️ ISSUES DETECTED |
| **Legal & Support** | 22 | 22 / 22 | 22 / 22 | ✅ PERFECT |

## 3. RenderFlex Layout Overflows

| Screen | Mode | Overflow Details |
| :--- | :--- | :--- |
| `ExportMyDataScreen` | Dark | Overflow by 5.8 px: A RenderFlex overflowed by 5.8 pixels on the right. (file:///C:/Users/Haram/Documents/GitHub/ULVENIK/lib/screens/export_my_data_screen.dart:1284:11) |
| `ExportMyDataScreen` | Light | Overflow by 5.8 px: A RenderFlex overflowed by 5.8 pixels on the right. (file:///C:/Users/Haram/Documents/GitHub/ULVENIK/lib/screens/export_my_data_screen.dart:1284:11) |

## 4. Text Contrast & Blending Audit

✅ **No text blending or low-contrast text detected across all modes.**

## 5. Icon & Media Asset Audit

✅ **All UlvenikIcon SVGs and media references resolved correctly.**

## 6. Functional & Interaction Audit

✅ **All button taps, switches, text inputs, and modals triggered and dismissed cleanly with 0 crashes.**

## 7. Master Screen-by-Screen Audit Matrix

| Module | Screen Name | Mode | Buttons Tested | Modals / Dialogs | Visual Status | Functional Status | Notes |
| :--- | :--- | :---: | :---: | :--- | :---: | :---: | :--- |
| Auth & Onboarding | `SplashScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `SplashScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `WelcomeScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `WelcomeScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `LoginScreen` | Dark | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `LoginScreen` | Light | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `RegisterScreen` | Dark | 5 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `RegisterScreen` | Light | 5 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `OnboardingScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `OnboardingScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `ForgotPasswordScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `ForgotPasswordScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `CreatePasswordScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `CreatePasswordScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `EmailVerificationScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `EmailVerificationScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `TwoFactorSetupScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `TwoFactorSetupScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `PasswordUpdatedScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Auth & Onboarding | `PasswordUpdatedScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `MyDogsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `MyDogsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `DogProfileScreen` | Dark | 5 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `DogProfileScreen` | Light | 5 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `DogsAllWorkspacesScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `DogsAllWorkspacesScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `ArchivedDogsScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `ArchivedDogsScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `AddDogScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `AddDogScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `EditProfileScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `EditProfileScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `ChangePhotoScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Dogs & Profiles | `ChangePhotoScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Core Training | `TrainingScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `TrainingScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `RecordSessionScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `RecordSessionScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionDetailsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionDetailsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionRecordsScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionRecordsScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionTemplatesScreen` | Dark | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Core Training | `SessionTemplatesScreen` | Light | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `SkillsListScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `SkillsListScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `SkillDetailsScreen` | Dark | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `SkillDetailsScreen` | Light | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `AddSkillScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `AddSkillScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `EditExerciseScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `EditExerciseScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ExerciseDetailsScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ExerciseDetailsScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityLibraryScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityLibraryScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityDetailsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityDetailsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `CreateActivityScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `CreateActivityScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityGoalsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityGoalsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityInsightsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityInsightsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityStatisticsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Skills & Activities | `ActivityStatisticsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthScreen` | Dark | 8 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthScreen` | Light | 8 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthDashboardScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthDashboardScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRecordsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRecordsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRecordDetailsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRecordDetailsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `AddHealthRecordScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `AddHealthRecordScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthArchiveScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthArchiveScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRemindersScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthRemindersScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthReportsTimelineScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthReportsTimelineScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthStatisticsScreen` | Dark | 4 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthStatisticsScreen` | Light | 4 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthSettingsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `HealthSettingsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `DentalCareScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `DentalCareScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `InjuriesRecoveryScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `InjuriesRecoveryScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `MedicationManagerScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `MedicationManagerScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `PhysioHydroHubScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `PhysioHydroHubScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `SupplementsScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `SupplementsScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `SurgeryProceduresScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `SurgeryProceduresScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `VaccinationManagerScreen` | Dark | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `VaccinationManagerScreen` | Light | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `VetVisitsScreen` | Dark | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `VetVisitsScreen` | Light | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `WeightTrackerScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `WeightTrackerScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `BodyConditionScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `BodyConditionScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `ReproductiveHealthScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Health & Medical | `ReproductiveHealthScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `StrengthConditioningDashboardScreen` | Dark | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `StrengthConditioningDashboardScreen` | Light | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCArchiveScreen` | Dark | 11 | Dialog, Dialog, Dialog | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCArchiveScreen` | Light | 11 | Dialog, Dialog, Dialog | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCSettingsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCSettingsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `EquipmentScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `EquipmentScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCActivityLibraryScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCActivityLibraryScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCArchivedActivitiesScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCArchivedActivitiesScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCSessionsHistoryScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCSessionsHistoryScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCAnalytics` | Dark | 5 | None | ✅ PASS | ✅ PASS | Clean |
| Strength & Conditioning | `SCAnalytics` | Light | 5 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionsOverviewScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionsOverviewScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionDetailsScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionDetailsScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionResultsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CompetitionResultsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `AddCompetitionScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `AddCompetitionScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `RecordCompetitionResultScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `RecordCompetitionResultScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CreateSportScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `CreateSportScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `MySportsScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `MySportsScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportPackOverviewScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportPackOverviewScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportStatisticsScreen` | Dark | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportStatisticsScreen` | Light | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportDetailsIgpScreen` | Dark | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `SportDetailsIgpScreen` | Light | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `QualificationsTitlesAwardsScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Sport & Competition | `QualificationsTitlesAwardsScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `GoalsListScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `GoalsListScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `GoalDetailsScreen` | Dark | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `GoalDetailsScreen` | Light | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `CreateGoalScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `CreateGoalScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `AchievementsTitlesScreen` | Dark | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Goals & Milestones | `AchievementsTitlesScreen` | Light | 3 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineScreen` | Dark | 6 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineScreen` | Light | 6 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineDashboardScreen` | Dark | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineDashboardScreen` | Light | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineCalendarScreen` | Dark | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineCalendarScreen` | Light | 7 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineEventDetailsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineEventDetailsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineArchiveScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineArchiveScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineExportScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineExportScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineFavouritesScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineFavouritesScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineFiltersScreen` | Dark | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineFiltersScreen` | Light | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineInsightsScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineInsightsScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSearchScreen` | Dark | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSearchScreen` | Light | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSettingsScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSettingsScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineStatisticsScreen` | Dark | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineStatisticsScreen` | Light | 5 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineActivityMapScreen` | Dark | 4 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineActivityMapScreen` | Light | 4 | BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSmartCollectionsScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineSmartCollectionsScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineMemoriesScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineMemoriesScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineCompareScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `TimelineCompareScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `GlobalCalendarScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Timeline & Journey | `GlobalCalendarScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaLibraryScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaLibraryScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaCollectionsScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaCollectionsScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaFavouritesScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaFavouritesScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaSearchScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaSearchScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaUploadManagerScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaUploadManagerScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `PhotoViewerScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `PhotoViewerScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `VideoViewerScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `VideoViewerScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaStorageScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Media & Gallery | `MediaStorageScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerDashboardScreen` | Dark | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerDashboardScreen` | Light | 4 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerClientsScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerClientsScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerProfileScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerProfileScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerAnalyticsScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerAnalyticsScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerReportsScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerReportsScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerWorkspaceSettingsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerWorkspaceSettingsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerNotificationsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `TrainerNotificationsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientsPageScreen` | Dark | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientsPageScreen` | Light | 6 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientProfileScreen` | Dark | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientProfileScreen` | Light | 3 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientDogsScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientDogsScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientHomeworkScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientHomeworkScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientNotesScreen` | Dark | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientNotesScreen` | Light | 4 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientPermissionsScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientPermissionsScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientProgressScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `ClientProgressScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `BillingHistoryScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Trainer & Client Workspace | `BillingHistoryScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `HomepageScreen` | Dark | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `HomepageScreen` | Light | 2 | BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `StatisticsTab` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `StatisticsTab` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `HomeWidgetsScreen` | Dark | 6 | BottomSheet, BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `HomeWidgetsScreen` | Light | 6 | BottomSheet, BottomSheet, BottomSheet | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `EditHomeLayoutScreen` | Dark | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `EditHomeLayoutScreen` | Light | 3 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `WhatsNewScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Home & Quick Actions | `WhatsNewScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppSettingsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppSettingsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppearanceSettingsScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppearanceSettingsScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `NotificationSettingsScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `NotificationSettingsScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `BackupSyncScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `BackupSyncScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ImportExportScreen` | Dark | 7 | BottomSheet, BottomSheet, Dialog | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ImportExportScreen` | Light | 7 | BottomSheet, BottomSheet, Dialog | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ExportScreen` | Dark | 12 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ExportScreen` | Light | 12 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ExportMyDataScreen` | Dark | 2 | None | ❌ FAIL | ✅ PASS | 1 overflow(s) |
| Settings & Preferences | `ExportMyDataScreen` | Light | 2 | None | ❌ FAIL | ✅ PASS | 1 overflow(s) |
| Settings & Preferences | `StorageManagerScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `StorageManagerScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `StorageManagementScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `StorageManagementScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `LanguageSettingsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `LanguageSettingsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `DateTimeFormatScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `DateTimeFormatScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `MeasurementUnitsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `MeasurementUnitsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `TimezoneSettingsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `TimezoneSettingsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `CountryRegionScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `CountryRegionScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `SignedInDevicesScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `SignedInDevicesScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ChangeEmailScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ChangeEmailScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ChangePasswordScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `ChangePasswordScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `DeleteAccountScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `DeleteAccountScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppLockScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `AppLockScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `OfflineModeScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `OfflineModeScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `RestorePurchasesScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `RestorePurchasesScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `SubscriptionDetailsScreen` | Dark | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Settings & Preferences | `SubscriptionDetailsScreen` | Light | 6 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `PrivacyPolicyScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `PrivacyPolicyScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `TermsConditionsScreen` | Dark | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `TermsConditionsScreen` | Light | 2 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `OpenSourceLicencesScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `OpenSourceLicencesScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `AboutUlvenikScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `AboutUlvenikScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `HelpCentreScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `HelpCentreScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ContactSupportScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ContactSupportScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ReportBugScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ReportBugScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `FeatureRequestsScreen` | Dark | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `FeatureRequestsScreen` | Light | 1 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `CertificatesDocumentsScreen` | Dark | 11 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `CertificatesDocumentsScreen` | Light | 11 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `RewardsManagementScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `RewardsManagementScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ManageRewardTypesScreen` | Dark | 0 | None | ✅ PASS | ✅ PASS | Clean |
| Legal & Support | `ManageRewardTypesScreen` | Light | 0 | None | ✅ PASS | ✅ PASS | Clean |
