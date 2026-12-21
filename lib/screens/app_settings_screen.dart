import '../services/plan.dart';
import 'package:flutter/material.dart';
import '../data/app_settings.dart';
import '../l10n/app_strings.dart';
import '../data/media_store.dart';
import 'backup_sync_screen.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import 'app_lock.dart';
import 'login_screen.dart';
import '../services/api_client.dart';
import 'open_source_licences_screen.dart';
import 'profile_page_screen.dart';
import 'signed_in_devices_screen.dart';
import '../services/auth_session_store.dart';
import 'two_factor_setup_screen.dart';
import 'whats_new_screen.dart';

class AppSettingsScreen extends StatefulWidget {
  final String? subscriptionPlan;
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;
  final bool? _hasTrainerPack;
  bool get hasTrainerPack => _hasTrainerPack ?? Plan.trainer;

  const AppSettingsScreen({
    super.key,
    this.subscriptionPlan,
    bool? hasSportPack,
    bool? hasTrainerPack,
  }) : _hasTrainerPack = hasTrainerPack, _hasSportPack = hasSportPack;

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  static Color get _mint => AppColors.accentMint;
  static const Color _sageIcon = Color(0xFFB6CCB5);
  static Color get _avatarBg => AppColors.surfaceElevated;
  static const Color _destructiveRed = Color(0xFF9E4747);

  String get _userSubscriptionLabel {
    final override = widget.subscriptionPlan?.trim();
    if (override != null && override.isNotEmpty) return override;
    if (widget.hasSportPack && widget.hasTrainerPack) return 'Complete';
    if (widget.hasTrainerPack) return 'Core + Trainer';
    if (widget.hasSportPack) return 'Core + Sport';
    return 'Core';
  }

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _showSearch = false;
  String _searchQuery = '';

  // Account identity, from the signed-in account.
  String get _userEmail => '${AuthSessionStore.instance.user?['email'] ?? ''}';
  String get _userName {
    final u = AuthSessionStore.instance.user ?? const <String, dynamic>{};
    final display = '${u['display_name'] ?? u['displayName'] ?? ''}'.trim();
    if (display.isNotEmpty) return display;
    final full = '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'.trim();
    return full.isNotEmpty ? full : _userEmail.split('@').first;
  }

  // Appearance
  String get _appearanceMode => AppSettings.instance.themeMode;
  bool _reduceMotion = false;

  // Preferences
  String _weightUnit = 'kg';
  String _distanceUnit = 'km';
  String _dateFormat = 'DD/MM/YYYY';
  String _timeFormat = '24-hour';
  String _startOfWeek = 'Monday';
  String _language = AppSettings.instance.language;

  // Privacy & Security
  bool _biometricsEnabled = true;
  bool _sessionLockEnabled = true;
  bool _hideSensitivePreviews = false;

  // Storage & Sync
  bool _cacheCleared = false;

  // Notifications
  bool _pushNotifications = true;
  bool _quietHours = false;
  bool _trainingReminders = true;
  bool _healthReminders = true;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String get _initials {
    final parts = _userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get _unitsSubtitle => '$_weightUnit · $_distanceUnit';
  String get _dateTimeSubtitle => '$_dateFormat · $_timeFormat';
  String get _privacySubtitle {
    final parts = <String>[];
    if (_biometricsEnabled) parts.add('Biometric Login');
    if (_sessionLockEnabled) parts.add('Session Management');
    if (parts.isEmpty) return 'Standard Protection';
    return parts.join(' · ');
  }

  String get _sessionsSubtitle => 'See and sign out your devices';

  String get _storageSubtitle =>
      '${MediaStore.instance.usedLabel} of media · Last synced: ${lastSyncLabel()}';

  String get _notificationsSubtitle =>
      'Push Notifications: ${_pushNotifications ? 'On' : 'Off'} · Quiet Hours: ${_quietHours ? 'On' : 'Off'}';

  bool _matchesQuery(List<String> terms) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return terms.any((t) => t.toLowerCase().contains(q));
  }

  void _openAccountSheet() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfilePageScreen())).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openAppearanceSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Appearance',
              subtitle: 'Choose theme mode and motion preferences',
              child: Column(
                children: [
                  for (final mode in AppSettings.themeModes)
                    _buildOptionRadioTile(
                      label: mode,
                      selected: AppSettings.instance.themeMode == mode,
                      onTap: () async {
                        await AppSettings.instance.setThemeMode(mode);
                        if (mounted) setState(() {});
                        setModalState(() {});
                      },
                    ),
                  Divider(height: 20, color: AppColors.cardBorder),
                  _buildSwitchTile(
                    label: 'Reduce Motion',
                    subtitle: 'Minimise non-essential UI transitions',
                    value: _reduceMotion,
                    onChanged: (val) {
                      setState(() => _reduceMotion = val);
                      setModalState(() {});
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openUnitsSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Units & Measurements',
              subtitle: 'Used across dog weights, GPS tracks, and weather logs',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSegmentedRow(
                    title: 'Weight',
                    options: const ['kg', 'lb'],
                    current: _weightUnit,
                    onSelect: (v) {
                      setState(() => _weightUnit = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildSegmentedRow(
                    title: 'Distance',
                    options: const ['km', 'mi'],
                    current: _distanceUnit,
                    onSelect: (v) {
                      setState(() => _distanceUnit = v);
                      setModalState(() {});
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openDateTimeSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Date & Time',
              subtitle: 'Configure calendar and session timestamp formatting',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSegmentedRow(
                    title: 'Date Format',
                    options: const ['DD/MM/YYYY', 'MM/DD/YYYY', 'YYYY-MM-DD'],
                    current: _dateFormat,
                    onSelect: (v) {
                      setState(() => _dateFormat = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildSegmentedRow(
                    title: 'Time Format',
                    options: const ['24-hour', '12-hour'],
                    current: _timeFormat,
                    onSelect: (v) {
                      setState(() => _timeFormat = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildSegmentedRow(
                    title: 'First Day of Week',
                    options: const ['Monday', 'Sunday'],
                    current: _startOfWeek,
                    onSelect: (v) {
                      setState(() => _startOfWeek = v);
                      setModalState(() {});
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openLanguageSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Language',
              subtitle: 'Select display language for Ulvenik',
              child: Column(
                children: [
                  for (final lang in const [
                    'Use device language',
                    'English (United Kingdom)',
                    'English (United States)',
                    'Deutsch',
                    'Español',
                    'Français',
                    'Svenska',
                  ])
                    _buildOptionRadioTile(
                      label: lang,
                      selected: (AppSettings.instance.language == lang) ||
                          (_language == lang),
                      onTap: () async {
                        await AppSettings.instance.setLanguage(lang);
                        if (!mounted) return;
                        setState(() => _language = lang);
                        setModalState(() {});
                      },
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openPrivacySheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Privacy & Security',
              subtitle: 'Protect workspace records and handler credentials',
              child: Column(
                children: [
                  _buildSwitchTile(
                    label: 'Biometric Login',
                    subtitle: 'Require Face ID or fingerprint on launch',
                    value: AppSettings.instance.appLock,
                    onChanged: (v) async {
                      if (v) {
                        final available = await deviceAuthAvailable();
                        if (!available) {
                          if (!mounted) return;
                          AppSnackbar.show(
                            context,
                            title: 'Biometrics Unavailable',
                            message:
                                'No screen lock or biometrics set up on this device.',
                            type: SnackbarType.warning,
                          );
                          return;
                        }
                        final ok = await authenticateWithDeviceBiometrics(
                          'Confirm your identity to enable Biometric Login',
                        );
                        if (!ok) return;
                      }
                      await AppSettings.instance.setAppLock(v);
                      if (!mounted) return;
                      setState(() => _biometricsEnabled = v);
                      setModalState(() {});
                    },
                  ),
                  _buildSwitchTile(
                    label: 'Session Management Lock',
                    subtitle: 'Auto-lock idle sessions after 15 minutes',
                    value: _sessionLockEnabled,
                    onChanged: (v) {
                      setState(() => _sessionLockEnabled = v);
                      setModalState(() {});
                    },
                  ),
                  _buildSwitchTile(
                    label: 'Hide Sensitive Previews',
                    subtitle: 'Mask vet notes in lock-screen notifications',
                    value: _hideSensitivePreviews,
                    onChanged: (v) {
                      setState(() => _hideSensitivePreviews = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TwoFactorSetupScreen(),
                          ),
                        );
                      },
                      icon: Icon(Icons.security_rounded,
                        size: 17,
                        color: _mint,
                      ),
                      label: UText(
                        'Configure Two-Factor Authentication',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: _mint,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.primaryForestGreen
                            .withValues(alpha: 0.18),
                        side: BorderSide(
                          color: AppColors.primaryForestGreen
                              .withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openActiveSessionsSheet() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignedInDevicesScreen()));
  }

  void _openStorageSyncSheet() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BackupSyncScreen())).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openNotificationsSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildSheetShell(
              sheetCtx: sheetCtx,
              title: 'Notifications',
              subtitle: 'Manage push alerts and quiet hours schedule',
              child: Column(
                children: [
                  _buildSwitchTile(
                    label: 'Push Notifications',
                    subtitle: 'Deliver instant alerts to this device',
                    value: _pushNotifications,
                    onChanged: (v) {
                      setState(() => _pushNotifications = v);
                      setModalState(() {});
                    },
                  ),
                  _buildSwitchTile(
                    label: 'Quiet Hours (22:00 – 07:00)',
                    subtitle: 'Mute non-urgent notifications overnight',
                    value: _quietHours,
                    onChanged: (v) {
                      setState(() => _quietHours = v);
                      setModalState(() {});
                    },
                  ),
                  _buildSwitchTile(
                    label: 'Training & Plan Reminders',
                    subtitle: 'Scheduled sessions and client homework updates',
                    value: _trainingReminders,
                    onChanged: (v) {
                      setState(() => _trainingReminders = v);
                      setModalState(() {});
                    },
                  ),
                  _buildSwitchTile(
                    label: 'Health & Vaccination Alerts',
                    subtitle: 'Upcoming boosters, medications, and vet visits',
                    value: _healthReminders,
                    onChanged: (v) {
                      setState(() => _healthReminders = v);
                      setModalState(() {});
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openSupportActionSheet({
    required String title,
    required String subtitle,
    required String hint,
    required String buttonLabel,
  }) {
    final msgCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: _buildSheetShell(
            sheetCtx: sheetCtx,
            title: title,
            subtitle: subtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: msgCtrl,
                  maxLines: 4,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.secondaryTextStoneGrey,
                      fontSize: 13.5,
                    ),
                    filled: true,
                    fillColor: AppColors.backgroundObsidian,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: _mint.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (msgCtrl.text.trim().isEmpty) {
                        AppSnackbar.show(
                          context,
                          title: 'Message Required',
                          message: 'Please enter details before submitting.',
                          type: SnackbarType.warning,
                        );
                        return;
                      }
                      Navigator.of(sheetCtx).pop();
                      AppSnackbar.show(
                        context,
                        title: 'Submitted',
                        message:
                            'Your $title submission has been sent to the Ulvenik team.',
                        type: SnackbarType.success,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryForestGreen,
                      foregroundColor: AppColors.onForestGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: UText(
                      buttonLabel,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openAboutOrLegalSheet({required bool isLegal}) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _buildSheetShell(
          sheetCtx: sheetCtx,
          title: isLegal ? 'Legal' : 'About Ulvenik',
          subtitle: isLegal
              ? 'Privacy Policy · Terms & Conditions · Attribution'
              : 'Version 1.0.0 (Build 42) · Precision Dog Training Platform',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(
                isLegal
                    ? 'Your training logs, dog health records, and client workspace data remain encrypted in transit and at rest. Ulvenik never sells personal or canine telemetry data.'
                    : 'Ulvenik is crafted for handlers, sport dog competitors, and professional trainers to track training progression, canine conditioning, and health history.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OpenSourceLicencesScreen(),
                      ),
                    );
                  },
                  icon: Icon(Icons.code_rounded, size: 17, color: _mint),
                  label: UText(
                    'View Open Source Licences',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: _mint,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        AppColors.primaryForestGreen.withValues(alpha: 0.18),
                    side: BorderSide(
                      color:
                          AppColors.primaryForestGreen.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmResetPreferences() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _buildSheetShell(
          sheetCtx: sheetCtx,
          title: 'Reset Preferences?',
          subtitle:
              'This restores default appearance, units (kg · km · °C), date format, and notification toggles. Your dog records will not be affected.',
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: UText(
                    'Cancel',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.primaryTextOffWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      AppSettings.instance.setThemeMode('Dark');
                      _reduceMotion = false;
                      _weightUnit = 'kg';
                      _distanceUnit = 'km';
                      _dateFormat = 'DD/MM/YYYY';
                      _timeFormat = '24-hour';
                      _startOfWeek = 'Monday';
                      _language = 'English';
                      _pushNotifications = true;
                      _quietHours = false;
                    });
                    Navigator.of(sheetCtx).pop();
                    AppSnackbar.show(
                      context,
                      title: 'Preferences Reset',
                      message:
                          'Default appearance and display settings restored.',
                      type: SnackbarType.success,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const UText(
                    'Reset Defaults',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmClearCache() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _buildSheetShell(
          sheetCtx: sheetCtx,
          title: 'Clear Cached Data?',
          subtitle: _cacheCleared
              ? 'Temporary cache is already clean (0 MB).'
              : 'Frees ~200 MB of temporary media thumbnails. All training sessions, videos, and health records stay safe.',
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: UText(
                    'Cancel',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.primaryTextOffWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _cacheCleared = true;
                    });
                    Navigator.of(sheetCtx).pop();
                    AppSnackbar.show(
                      context,
                      title: 'Cache Cleared',
                      message: 'Temporary files removed.',
                      type: SnackbarType.success,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.errorDestructive,
                    foregroundColor: AppColors.primaryTextOffWhite,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const UText(
                    'Clear Cache',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmSignOut() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _buildSheetShell(
          sheetCtx: sheetCtx,
          title: 'Sign Out of Ulvenik?',
          subtitle:
              'Your synced records remain safe in the cloud. You can sign back in as $_userEmail anytime.',
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: UText(
                    'Stay Signed In',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.primaryTextOffWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    Navigator.of(sheetCtx).pop();
                    await UlvenikApiClient.instance.logout();
                    navigator.pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.errorDestructive,
                    foregroundColor: AppColors.primaryTextOffWhite,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const UText(
                    'Sign Out',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final showAppearance =
        _matchesQuery(['Appearance', _appearanceMode, 'Dark Mode', 'Theme']);
    final showPreferences = _matchesQuery([
      'Preferences',
      'Units & Measurements',
      _unitsSubtitle,
      'Date & Time',
      _dateTimeSubtitle,
      'Language',
      _language,
    ]);
    final showPrivacy = _matchesQuery([
      'Privacy & Security',
      _privacySubtitle,
      'Active Sessions',
      _sessionsSubtitle,
      'Biometric Login',
    ]);
    final showStorage =
        _matchesQuery(['Storage & Sync', _storageSubtitle, 'Cloud']);
    final showNotifications =
        _matchesQuery(['Notifications', _notificationsSubtitle, 'Quiet Hours']);
    final showSupport = _matchesQuery([
      'Support',
      'Help Centre',
      'Contact Support',
      'Report a Bug',
      'Feature Requests',
    ]);
    final showAbout = _matchesQuery([
      'About Ulvenik',
      "What's New",
      'Legal',
      'Privacy Policy',
      'Terms & Conditions',
    ]);
    final showAdvanced = _matchesQuery([
      'Advanced',
      'Reset Preferences',
      'Clear Cached Data',
      'Sign Out',
    ]);

    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.backgroundObsidian,
            border: Border(
              bottom: BorderSide(color: AppColors.cardBorder, width: 1),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: UlvenikIcon(UlvenikIcons.back,
                        color: AppColors.secondaryTextStoneGrey,
                        size: 26,
                      ),
                      tooltip: AppStrings.tr('Back'),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: UText(
                        'Settings',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _showSearch = !_showSearch;
                          if (!_showSearch) {
                            _searchController.clear();
                            _searchQuery = '';
                          }
                        });
                        if (_showSearch) {
                          _searchFocusNode.requestFocus();
                        }
                      },
                      tooltip: AppStrings.tr('Search Settings'),
                      icon: UlvenikIcon(UlvenikIcons.search,
                        color: _showSearch
                            ? _mint
                            : AppColors.secondaryTextStoneGrey,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_showSearch) ...[
              Container(
                height: 46,
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.cardsCarbon,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.search,
                      color: AppColors.secondaryTextStoneGrey,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 14,
                        ),
                        cursorColor: _mint,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('Search Settings...'),
                          hintStyle: TextStyle(
                            fontFamily: 'Inter',
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                        },
                        child: Icon(Icons.close_rounded,
                          color: AppColors.secondaryTextStoneGrey,
                          size: 18,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            _buildAccountCard(),
            if (showAppearance) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('APPEARANCE'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.palette_outlined,
                  title: 'Appearance',
                  subtitle: _appearanceMode,
                  onTap: _openAppearanceSheet,
                ),
              ]),
            ],
            if (showPreferences) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('PREFERENCES'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.straighten_rounded,
                  title: 'Units & Measurements',
                  subtitle: _unitsSubtitle,
                  onTap: _openUnitsSheet,
                ),
                _buildSettingsRow(
                  icon: Icons.calendar_today_outlined,
                  title: 'Date & Time',
                  subtitle: _dateTimeSubtitle,
                  onTap: _openDateTimeSheet,
                ),
                _buildSettingsRow(
                  icon: Icons.language_rounded,
                  title: context.tr('Language'),
                  subtitle: context.tr(_language),
                  onTap: _openLanguageSheet,
                ),
              ]),
            ],
            if (showPrivacy) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('PRIVACY & SECURITY'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.shield_outlined,
                  title: 'Privacy & Security',
                  subtitle: _privacySubtitle,
                  onTap: _openPrivacySheet,
                ),
                _buildSettingsRow(
                  icon: Icons.devices_rounded,
                  title: 'Active Sessions',
                  subtitle: _sessionsSubtitle,
                  onTap: _openActiveSessionsSheet,
                ),
              ]),
            ],
            if (showStorage) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('STORAGE'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.cloud_outlined,
                  title: 'Storage & Sync',
                  subtitle: _storageSubtitle,
                  onTap: _openStorageSyncSheet,
                ),
              ]),
            ],
            if (showNotifications) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('NOTIFICATIONS'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notifications',
                  subtitle: _notificationsSubtitle,
                  onTap: _openNotificationsSheet,
                ),
              ]),
            ],
            if (showSupport) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('SUPPORT'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.help_outline_rounded,
                  title: 'Help Centre',
                  onTap: () => _openSupportActionSheet(
                    title: 'Help Centre',
                    subtitle:
                        'Search guides on multi-dog workspaces, offline field mode, and training analytics.',
                    hint: 'Ask a question or describe what you need help with...',
                    buttonLabel: 'Send Help Inquiry',
                  ),
                ),
                _buildSettingsRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Contact Support',
                  onTap: () => _openSupportActionSheet(
                    title: 'Contact Support',
                    subtitle:
                        '$_userSubscriptionLabel support · Typical response within 24 hours.',
                    hint: 'How can our support team assist you today?',
                    buttonLabel: 'Send Message',
                  ),
                ),
                _buildSettingsRow(
                  icon: Icons.warning_amber_rounded,
                  title: 'Report a Bug',
                  onTap: () => _openSupportActionSheet(
                    title: 'Report a Bug',
                    subtitle:
                        'Include steps to reproduce so our engineering team can investigate.',
                    hint: 'Describe what happened and what you expected...',
                    buttonLabel: 'Submit Bug Report',
                  ),
                ),
                _buildSettingsRow(
                  icon: Icons.lightbulb_outline_rounded,
                  title: 'Feature Requests',
                  onTap: () => _openSupportActionSheet(
                    title: 'Feature Requests',
                    subtitle:
                        'Suggest sport modules, analytics metrics, or trainer workflow tools.',
                    hint: 'Share your feature idea for Ulvenik...',
                    buttonLabel: 'Submit Feature Idea',
                  ),
                ),
              ]),
            ],
            if (showAbout) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('ABOUT'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.info_outline_rounded,
                  title: 'About Ulvenik',
                  subtitle: 'Version 1.0.0 (Build 42)',
                  onTap: () => _openAboutOrLegalSheet(isLegal: false),
                ),
                _buildSettingsRow(
                  icon: Icons.auto_awesome_outlined,
                  title: "What's New",
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const WhatsNewScreen(),
                      ),
                    );
                  },
                ),
                _buildSettingsRow(
                  icon: Icons.description_outlined,
                  title: 'Legal',
                  subtitle: 'Privacy Policy · Terms & Conditions',
                  onTap: () => _openAboutOrLegalSheet(isLegal: true),
                ),
              ]),
            ],
            if (showAdvanced) ...[
              const SizedBox(height: 24),
              _buildSectionHeader('ADVANCED'),
              const SizedBox(height: 8),
              _buildGroupCard([
                _buildSettingsRow(
                  icon: Icons.refresh_rounded,
                  title: 'Reset Preferences',
                  subtitle: 'Restore default appearance and display settings',
                  onTap: _confirmResetPreferences,
                ),
                _buildSettingsRow(
                  icon: Icons.delete_outline_rounded,
                  iconColor: _destructiveRed,
                  title: 'Clear Cached Data',
                  titleColor: _destructiveRed,
                  subtitle: _cacheCleared
                      ? 'Cache cleared (0 MB temporary files).'
                      : 'Removes temporary files. Your records stay safe.',
                  onTap: _confirmClearCache,
                ),
              ]),
              const SizedBox(height: 20),
              Material(
                color: AppColors.cardsCarbon,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: _confirmSignOut,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    alignment: Alignment.center,
                    child: const UText(
                      'Sign Out',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: _destructiveRed,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            Center(
              child: UText(
                'Ulvenik · v1.0.0 · © 2025 Ulvenik Ltd',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: AppColors.secondaryTextStoneGrey.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const UlvenikBottomNav(
        activeTab: UlvenikNavTab.more,
      ),
    );
  }

  Widget _buildAccountCard() {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _openAccountSheet,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _avatarBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.cardBorder,
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: UText(
                  _initials,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      _userName,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    UText(
                      _userEmail,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryForestGreen
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: AppColors.primaryForestGreen
                              .withValues(alpha: 0.45),
                        ),
                      ),
                      child: UText(
                        _userSubscriptionLabel.toUpperCase(),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: _mint,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              UlvenikIcon(UlvenikIcons.details,
                color: AppColors.secondaryTextStoneGrey,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: UText(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          color: AppColors.secondaryTextStoneGrey,
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _buildGroupCard(List<Widget> rows) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.cardBorder),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _buildSettingsRow({
    required IconData icon,
    Color? iconColor,
    required String title,
    Color? titleColor,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              UlvenikIcon.fromMaterial(
                icon,
                color: iconColor ?? _sageIcon,
                size: 20,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      title,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: titleColor ?? AppColors.primaryTextOffWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      UText(
                        subtitle,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: AppColors.secondaryTextStoneGrey,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              UlvenikIcon(UlvenikIcons.details,
                color: AppColors.secondaryTextStoneGrey,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetShell({
    required BuildContext sheetCtx,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(
          top: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryTextStoneGrey
                        .withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: UText(
                      title,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    icon: Icon(Icons.close_rounded,
                      color: AppColors.secondaryTextStoneGrey,
                      size: 20,
                    ),
                  ),
                ],
              ),
              UText(
                subtitle,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildOptionRadioTile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: UText(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: selected ? _mint : AppColors.primaryTextOffWhite,
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            UlvenikIcon.fromMaterial(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? _mint : AppColors.secondaryTextStoneGrey,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UText(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                UText(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.primaryForestGreen,
            activeThumbColor: _mint,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedRow({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          title,
          style: TextStyle(
            fontFamily: 'Inter',
            color: AppColors.secondaryTextStoneGrey,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: options.map((opt) {
            final isSelected = opt == current;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: opt == options.last ? 0 : 8,
                ),
                child: GestureDetector(
                  onTap: () => onSelect(opt),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryForestGreen.withValues(alpha: 0.25)
                          : AppColors.backgroundObsidian,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? _mint.withValues(alpha: 0.55)
                            : AppColors.cardBorder,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: UText(
                      opt,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: isSelected
                            ? _mint
                            : AppColors.secondaryTextStoneGrey,
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
