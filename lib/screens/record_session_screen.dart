import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/app_settings.dart';
import '../theme/app_colors.dart';
import 'activity_library_screen.dart';
import '../widgets/session_rating.dart';
import '../widgets/session_items_picker.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/custom_snackbar.dart';
import 'session_details_screen.dart';
import '../l10n/app_strings.dart';

class RecordSessionScreen extends StatefulWidget {
  final String? initialActivityName;
  final String? initialCategory;
  final IconData? initialIcon;
  final bool startWithActivity;
  final List<CustomActivityMetric>? initialCustomMetrics;

  const RecordSessionScreen({
    super.key,
    this.initialActivityName,
    this.initialCategory,
    this.initialIcon,
    this.startWithActivity = true,
    this.initialCustomMetrics,
  });

  @override
  State<RecordSessionScreen> createState() => _RecordSessionScreenState();
}

class _RecordSessionScreenState extends State<RecordSessionScreen> {
  // Scandinavian Obsidian / Carbon Dark Theme
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _surfaceHigh => AppColors.surfaceElevated;
  static const _forestGreen = Color(0xFF2F5D50);
  static Color get _mint => AppColors.accentMint;
  static Color get _sage => AppColors.secondarySage;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static const _outline = Color(0xFF89938E);
  static const _outlineVariant = Color(0xFF404944);

  static Border get _hairlineBorder => Border.all(color: AppColors.cardBorder);
  static BorderSide get _hairlineSide => BorderSide(color: AppColors.cardBorder);

  ThemeData get _pickerTheme {
    final base = AppSettings.instance.isDark ? ThemeData.dark() : ThemeData.light();
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: _forestGreen,
        onPrimary: AppColors.onForestGreen,
        surface: _carbon,
        onSurface: _offWhite,
      ),
      dialogTheme: DialogThemeData(backgroundColor: _carbon),
    );
  }

  // Activity Selection State
  late bool _hasActivity;
  String _activityName = 'Hill Work';
  String _category = 'Strength & Conditioning';
  IconData _activityIcon = Icons.terrain;

  // Date & Time State
  DateTime _selectedDate = DateTime(2026, 8, 27);
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 30);
  TimeOfDay _endTime = const TimeOfDay(hour: 10, minute: 15);

  // Metrics State
  String _intensity = 'Med'; // 'Low', 'Med', 'High'
  List<Map<String, String>> _recordedCustomMetrics = [];

  // Rating & Notes
  int _rating = 0; // Optional: 0 = not rated, 1-4 = Needs Work..Excellent (see SessionRating)
  List<String> _rewards = [];
  List<String> _equipment = [];
  final TextEditingController _notesController = TextEditingController();

  // Media attachments
  final List<Map<String, dynamic>> _attachedMedia = [];

  // Library activities catalog for picker
  final List<Map<String, dynamic>> _availableActivities = const [
    {
      'name': 'Hill Work',
      'category': 'Strength & Conditioning',
      'icon': Icons.terrain,
      'customMetrics': [
        {'name': 'Distance', 'unit': 'metres', 'default': '3200'},
        {'name': 'Load', 'unit': 'kg', 'default': '15'},
      ],
    },
    {
      'name': 'Swimming Fitness',
      'category': 'Hydrotherapy & Endurance',
      'icon': Icons.pool,
      'customMetrics': [
        {'name': 'Distance', 'unit': 'metres', 'default': '1800'},
      ],
    },
    {
      'name': 'Sprint Intervals',
      'category': 'Cardio & Speed',
      'icon': Icons.directions_run,
      'customMetrics': [
        {'name': 'Speed', 'unit': 'mph', 'default': '22'},
        {'name': 'Repetitions', 'unit': 'reps', 'default': '8'},
      ],
    },
    {
      'name': 'Weighted Carries',
      'category': 'Power & Core',
      'icon': Icons.fitness_center,
      'customMetrics': [
        {'name': 'Load', 'unit': 'kg', 'default': '15'},
        {'name': 'Repetitions', 'unit': 'reps', 'default': '12'},
      ],
    },
    {
      'name': 'Treadmill Sprints',
      'category': 'Endurance Work',
      'icon': Icons.speed,
      'customMetrics': [
        {'name': 'Speed', 'unit': 'mph', 'default': '16'},
        {'name': 'Incline', 'unit': '%', 'default': '6'},
      ],
    },
    {
      'name': 'Core & Balance',
      'category': 'Stability Drill',
      'icon': Icons.shield,
      'customMetrics': [
        {'name': 'Height', 'unit': 'cm', 'default': '30'},
        {'name': 'Repetitions', 'unit': 'reps', 'default': '10'},
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialActivityName != null &&
        widget.initialActivityName!.isNotEmpty) {
      _hasActivity = true;
      _activityName = widget.initialActivityName!;
      _category = widget.initialCategory ?? 'Strength & Conditioning';
      _activityIcon = widget.initialIcon ?? Icons.terrain;
    } else {
      _hasActivity = widget.startWithActivity;
    }

    if (widget.initialCustomMetrics != null) {
      _recordedCustomMetrics = widget.initialCustomMetrics!
          .map((m) => {'name': m.name, 'unit': m.unit, 'value': '10'})
          .toList();
    } else if (_hasActivity) {
      final match = _availableActivities.firstWhere(
        (a) => a['name'] == _activityName,
        orElse: () => _availableActivities.first,
      );
      final list = match['customMetrics'] as List<dynamic>?;
      if (list != null) {
        _recordedCustomMetrics = list
            .map((m) => {
                  'name': m['name'].toString(),
                  'unit': m['unit'].toString(),
                  'value': m['default']?.toString() ?? '10',
                })
            .toList();
      }
    }

    _notesController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  int get _durationMinutes {
    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    final endMinutes = _endTime.hour * 60 + _endTime.minute;
    final diff = endMinutes - startMinutes;
    return diff > 0 ? diff : 45;
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String get _formattedDate {
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    final monthStr = _months[_selectedDate.month - 1];
    final formatted = '${_selectedDate.day} $monthStr ${_selectedDate.year}';
    return isToday ? 'Today, $formatted' : formatted;
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hour = t.hour.toString().padLeft(2, '0');
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: _pickerTheme,
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      builder: (context, child) {
        return Theme(
          data: _pickerTheme,
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
      builder: (context, child) {
        return Theme(
          data: _pickerTheme,
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  void _saveSession() {
    if (!_hasActivity) {
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.show(
        context,
        message: 'Please select an activity first',
        type: SnackbarType.warning,
      );
      return;
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    AppSnackbar.show(
      context,
      message: 'Session saved: $_activityName ($_durationMinutes min)',
      type: SnackbarType.success,
    );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SessionDetailsScreen(
          sessionTitle: _activityName,
          dateSubtitle: _formattedDate,
          shortDate:
              '${_selectedDate.day} ${_months[_selectedDate.month - 1]} ${_selectedDate.year}',
          durationText:
              '${_durationMinutes ~/ 60 > 0 ? '${_durationMinutes ~/ 60}h ' : ''}${_durationMinutes % 60}m',
          initialRating: _rating,
          intensity: _intensity,
          notes: _notesController.text.isNotEmpty
              ? _notesController.text
              : 'Completed session with focus on cadence and consistency.',
          customMetrics: _recordedCustomMetrics,
          attachedMedia: _attachedMedia,
        ),
      ),
    );
  }

  void _discardSession() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: _hairlineSide,
        ),
        title: UText(
          'Discard Session?',
          style: TextStyle(color: _offWhite, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: UText(
          'Are you sure you want to discard this recorded training session? Unsaved metrics will be lost.',
          style: TextStyle(color: _stoneGrey, fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: UText('Keep Editing', style: TextStyle(color: _sage)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Pop screen
              ScaffoldMessenger.of(context).clearSnackBars();
              AppSnackbar.show(
                context,
                message: 'Session draft discarded',
                type: SnackbarType.info,
              );
            },
            child: UText('Discard', style: TextStyle(color: AppColors.destructiveText)),
          ),
        ],
      ),
    );
  }

  void _showActivityPickerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                UText(
                  'Select Activity',
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_hasActivity)
                  InkWell(
                    onTap: () {
                      setState(() {
                        _hasActivity = false;
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).clearSnackBars();
                      AppSnackbar.show(
                        context,
                        message: 'Cleared selected activity',
                        type: SnackbarType.info,
                      );
                    },
                    child: UText(
                      'Clear Selection',
                      style: TextStyle(
                        color: AppColors.destructiveText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            ..._availableActivities.map((act) {
              final isSelected =
                  _hasActivity && _activityName == act['name'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _hasActivity = true;
                      _activityName = act['name'] as String;
                      _category = act['category'] as String;
                      _activityIcon = act['icon'] as IconData;
                      final metrics = act['customMetrics'] as List<dynamic>?;
                      if (metrics != null && metrics.isNotEmpty) {
                        _recordedCustomMetrics = metrics
                            .map((m) => {
                                  'name': m['name'].toString(),
                                  'unit': m['unit'].toString(),
                                  'value': m['default']?.toString() ?? '10',
                                })
                            .toList();
                      } else {
                        _recordedCustomMetrics = [];
                      }
                    });
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).clearSnackBars();
                    AppSnackbar.show(
                      context,
                      message: 'Selected "${act['name']}"',
                      type: SnackbarType.success,
                    );
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? _surfaceHigh : _obsidian,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? _forestGreen
                            : AppColors.cardBorder,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _forestGreen.withValues(alpha: 0.3),
                            shape: BoxShape.circle,
                          ),
                          child: UlvenikIcon.fromMaterial(act['icon'] as IconData,
                              color: _mint, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UText(
                                act['name'] as String,
                                style: TextStyle(
                                  color: _offWhite,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              UText(
                                act['category'] as String,
                                style: TextStyle(
                                  color: _stoneGrey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          UlvenikIcon(UlvenikIcons.completed,
                              color: _mint, size: 20),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
          ),
        ),
      ),
    );
  }

  void _showCustomMetricAdjuster(String title, String unit,
      String currentVal, ValueChanged<String> onSaved) {
    final ctrl = TextEditingController(text: currentVal);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: _hairlineSide,
        ),
        title: UText('Record $title ($unit)',
            style: TextStyle(
                color: _offWhite, fontSize: 17, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          style: TextStyle(color: _offWhite, fontSize: 18),
          decoration: InputDecoration(
            suffixText: unit,
            suffixStyle: TextStyle(color: _stoneGrey),
            filled: true,
            fillColor: _obsidian,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: _hairlineSide,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: UText('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: _offWhite,
            ),
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isNotEmpty) {
                onSaved(text);
              }
              Navigator.pop(ctx);
            },
            child: const UText('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      // No duplicate bottom navigation bar!
      appBar: AppBar(
        backgroundColor: _obsidian,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: _mint, size: 24),
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: AppStrings.tr('Back'),
        ),
        title: GestureDetector(
          onDoubleTap: () {
            setState(() {
              _hasActivity = !_hasActivity;
            });
            AppSnackbar.show(
              context,
              message: _hasActivity
                  ? 'Switched to Activity Pre-selected'
                  : 'Switched to No Activity Selected',
              type: SnackbarType.info,
            );
          },
          child: UText(
            'RECORD S&C SESSION',
            style: TextStyle(
              color: _offWhite,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: InkWell(
                onTap: _discardSession,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: UText(
                    'DISCARD',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Scrollable Body
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_hasActivity) ...[
                  // ==========================================
                  // STATE A: ACTIVITY PRE-SELECTED
                  // ==========================================
                  _buildSelectedActivityCard(),
                  const SizedBox(height: 24),

                  _buildSelectedDateTimeCard(),
                  const SizedBox(height: 24),

                  if (_recordedCustomMetrics.isNotEmpty) ...[
                    _buildSessionMetricsGrid(),
                    const SizedBox(height: 24),
                  ],

                  _buildIntensityCard(),
                  const SizedBox(height: 24),

                  _buildRatingCard(),
                  const SizedBox(height: 24),

                  // Optional, session-wide; same fields as Training.
                  SessionItemsField(
                    kind: SessionItemKind.rewards,
                    selected: _rewards,
                    onChanged: (v) => setState(() => _rewards = v),
                  ),
                  const SizedBox(height: 10),
                  SessionItemsField(
                    kind: SessionItemKind.equipment,
                    selected: _equipment,
                    onChanged: (v) => setState(() => _equipment = v),
                  ),
                  const SizedBox(height: 24),

                  _buildNotesCard(),
                  const SizedBox(height: 24),

                  _buildMediaSection(),
                ] else ...[
                  // ==========================================
                  // STATE B: NO ACTIVITY SELECTED
                  // ==========================================
                  _buildNoActivityCard(),
                  const SizedBox(height: 24),

                  _buildNoActivityDateTimeCard(),
                  const SizedBox(height: 24),

                  _buildLockedMetricsSection(),
                  const SizedBox(height: 24),

                  _buildLockedRatingSection(),
                ],
              ],
            ),
          ),

          // Pinned Bottom Action Area
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomActionArea(),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // WIDGETS: ACTIVITY SELECTED STATE
  // ==========================================
  Widget _buildSelectedActivityCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(8),
        border: _hairlineBorder,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: _forestGreen,
                    shape: BoxShape.circle,
                  ),
                  child: UlvenikIcon.fromMaterial(_activityIcon, color: _offWhite, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UText(
                        _activityName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      UText(
                        _category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _showActivityPickerSheet,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: UText(
                'Change',
                style: TextStyle(
                  color: _mint,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDateTimeCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(8),
        border: _hairlineBorder,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Date Row
                InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            UlvenikIcon(UlvenikIcons.calendar,
                                color: _outline, size: 18),
                            SizedBox(width: 8),
                            UText(
                              'Date',
                              style: TextStyle(
                                  color: _stoneGrey, fontSize: 14),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            UText(
                              _formattedDate,
                              style: TextStyle(
                                  color: _offWhite, fontSize: 14),
                            ),
                            const SizedBox(width: 4),
                            const UlvenikIcon(UlvenikIcons.details,
                                color: _outline, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(color: AppColors.cardBorder, height: 1),

                // Start Time Row
                InkWell(
                  onTap: _pickStartTime,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            UlvenikIcon(UlvenikIcons.trainingTime, color: _outline, size: 18),
                            SizedBox(width: 8),
                            UText(
                              'Start Time',
                              style: TextStyle(
                                  color: _stoneGrey, fontSize: 14),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            UText(
                              _formatTimeOfDay(_startTime),
                              style: TextStyle(
                                  color: _offWhite, fontSize: 14),
                            ),
                            const SizedBox(width: 4),
                            const UlvenikIcon(UlvenikIcons.details,
                                color: _outline, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(color: AppColors.cardBorder, height: 1),

                // End Time Row
                InkWell(
                  onTap: _pickEndTime,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.update, color: _outline, size: 18),
                            SizedBox(width: 8),
                            UText(
                              'End Time',
                              style: TextStyle(
                                  color: _stoneGrey, fontSize: 14),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            UText(
                              _formatTimeOfDay(_endTime),
                              style: TextStyle(
                                  color: _offWhite, fontSize: 14),
                            ),
                            const SizedBox(width: 4),
                            const UlvenikIcon(UlvenikIcons.details,
                                color: _outline, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Duration Sub-Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            decoration: BoxDecoration(
              color: _surfaceHigh,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
              border: Border(top: _hairlineSide),
            ),
            child: UText(
              'SESSION DURATION: $_durationMinutes min',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionMetricsGrid() {
    // Pair custom metrics in rows of 2
    final List<List<Map<String, String>>> metricRows = [];
    for (int i = 0; i < _recordedCustomMetrics.length; i += 2) {
      if (i + 1 < _recordedCustomMetrics.length) {
        metricRows.add(
            [_recordedCustomMetrics[i], _recordedCustomMetrics[i + 1]]);
      } else {
        metricRows.add([_recordedCustomMetrics[i]]);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            UText(
              'METRICS',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            UText(
              'Activity Custom Metrics',
              style: TextStyle(
                color: _mint,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int r = 0; r < metricRows.length; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  label: metricRows[r][0]['name']!,
                  value: metricRows[r][0]['value']!,
                  unit: metricRows[r][0]['unit']!,
                  onTap: () {
                    _showCustomMetricAdjuster(
                      metricRows[r][0]['name']!,
                      metricRows[r][0]['unit']!,
                      metricRows[r][0]['value']!,
                      (val) => setState(() => metricRows[r][0]['value'] = val),
                    );
                  },
                ),
              ),
              if (metricRows[r].length > 1) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMetricTile(
                    label: metricRows[r][1]['name']!,
                    value: metricRows[r][1]['value']!,
                    unit: metricRows[r][1]['unit']!,
                    onTap: () {
                      _showCustomMetricAdjuster(
                        metricRows[r][1]['name']!,
                        metricRows[r][1]['unit']!,
                        metricRows[r][1]['value']!,
                        (val) =>
                            setState(() => metricRows[r][1]['value'] = val),
                      );
                    },
                  ),
                ),
              ] else ...[
                const SizedBox(width: 8),
                const Expanded(child: SizedBox.shrink()),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildIntensityCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(8),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'Intensity',
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _surfaceHigh,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Row(
              children: ['Low', 'Med', 'High'].map((opt) {
                final isSelected = _intensity == opt;
                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _intensity = opt),
                    borderRadius: BorderRadius.circular(9999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? _forestGreen : Colors.transparent,
                        borderRadius: BorderRadius.circular(9999),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: _forestGreen.withValues(alpha: 0.35),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                )
                              ]
                            : null,
                      ),
                      child: Center(
                        child: UText(
                          opt,
                          style: TextStyle(
                            color: isSelected ? _offWhite : _stoneGrey,
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String unit,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _carbon,
          borderRadius: BorderRadius.circular(8),
          border: _hairlineBorder,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UText(
              label,
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: UText(
                      value,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                UText(
                  unit,
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingCard() {
    return SessionRatingField(
      value: SessionRating.fromScore(_rating),
      onChanged: (r) => setState(() => _rating = r?.score ?? 0),
    );
  }

  Widget _buildNotesCard() {
    final count = _notesController.text.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(8),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  UlvenikIcon(UlvenikIcons.edit, size: 16, color: _stoneGrey),
                  SizedBox(width: 6),
                  UText(
                    'Notes',
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              UText(
                '$count/5000',
                style: TextStyle(color: _stoneGrey, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            maxLines: 4,
            maxLength: 5000,
            style: TextStyle(color: _offWhite, fontSize: 14),
            decoration: InputDecoration(
              counterText: '',
              hintText: AppStrings.tr('Add details about performance, mood, or conditions...'),
              hintStyle: TextStyle(
                color: _outlineVariant,
                fontSize: 14,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _attachedMedia.add({
          'url': picked.path,
          'localPath': picked.path,
          'isVideo': false,
          'source': source == ImageSource.camera ? 'Camera' : 'Library',
          'caption': picked.name,
        });
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.show(
        context,
        message: source == ImageSource.camera
            ? 'Photo captured and attached to session'
            : 'Photo selected from library and attached',
        type: SnackbarType.success,
      );
    } catch (_) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        message: 'Unable to open photo picker on this device',
        type: SnackbarType.error,
      );
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickVideo(source: source);
      if (picked == null || !mounted) return;
      setState(() {
        _attachedMedia.add({
          'url': picked.path,
          'localPath': picked.path,
          'isVideo': true,
          'source': source == ImageSource.camera ? 'Camera' : 'Library',
          'caption': picked.name,
        });
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.show(
        context,
        message: source == ImageSource.camera
            ? 'Video recorded and attached to session'
            : 'Video selected from library and attached',
        type: SnackbarType.success,
      );
    } catch (_) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        message: 'Unable to open video picker on this device',
        type: SnackbarType.error,
      );
    }
  }

  void _showAddPhotoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      UText(
                        'Add Photo',
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.camera_alt_outlined, color: _mint),
                  title: UText('Capture with Camera',
                      style: TextStyle(
                          color: _offWhite, fontWeight: FontWeight.w600)),
                  subtitle: UText('Take a photo using device camera',
                      style: TextStyle(color: _stoneGrey, fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: _sage),
                  title: UText('Choose from Library',
                      style: TextStyle(
                          color: _offWhite, fontWeight: FontWeight.w600)),
                  subtitle: UText('Select existing photo from device library',
                      style: TextStyle(color: _stoneGrey, fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddVideoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      UText(
                        'Add Video',
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.videocam_outlined, color: _mint),
                  title: UText('Record with Camera',
                      style: TextStyle(
                          color: _offWhite, fontWeight: FontWeight.w600)),
                  subtitle: UText('Record video clip using device camera',
                      style: TextStyle(color: _stoneGrey, fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickVideo(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.video_library_outlined, color: _sage),
                  title: UText('Choose from Library',
                      style: TextStyle(
                          color: _offWhite, fontWeight: FontWeight.w600)),
                  subtitle: UText('Select existing video from device library',
                      style: TextStyle(color: _stoneGrey, fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickVideo(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMediaSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          'MEDIA',
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _showAddPhotoSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _carbon,
                  foregroundColor: _mint,
                  elevation: 0,
                  side: _hairlineSide,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.add_photo_alternate, size: 18),
                label: const UText('Add Photo',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _showAddVideoSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _carbon,
                  foregroundColor: _mint,
                  elevation: 0,
                  side: _hairlineSide,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.video_call, size: 18),
                label: const UText('Add Video',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3 Media Thumbnails Grid
        Row(
          children: List.generate(3, (index) {
            final hasAttachment = index < _attachedMedia.length;
            final isVid = hasAttachment && _attachedMedia[index]['isVideo'] == true;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 2 ? 8.0 : 0.0),
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: hasAttachment
                          ? _forestGreen.withValues(alpha: 0.2)
                          : _surfaceHigh,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: hasAttachment
                            ? _mint.withValues(alpha: 0.4)
                            : AppColors.cardBorder,
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: Stack(
                      children: [
                        if (hasAttachment &&
                            !isVid &&
                            _attachedMedia[index]['localPath'] != null)
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image.file(
                                File(_attachedMedia[index]['localPath'] as String),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Center(
                                  child: UlvenikIcon.fromMaterial(
                                    Icons.image,
                                    color: _mint,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          Center(
                            child: UlvenikIcon.fromMaterial(
                              hasAttachment
                                  ? (isVid
                                      ? Icons.play_circle_outline
                                      : Icons.image)
                                  : Icons.image,
                              color: hasAttachment ? _mint : _outlineVariant,
                              size: 26,
                            ),
                          ),
                        if (hasAttachment)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _attachedMedia.removeAt(index);
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.close,
                                    size: 14, color: _offWhite),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  // ==========================================
  // WIDGETS: NO ACTIVITY SELECTED STATE
  // ==========================================
  Widget _buildNoActivityCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          'ACTIVITY',
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _showActivityPickerSheet,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _carbon,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _forestGreen.withValues(alpha: 0.6),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                // Dashed Circle with + icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _mint.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: UlvenikIcon(UlvenikIcons.add, color: _mint, size: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UText(
                        'Select an Activity',
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2),
                      UText(
                        'Required to save the session.',
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    UText(
                      'Browse',
                      style: TextStyle(
                        color: _mint,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 4),
                    UlvenikIcon(UlvenikIcons.details, color: _mint, size: 16),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoActivityDateTimeCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          'DATE & TIME',
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(8),
            border: _hairlineBorder,
          ),
          child: Column(
            children: [
              // Row 1: Today
              InkWell(
                onTap: _pickDate,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      UlvenikIcon(UlvenikIcons.calendar, color: _outline, size: 18),
                      SizedBox(width: 12),
                      UText(
                        'Today',
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(color: AppColors.cardBorder, height: 18),

              // Row 2: 08:00 | 45 min
              InkWell(
                onTap: _pickStartTime,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          UlvenikIcon(UlvenikIcons.trainingTime, color: _outline, size: 18),
                          SizedBox(width: 12),
                          UText(
                            '08:00',
                            style: TextStyle(
                              color: _offWhite,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      UText(
                        '45 min',
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLockedMetricsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            UText(
              'METRICS',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            UText(
              'Select activity to unlock',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: _carbon.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(8),
            border: _hairlineBorder,
          ),
          child: Column(
            children: [
              Icon(Icons.tune, color: _outlineVariant, size: 28),
              SizedBox(height: 10),
              UText(
                'Custom Metrics Locked',
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              UText(
                'Select an activity above to load and record its custom metrics (e.g. Load, Distance, Speed).',
                textAlign: TextAlign.center,
                style: TextStyle(color: _stoneGrey, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLockedRatingSection() {
    return const SessionRatingField(value: null, label: 'Session rating');
  }

  // ==========================================
  // PINNED BOTTOM ACTION AREA
  // ==========================================
  Widget _buildBottomActionArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(top: _hairlineSide),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hasActivity) ...[
            UText(
              'Draft saved automatically',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saveSession,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forestGreen,
                  foregroundColor: _offWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 4,
                  shadowColor: _forestGreen.withValues(alpha: 0.35),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    UlvenikIcon(UlvenikIcons.save, size: 20),
                    SizedBox(width: 8),
                    UText(
                      'Save Session',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Spacer(),
                    UlvenikIcon(UlvenikIcons.details, size: 20),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Disabled Save Session button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).clearSnackBars();
                  AppSnackbar.show(
                    context,
                    message: 'Please select an activity first to save this session',
                    type: SnackbarType.warning,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forestGreen.withValues(alpha: 0.35),
                  foregroundColor: _offWhite.withValues(alpha: 0.4),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const UText(
                  'Save Session',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
