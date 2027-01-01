import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/persist.dart';
import '../services/session_pdf.dart';
import '../services/weather.dart';
import '../data/app_settings.dart';
import '../data/media_store.dart';
import '../data/sample_data.dart';
import '../widgets/action_menu.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/session_items_picker.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import 'media_links.dart';
import 'media_viewer_screen.dart';
import 'session_templates_new.dart';
import 'training_screen.dart';
import '../l10n/app_strings.dart';

// ─── Local mutable working models for live session editing ───────────────────

class _EditableExercise {
  String id;
  String name;
  int repetitions;
  String? notes;
  bool isCustom;

  _EditableExercise({
    required this.id,
    required this.name,
    this.repetitions = 1,
    this.notes,
    this.isCustom = false,
  });

  factory _EditableExercise.fromEntry(RecordedExerciseEntry entry) {
    return _EditableExercise(
      id: entry.id,
      name: entry.name,
      repetitions: entry.repetitions,
      notes: entry.notes,
      isCustom: entry.isCustom,
    );
  }

  RecordedExerciseEntry toEntry() {
    return RecordedExerciseEntry(
      id: id,
      name: name.trim(),
      repetitions: repetitions < 1 ? 1 : repetitions,
      notes: notes,
      isCustom: isCustom,
    );
  }
}

class _EditableSkill {
  String id;
  String skillName;
  bool isCustom;
  bool open;
  final List<_EditableExercise> exercises;

  _EditableSkill({
    required this.id,
    required this.skillName,
    this.isCustom = false,
    this.open = true,
    List<_EditableExercise>? exercises,
  }) : exercises = exercises ?? [];

  factory _EditableSkill.fromEntry(RecordedSkillEntry entry) {
    return _EditableSkill(
      id: entry.id,
      skillName: entry.skillName,
      isCustom: entry.isCustom,
      open: true,
      exercises: entry.exercises.map(_EditableExercise.fromEntry).toList(),
    );
  }

  RecordedSkillEntry toEntry() {
    return RecordedSkillEntry(
      id: id,
      skillName: skillName.trim(),
      isCustom: isCustom,
      exercises: exercises.map((e) => e.toEntry()).toList(),
    );
  }
}

// ─── Screen ───────────────────────────────────────────────────────────────────

class TrainingSessionScreen extends StatefulWidget {
  final TrainingSession session;
  final bool isNewSession;

  const TrainingSessionScreen({
    super.key,
    required this.session,
    this.isNewSession = false,
  });

  @override
  State<TrainingSessionScreen> createState() => _TrainingSessionScreenState();
}

class _TrainingSessionScreenState extends State<TrainingSessionScreen> {
  /// Header image precedence (Bottom Nav Training p5): first linked skill
  /// with an image → the dog's profile photo → no banner. Skills have no
  /// images in this build, so the dog photo is used when one exists.
  ImageProvider? get _headerImage {
    final dogs = SampleData.dogs.where((d) => d.name == widget.session.dogName);
    return dogs.isEmpty ? null : dogs.first.photoProvider;
  }

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  // Only places and purposes the user has typed in themselves.
  List<String> _savedLocations = [];
  List<String> _savedPurposes = [];
  bool _started = false;
  bool _notesSaved = false;

  late TrainingSession _savedSnapshot;
  late SessionStatus _status;
  late bool _isEditing;
  late String _title;
  late DateTime _date;
  late TimeOfDay _start;
  TimeOfDay? _finish;
  int? _recordedDurationMinutes;
  int? _recordedDurationSeconds;
  int? _targetDurationMinutes;
  String _plan = '';
  late String _location;
  String _weather = '';
  String _weatherProblem = '';
  bool _loadingWeather = false;
  int _weatherRequest = 0;
  DateTime? _startedAt;
  DateTime? _pausedAt;
  int _pausedSeconds = 0;
  Timer? _ticker;
  late String _purpose;
  late final TextEditingController _notes;
  bool _mediaExpanded = false;

  late List<_EditableSkill> _skills;
  late List<String> _equipment;
  late List<String> _rewards;
  late List<String> _sessionTags;

  bool get _isDraft => _status == SessionStatus.draft;
  bool get _inEditorMode => _isDraft || _isEditing;

  @override
  void initState() {
    super.initState();
    final latest =
        TrainingSessionStore.findById(widget.session.id) ?? widget.session;
    _savedSnapshot = latest;
    _notes = TextEditingController();
    _loadFromSession(latest);
    _isEditing = latest.status == SessionStatus.draft;
    _started = latest.startedAt != null ||
        latest.finishTime != null ||
        (!widget.isNewSession && latest.savedAt == null);
    _startedAt = latest.startedAt;
    _pausedAt = latest.pausedAt;
    _pausedSeconds = latest.pausedSeconds;
    _tick();
    _loadChoices();
    if (_isDraft && _weather.isEmpty) _refreshWeather();
  }

  Future<void> _loadChoices() async {
    final places = await Persist.read('store.customLocations');
    final purposes = await Persist.read('store.customPurposes');
    if (!mounted) return;
    setState(() {
      if (places is List) _savedLocations = [for (final v in places) '$v'];
      if (purposes is List) _savedPurposes = [for (final v in purposes) '$v'];
    });
  }

  /// Stamps the real start time; nothing is recorded before this.
  void _startSession() {
    setState(() {
      _started = true;
      _date = DateTime.now();
      _start = TimeOfDay.now();
      _startedAt = DateTime.now();
      _pausedAt = null;
      _pausedSeconds = 0;
    });
    _persistToStore(overrideStatus: SessionStatus.draft);
    _tick();
    _refreshWeather();
  }

  // ── Timer ────────────────────────────────────────────────────────────────

  Duration get _elapsed => _startedAt == null
      ? Duration.zero
      : (_pausedAt ?? DateTime.now()).difference(_startedAt!) -
          Duration(seconds: _pausedSeconds);

  void _tick() {
    _ticker?.cancel();
    if (_startedAt == null || _pausedAt != null || !_isDraft) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _togglePause() {
    setState(() {
      if (_pausedAt == null) {
        _pausedAt = DateTime.now();
        final activeSec = _elapsed.inSeconds;
        if (activeSec > 0) {
          _recordedDurationSeconds = activeSec;
          _recordedDurationMinutes = (activeSec / 60).round().clamp(1, 100000);
        }
      } else {
        _pausedSeconds += DateTime.now().difference(_pausedAt!).inSeconds;
        _pausedAt = null;
      }
    });
    _persistToStore(overrideStatus: SessionStatus.draft);
    _tick();
  }

  Widget _buildTimer() {
    final e = _elapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    return _card(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(children: [
        Icon(Icons.timer_outlined, size: 20, color: AppColors.primaryForestGreen),
        const SizedBox(width: 10),
        Expanded(
          child: UText(
              '${two(e.inHours)}:${two(e.inMinutes % 60)}:${two(e.inSeconds % 60)}',
              style: _ts(22, AppColors.primaryTextOffWhite, FontWeight.w700)),
        ),
        TextButton.icon(
          onPressed: _togglePause,
          icon: Icon(_pausedAt == null ? Icons.pause : Icons.play_arrow,
              color: AppColors.accentMint),
          label: UText(_pausedAt == null ? 'Pause' : 'Resume',
              style: _ts(14, AppColors.accentMint, FontWeight.w600)),
        ),
      ]),
    );
  }

  // ── Weather ──────────────────────────────────────────────────────────────

  Future<void> _refreshWeather() async {
    final request = ++_weatherRequest;
    final when = DateTime(
        _date.year, _date.month, _date.day, _start.hour, _start.minute);
    _loadingWeather = true;
    if (mounted) setState(() {});
    final result = await Weather.here(when);
    if (!mounted || request != _weatherRequest) return;
    setState(() {
      _loadingWeather = false;
      _weatherProblem = result.problem;
      if (result.text != null) _weather = result.text!;
    });
    if (result.text != null && _isDraft && _started) _persistToStore();
  }

  String get _weatherLabel {
    if (_weather.isNotEmpty) return _weather;
    if (_loadingWeather) return 'Getting weather…';
    return _weatherProblem.isEmpty
        ? 'Tap to get weather'
        : '$_weatherProblem\nTap to retry';
  }

  /// The recorded moment changed, so the captured weather no longer applies.
  void _weatherMoved() {
    setState(() {
      _weather = '';
      _weatherProblem = '';
    });
    if (_isDraft) _refreshWeather();
  }

  void _loadFromSession(TrainingSession s) {
    _status = s.status;
    _title = s.title;
    _date = s.date;
    _start = s.startTime;
    _finish = s.finishTime;
    _recordedDurationMinutes = s.recordedDurationMinutes;
    _recordedDurationSeconds = s.recordedDurationSeconds;
    _targetDurationMinutes = s.targetDurationMinutes;
    _plan = s.plan;
    _location = s.location;
    _weather = s.weather;
    _purpose = s.purpose;
    _notes.text = s.notes;
    _skills = s.recordedSkills.map(_EditableSkill.fromEntry).toList();
    _equipment = List<String>.from(s.equipment);
    _rewards = List<String>.from(s.rewards);
    _sessionTags = List<String>.from(s.sessionTags);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _notes.dispose();
    super.dispose();
  }

  // ── Live Computed Session Snapshot ────────────────────────────────────────

  String _fmtTime(TimeOfDay t) {
    final m = t.minute.toString().padLeft(2, '0');
    if (AppSettings.instance.clock24) {
      return '${t.hour.toString().padLeft(2, '0')}:$m';
    }
    return '${t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod}:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  String _fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _buildDateLabel(SessionStatus status) {
    if (status == SessionStatus.draft) {
      return '${_date.day} ${_shortMonths[_date.month - 1]} · Incomplete';
    }
    return '${_date.day} ${_shortMonths[_date.month - 1]} · ${_fmtTime(_start)}';
  }

  TrainingSession _buildUpdatedSession({SessionStatus? overrideStatus}) {
    final targetStatus = overrideStatus ?? _status;
    return _savedSnapshot.copyWith(
      title: _title.trim().isEmpty ? _savedSnapshot.title : _title.trim(),
      date: _date,
      dateLabel: _buildDateLabel(targetStatus),
      startTime: _start,
      finishTime: _finish,
      clearFinishTime: _finish == null,
      recordedDurationMinutes: _recordedDurationMinutes,
      recordedDurationSeconds: _recordedDurationSeconds ??
          ((_isDraft && _startedAt != null && _elapsed.inSeconds > 0)
              ? _elapsed.inSeconds
              : null),
      clearRecordedDuration: _recordedDurationMinutes == null &&
          _recordedDurationSeconds == null &&
          (!_isDraft || _startedAt == null || _elapsed.inSeconds <= 0),
      targetDurationMinutes: _targetDurationMinutes,
      plan: _plan,
      status: targetStatus,
      recordedSkills: _skills.map((s) => s.toEntry()).toList(),
      location: _location,
      weather: _weather,
      startedAt: _startedAt,
      pausedAt: _pausedAt,
      clearPausedAt: _pausedAt == null,
      pausedSeconds: _pausedSeconds,
      savedAt: DateTime.now(),
      purpose: _purpose,
      notes: _notes.text.trim(),
      equipment: List<String>.from(_equipment),
      rewards: List<String>.from(_rewards),
      sessionTags: List<String>.from(_sessionTags),
    );
  }

  void _persistToStore({SessionStatus? overrideStatus}) {
    final updated = _buildUpdatedSession(overrideStatus: overrideStatus);
    _savedSnapshot = updated;
    TrainingSessionStore.upsertSession(updated);
  }

  String get _durationDisplay {
    final preview = _buildUpdatedSession();
    return preview.duration ?? 'Not recorded yet';
  }

  void _toast(String msg, SnackbarType type) =>
      AppSnackbar.show(context, message: msg, type: type);

  ThemeData get _pickerTheme {
    final base = AppSettings.instance.isDark ? ThemeData.dark() : ThemeData.light();
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primaryForestGreen,
        onPrimary: AppColors.onForestGreen,
        surface: AppColors.cardsCarbon,
        onSurface: AppColors.primaryTextOffWhite,
        primaryContainer: AppColors.primaryForestGreen,
        onPrimaryContainer: AppColors.onForestGreen,
        secondary: AppColors.primaryForestGreen,
        onSecondary: AppColors.onForestGreen,
        secondaryContainer: AppColors.primaryForestGreen,
        onSecondaryContainer: AppColors.onForestGreen,
        tertiary: AppColors.primaryForestGreen,
        onTertiary: AppColors.onForestGreen,
        tertiaryContainer: AppColors.primaryForestGreen,
        onTertiaryContainer: AppColors.onForestGreen,
      ),
    );
  }

  TextStyle _ts(double size, Color color,
          [FontWeight w = FontWeight.w400, double? height]) =>
      TextStyle(fontSize: size, color: color, fontWeight: w, height: height);

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      // English calendars follow the saved week start (day-first for Monday).
      locale: Localizations.localeOf(context).languageCode == 'en'
          ? Locale('en', AppSettings.instance.weekStart == 'Sunday' ? 'US' : 'GB')
          : null,
      builder: (c, child) => Theme(data: _pickerTheme, child: child!),
    );
    if (d != null) {
      setState(() => _date = d);
      _weatherMoved();
      if (_isDraft && _started) _persistToStore();
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final t = await pickTime24(context, isStart ? _start : (_finish ?? _start));
    if (t == null) return;
    setState(() {
      if (isStart) {
        _start = t;
        _started = true;
      } else {
        _finish = t;
      }
      if (_finish != null) {
        var diff = (_finish!.hour * 60 + _finish!.minute) -
            (_start.hour * 60 + _start.minute);
        if (diff < 0) diff += 24 * 60;
        if (diff > 0) {
          _recordedDurationMinutes = diff;
          _recordedDurationSeconds = diff * 60;
        }
      }
    });
    if (isStart) _weatherMoved();
    if (_isDraft && _started) _persistToStore();
  }

  Future<void> _editDurationMinutes() async {
    final currentSecs = _buildUpdatedSession().durationSecondsTotal ?? 0;
    final hCtrl = TextEditingController(
        text: currentSecs >= 3600 ? '${currentSecs ~/ 3600}' : '');
    final mCtrl = TextEditingController(
        text: currentSecs > 0 ? '${(currentSecs % 3600) ~/ 60}' : '');
    final sCtrl = TextEditingController(
        text: currentSecs > 0 ? '${currentSecs % 60}' : '');
    String? errorMsg;
    final resultSecs = await showDialog<int>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDlgState) => Dialog(
          backgroundColor: AppColors.cardsCarbon,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UText('Recorded Duration',
                    style: _ts(18, AppColors.primaryTextOffWhite, FontWeight.w600)),
                const SizedBox(height: 6),
                UText(
                  'Enter the exact duration using hours, minutes, and seconds.',
                  style: _ts(13, AppColors.secondaryTextStoneGrey, FontWeight.w400, 1.4),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final entry in [
                      (hCtrl, 'hr'),
                      (mCtrl, 'min'),
                      (sCtrl, 'sec'),
                    ]) ...[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: AppColors.backgroundObsidian,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: TextField(
                            controller: entry.$1,
                            keyboardType: TextInputType.number,
                            style: _ts(15, AppColors.primaryTextOffWhite),
                            cursorColor: AppColors.primaryForestGreen,
                            decoration: InputDecoration(
                              hintText: '0',
                              suffixText: entry.$2,
                              suffixStyle: _ts(12, AppColors.secondaryTextStoneGrey),
                              hintStyle: _ts(15, AppColors.secondaryTextStoneGrey),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ),
                      if (entry.$2 != 'sec') const SizedBox(width: 8),
                    ],
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  UText(errorMsg!,
                      style: _ts(12, const Color(0xFFD08080), FontWeight.w500)),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: UText('Cancel',
                          style: _ts(14, AppColors.secondaryTextStoneGrey,
                              FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        final h = hCtrl.text.trim().isEmpty
                            ? 0
                            : int.tryParse(hCtrl.text.trim());
                        final m = mCtrl.text.trim().isEmpty
                            ? 0
                            : int.tryParse(mCtrl.text.trim());
                        final s = sCtrl.text.trim().isEmpty
                            ? 0
                            : int.tryParse(sCtrl.text.trim());
                        if (h == null || m == null || s == null || h < 0 || m < 0 || s < 0 || m >= 60 || s >= 60) {
                          setDlgState(() => errorMsg = 'Enter whole numbers (0–59 for min/sec).');
                          return;
                        }
                        final total = h * 3600 + m * 60 + s;
                        if (total <= 0) {
                          setDlgState(() => errorMsg = 'Duration must be greater than 0 seconds.');
                          return;
                        }
                        Navigator.pop(c, total);
                      },
                      child: UText('Save',
                          style: _ts(
                              14, AppColors.primaryForestGreen, FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (resultSecs != null && resultSecs > 0) {
      final mins = (resultSecs / 60).round().clamp(1, 100000);
      setState(() {
        _recordedDurationSeconds = resultSecs;
        _recordedDurationMinutes = mins;
        final totalEndMinutes = (_start.hour * 60 + _start.minute + mins) % (24 * 60);
        _finish = TimeOfDay(
          hour: totalEndMinutes ~/ 60,
          minute: totalEndMinutes % 60,
        );
      });
      if (_isDraft && _started) _persistToStore();
    }
  }

  Future<String?> _pickOption(
      String title, List<String> options, String current,
      {bool allowCustom = false, List<String>? saveTo, String? storeKey}) async {
    final merged = {...options, if (current.isNotEmpty) current}.toList();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sheetHandle(),
              UText(title,
                  style:
                      _ts(18, AppColors.primaryTextOffWhite, FontWeight.w600)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ...merged.map((o) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: UText(o,
                              style: _ts(15, AppColors.primaryTextOffWhite)),
                          trailing: o == current
                              ? Icon(Icons.check,
                                  color: AppColors.primaryForestGreen)
                              : null,
                          onTap: () => Navigator.pop(c, o),
                        )),
                    if (current.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.clear, color: Color(0xFFD08080)),
                        title: UText('Clear $title',
                            style: _ts(15, const Color(0xFFD08080), FontWeight.w600)),
                        onTap: () => Navigator.pop(c, ''),
                      ),
                    if (allowCustom)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.add_circle_outline,
                            color: AppColors.accentMint),
                        title: UText('Add $title',
                            style: _ts(
                                15, AppColors.accentMint, FontWeight.w600)),
                        onTap: () => Navigator.pop(c, '__custom__'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == '__custom__' && mounted) {
      final custom = await _promptText('Custom $title', 'Enter $title name...');
      if (custom != null && custom.trim().isNotEmpty) {
        final trimmed = custom.trim();
        if (saveTo != null && storeKey != null && !saveTo.contains(trimmed)) {
          saveTo.add(trimmed);
          await Persist.write(storeKey, saveTo);
        }
        return trimmed;
      }
      return null;
    }
    return choice;
  }

  Widget _sheetHandle() => Center(
        child: Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
              color: AppColors.cardBorder, borderRadius: BorderRadius.circular(2)),
        ),
      );

  Future<String?> _promptText(String title, String hint, [String initial = '']) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: AppColors.cardsCarbon,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.cardBorder)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(title,
                  style:
                      _ts(18, AppColors.primaryTextOffWhite, FontWeight.w600)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.backgroundObsidian,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: TextField(
                  controller: ctrl,
                  autofocus: true,
                  style: _ts(15, AppColors.primaryTextOffWhite),
                  cursorColor: AppColors.primaryForestGreen,
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: _ts(15, AppColors.secondaryTextStoneGrey),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onSubmitted: (v) => Navigator.pop(c, v.trim()),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: UText('Cancel',
                        style: _ts(14, AppColors.secondaryTextStoneGrey,
                            FontWeight.w600)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(c, ctrl.text.trim()),
                    child: UText('Save',
                        style: _ts(14, AppColors.primaryForestGreen,
                            FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Add / Create Custom Skill Sheet ───────────────────────────────────────

  Future<void> _showAddSkillSheet() async {
    final customCtrl = TextEditingController();
    final selectedName = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final catalog = TrainingSessionStore.catalogForDog(widget.session.dogName);
          final query = customCtrl.text.trim().toLowerCase();
          final filteredCatalog = query.isEmpty
              ? catalog
              : catalog
                  .where((e) => e.skillName.toLowerCase().contains(query))
                  .toList();
          final exactCatalogMatch = catalog.any(
            (e) =>
                normalizeTrainingKey(e.skillName) ==
                normalizeTrainingKey(customCtrl.text),
          );

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(c).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHandle(),
                    UText(
                      'Add Skill to Session',
                      style: _ts(
                          18, AppColors.primaryTextOffWhite, FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    UText(
                      'Select one of your skills or enter a custom skill name. Each distinct skill is counted once per session.',
                      style: _ts(13, AppColors.secondaryTextStoneGrey,
                          FontWeight.w400, 1.4),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundObsidian,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          UlvenikIcon(UlvenikIcons.skills,
                              size: 18,
                              color: AppColors.secondaryTextStoneGrey),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: customCtrl,
                              onChanged: (_) => setSheet(() {}),
                              style: _ts(14, AppColors.primaryTextOffWhite),
                              cursorColor: AppColors.primaryForestGreen,
                              decoration: InputDecoration(
                                hintText:
                                    AppStrings.tr('Search or create custom skill'),
                                hintStyle:
                                    _ts(13, AppColors.secondaryTextStoneGrey),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onSubmitted: (v) {
                                if (v.trim().isNotEmpty) {
                                  Navigator.pop(c, v.trim());
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (customCtrl.text.trim().isNotEmpty &&
                        !exactCatalogMatch) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: _primaryBtn(
                          'Create Custom Skill "${customCtrl.text.trim()}"',
                          Icons.add_circle_outline,
                          () => Navigator.pop(c, customCtrl.text.trim()),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _label('YOUR SKILLS'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: filteredCatalog.map((entry) {
                        final alreadyInSession = _skills.any(
                          (s) =>
                              normalizeTrainingKey(s.skillName) ==
                              normalizeTrainingKey(entry.skillName),
                        );
                        return GestureDetector(
                          onTap: () => Navigator.pop(c, entry.skillName),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: alreadyInSession
                                  ? AppColors.primaryForestGreen
                                      .withValues(alpha: 0.22)
                                  : AppColors.backgroundObsidian,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: alreadyInSession
                                    ? AppColors.primaryForestGreen
                                    : AppColors.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (alreadyInSession) ...[
                                  Icon(Icons.check,
                                      size: 14,
                                      color: AppColors.primaryForestGreen),
                                  const SizedBox(width: 5),
                                ],
                                UText(
                                  entry.skillName,
                                  style: _ts(
                                    13,
                                    alreadyInSession
                                        ? AppColors.primaryTextOffWhite
                                        : AppColors.secondaryTextStoneGrey,
                                    FontWeight.w500,
                                  ),
                                ),
                                if (entry.isCustom) ...[
                                  const SizedBox(width: 6),
                                  UText(
                                    'CUSTOM',
                                    style: _ts(
                                        9,
                                        AppColors.primaryForestGreen,
                                        FontWeight.w700),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (selectedName == null || selectedName.trim().isEmpty) return;
    final cleanName = selectedName.trim();
    final key = normalizeTrainingKey(cleanName);

    final existingIdx = _skills.indexWhere(
      (s) => normalizeTrainingKey(s.skillName) == key,
    );
    if (existingIdx >= 0) {
      setState(() => _skills[existingIdx].open = true);
      _toast(
        '"${_skills[existingIdx].skillName}" is already recorded in this session (counted once)',
        SnackbarType.info,
      );
      return;
    }

    final isCustom = TrainingSessionStore.isCustomSkill(cleanName);
    if (isCustom) {
      TrainingSessionStore.registerCustomSkill(cleanName, dogName: widget.session.dogName);
    }

    setState(() {
      _skills.add(
        _EditableSkill(
          id: 'sk_${DateTime.now().microsecondsSinceEpoch}',
          skillName: cleanName,
          isCustom: isCustom,
          open: true,
        ),
      );
    });
    if (_isDraft && _started) _persistToStore();
  }

  // ── Add / Create Custom Exercise (with Separate Repetitions) Sheet ────────

  Future<void> _showAddExerciseSheet(_EditableSkill skill) async {
    final nameCtrl = TextEditingController();
    int reps = 1;

    final result = await showModalBottomSheet<(String, int)>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final suggestions =
              TrainingSessionStore.exercisesForSkill(skill.skillName, dogName: widget.session.dogName);
          final canAdd = nameCtrl.text.trim().isNotEmpty;

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(c).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHandle(),
                    UText(
                      'Add Exercise · ${skill.skillName}',
                      style: _ts(
                          18, AppColors.primaryTextOffWhite, FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    UText(
                      'Select an exercise or enter a custom one. Repetitions are recorded separately and do not increase the distinct exercise count.',
                      style: _ts(13, AppColors.secondaryTextStoneGrey,
                          FontWeight.w400, 1.4),
                    ),
                    if (suggestions.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _label('YOUR EXERCISES'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: suggestions.map((exName) {
                          final selected = normalizeTrainingKey(nameCtrl.text) ==
                              normalizeTrainingKey(exName);
                          return GestureDetector(
                            onTap: () => setSheet(() => nameCtrl.text = exName),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primaryForestGreen
                                        .withValues(alpha: 0.25)
                                    : AppColors.backgroundObsidian,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primaryForestGreen
                                      : AppColors.cardBorder,
                                ),
                              ),
                              child: UText(
                                exName,
                                style: _ts(
                                  13,
                                  selected
                                      ? AppColors.primaryTextOffWhite
                                      : AppColors.secondaryTextStoneGrey,
                                  FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _label('EXERCISE NAME'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundObsidian,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: TextField(
                        controller: nameCtrl,
                        onChanged: (_) => setSheet(() {}),
                        style: _ts(14, AppColors.primaryTextOffWhite),
                        cursorColor: AppColors.primaryForestGreen,
                        decoration: InputDecoration(
                          hintText:
                              AppStrings.tr('Search or create custom exercise'),
                          hintStyle:
                              _ts(13, AppColors.secondaryTextStoneGrey),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundObsidian,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                UText(
                                  'Repetitions',
                                  style: _ts(14, AppColors.primaryTextOffWhite,
                                      FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                UText(
                                  'Recorded separately from exercise count',
                                  style: _ts(
                                      11, AppColors.secondaryTextStoneGrey),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: AppStrings.tr('Decrease repetitions'),
                            onPressed: reps > 1
                                ? () => setSheet(() => reps--)
                                : null,
                            icon: Icon(Icons.remove_circle_outline,
                              color: reps > 1
                                  ? AppColors.primaryTextOffWhite
                                  : AppColors.cardBorder,
                              size: 22,
                            ),
                          ),
                          SizedBox(
                            width: 36,
                            child: UText(
                              '$reps',
                              textAlign: TextAlign.center,
                              style: _ts(16, AppColors.primaryTextOffWhite,
                                  FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            tooltip: AppStrings.tr('Increase repetitions'),
                            onPressed: () => setSheet(() => reps++),
                            icon: UlvenikIcon(UlvenikIcons.add,
                              color: AppColors.primaryForestGreen,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: canAdd
                            ? () =>
                                Navigator.pop(c, (nameCtrl.text.trim(), reps))
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryForestGreen,
                          disabledBackgroundColor: AppColors.primaryForestGreen
                              .withValues(alpha: 0.3),
                          foregroundColor: AppColors.onForestGreen,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        child: UText(
                          'Add Exercise',
                          style: _ts(14, AppColors.primaryTextOffWhite,
                              FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (result == null) return;
    final exName = result.$1.trim();
    final addedReps = result.$2;
    if (exName.isEmpty) return;

    final exKey = normalizeTrainingKey(exName);

    // Check if this exercise was already recorded anywhere in this session
    for (final sk in _skills) {
      final existingIdx = sk.exercises.indexWhere(
        (e) => normalizeTrainingKey(e.name) == exKey,
      );
      if (existingIdx >= 0) {
        setState(() {
          sk.exercises[existingIdx].repetitions += addedReps;
          sk.open = true;
        });
        if (_isDraft && _started) _persistToStore();
        _toast(
          'Added $addedReps ${addedReps == 1 ? 'rep' : 'reps'} to "${sk.exercises[existingIdx].name}" (distinct exercise count unchanged)',
          SnackbarType.info,
        );
        return;
      }
    }

    final catalogExercises =
        TrainingSessionStore.exercisesForSkill(skill.skillName, dogName: widget.session.dogName);
    final isKnownInCatalog = catalogExercises.any(
      (e) => normalizeTrainingKey(e) == exKey,
    );
    final isCustomEx = !isKnownInCatalog;
    if (isCustomEx) {
      TrainingSessionStore.registerCustomExercise(skill.skillName, exName, dogName: widget.session.dogName);
    }

    setState(() {
      skill.exercises.add(
        _EditableExercise(
          id: 'ex_${DateTime.now().microsecondsSinceEpoch}',
          name: exName,
          repetitions: addedReps,
          isCustom: isCustomEx,
        ),
      );
      skill.open = true;
    });
    if (_isDraft && _started) _persistToStore();
  }


  void _saveDraft() {
    _persistToStore(overrideStatus: SessionStatus.draft);
    _toast('Draft saved', SnackbarType.success);
  }

  void _completeSession() {
    _ticker?.cancel();
    if (_startedAt != null && _recordedDurationSeconds == null && _recordedDurationMinutes == null) {
      final secs = _elapsed.inSeconds.clamp(1, 864000);
      final minutes = (secs / 60).round().clamp(1, 100000);
      _finish ??= TimeOfDay.now();
      _recordedDurationSeconds = secs;
      _recordedDurationMinutes = minutes;
    } else if (_finish == null && _recordedDurationMinutes == null && _recordedDurationSeconds == null) {
      final now = TimeOfDay.now();
      final minutes = (now.hour * 60 + now.minute - _start.hour * 60 - _start.minute) % (24 * 60);
      if (minutes > 0) {
        _finish = now;
        _recordedDurationMinutes = minutes;
        _recordedDurationSeconds = minutes * 60;
      }
    }
    setState(() {
      _status = SessionStatus.completed;
      _isEditing = false;
    });
    _persistToStore(overrideStatus: SessionStatus.completed);
    for (final tag in _sessionTags) {
      if (tag.startsWith('tpl:')) {
        TemplateStore.instance.markTrainingUsed(tag.substring(4));
      }
    }
    _toast('Session completed', SnackbarType.success);
  }

  void _saveCompletedEdits() {
    setState(() => _isEditing = false);
    _persistToStore(overrideStatus: SessionStatus.completed);
    _toast('Session updated', SnackbarType.success);
  }

  void _cancelCompletedEdits() {
    setState(() {
      _loadFromSession(_savedSnapshot);
      _isEditing = false;
    });
  }

  void _enterEditMode() {
    setState(() => _isEditing = true);
  }

  Future<void> _confirmDelete() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sheetHandle(),
              UText('Delete this session?',
                  style:
                      _ts(18, AppColors.primaryTextOffWhite, FontWeight.w600)),
              const SizedBox(height: 8),
              UText(
                  'This will permanently remove "$_title" and all recorded skills, exercises, notes, and media. This action cannot be undone.',
                  style: _ts(14, AppColors.secondaryTextStoneGrey,
                      FontWeight.w400, 1.4)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: _filledBtn(
                    'Permanently Delete Session',
                    AppColors.errorDestructive,
                    () => Navigator.pop(c, true)),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child:
                    _outlineBtn('Cancel', null, () => Navigator.pop(c, false)),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      TrainingSessionStore.deleteSession(_savedSnapshot.id);
      _toast('Session deleted', SnackbarType.error);
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _shareSession() async {
    // Shared as text: there is no public web link to open yet.
    try {
      await SharePlus.instance.share(ShareParams(
          text: sessionText(_savedSnapshot), subject: _savedSnapshot.title));
    } catch (_) {
      if (mounted) _toast('Couldn’t open sharing', SnackbarType.error);
    }
  }

  Future<void> _exportPdf() async {
    _toast('Preparing PDF…', SnackbarType.info);
    try {
      final bytes = await buildSessionPdf(_savedSnapshot);
      if (!mounted) return;
      final safe = _savedSnapshot.title
          .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
          .trim();
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SessionPdfScreen(
              bytes: bytes, fileName: '${safe.isEmpty ? 'Session' : safe}.pdf')));
    } catch (_) {
      if (mounted) _toast('Couldn’t export PDF. Try again.', SnackbarType.error);
    }
  }

  void _showMore() {
    // Approved menu (Bottom Nav Training p7): Share Session, Export as PDF,
    // Delete Session, in that order. Duplicate Session removed.
    final items = <(IconData, String, VoidCallback)>[
      if (!_isDraft) (Icons.ios_share_outlined, 'Share Session', _shareSession),
      if (!_isDraft) (Icons.picture_as_pdf_outlined, 'Export as PDF', _exportPdf),
      (Icons.delete_outline, _isDraft ? 'Delete Draft' : 'Delete Session', _confirmDelete),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _sheetHandle(),
              ...items.map((i) {
                final destructive = i.$2.startsWith('Delete');
                final color = destructive
                    ? const Color(0xFFD08080)
                    : AppColors.primaryTextOffWhite;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: UlvenikIcon.fromMaterial(i.$1, color: color),
                  title: UText(i.$2, style: _ts(15, color)),
                  onTap: () {
                    Navigator.pop(c);
                    i.$3();
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final topSafe = MediaQuery.of(context).padding.top;
    // Shallow banner so the title and Edit Session stay easy to reach.
    final heroH = _headerImage == null ? topSafe + 60 : 170 + topSafe * 0.5;
    final preview = _buildUpdatedSession();

    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      // The strip keeps scrolled content from showing through the status bar.
      body: Stack(children: [
        SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            _buildHero(heroH, topSafe),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: _inEditorMode
                        ? KeyedSubtree(
                            key: const ValueKey('editor'),
                            child: _buildEditor(preview),
                          )
                        : KeyedSubtree(
                            key: const ValueKey('completed'),
                            child: _buildCompleted(preview),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topSafe,
          child: IgnorePointer(
            child: ColoredBox(
              color: AppColors.backgroundObsidian.withValues(alpha: _headerImage == null ? 1 : 0.75),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildHero(double height, double topSafe) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_headerImage != null)
            Image(
              image: _headerImage!,
              fit: BoxFit.cover,
              errorBuilder: (c, e, s) => ColoredBox(color: AppColors.backgroundObsidian),
            ),
          if (_headerImage != null)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  AppColors.backgroundObsidian,
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Positioned(
            top: topSafe + 10,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _circleBtn(Icons.chevron_left, () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context, rootNavigator: true).maybePop();
                  }
                }),
                _circleBtn(Icons.more_vert, _showMore),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: AppColors.cardsCarbon.withValues(alpha: 0.85),
      shape: CircleBorder(side: BorderSide(color: AppColors.cardBorder)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: UlvenikIcon.fromMaterial(icon, color: AppColors.primaryTextOffWhite, size: 22),
        ),
      ),
    );
  }

  // ── Shared header with live auto-calculated summary ───────────────────────

  Widget _buildHeader(TrainingSession preview) {
    final badge = _isDraft
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                  color: AppColors.primaryForestGreen.withValues(alpha: 0.7)),
            ),
            child: UText('DRAFT',
                style: _ts(11, AppColors.primaryForestGreen, FontWeight.w700)
                    .copyWith(letterSpacing: 0.6)),
          )
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primaryForestGreen,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: UText(_isEditing ? 'EDITING' : 'COMPLETED',
                style: _ts(11, const Color(0xFFAAE9D0), FontWeight.w700)
                    .copyWith(letterSpacing: 0.6)),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: preview.dogColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryForestGreen),
              ),
              child: Center(
                child: UText(preview.dogInitial,
                    style: _ts(16, preview.dogColor, FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: UText(preview.dogName,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(16, AppColors.primaryTextOffWhite, FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            badge,
          ],
        ),
        const SizedBox(height: 14),
        UText(_title,
            style: _ts(28, AppColors.primaryTextOffWhite, FontWeight.w700, 1.2)),
        const SizedBox(height: 6),
        Row(
          children: [
            UlvenikIcon(UlvenikIcons.calendar,
                size: 14, color: AppColors.secondaryTextStoneGrey),
            const SizedBox(width: 6),
            Flexible(
              child: UText(
                  '${_fmtDate(_date)}${_started ? ' · ${_fmtTime(_start)}${_finish == null ? '' : '–${_fmtTime(_finish!)}'}' : ''}',
                  style: _ts(14, AppColors.secondaryTextStoneGrey)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Auto-calculated session statistics strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _headerStatItem(
                Icons.schedule_outlined,
                preview.duration ?? 'No duration yet',
              ),
              _headerStatItem(
                Icons.layers_outlined,
                preview.formattedSkillCount,
              ),
              _headerStatItem(
                Icons.repeat,
                preview.formattedExerciseCount,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerStatItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        UlvenikIcon.fromMaterial(icon, size: 15, color: AppColors.primaryForestGreen),
        const SizedBox(width: 5),
        UText(
          text,
          style: _ts(13, AppColors.primaryTextOffWhite, FontWeight.w600),
        ),
      ],
    );
  }

  // ── Draft / Editor state ──────────────────────────────────────────────────

  Widget _buildEditor(TrainingSession preview) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(preview),
        const SizedBox(height: 20),
        if (_isDraft) ...[
          if (_startedAt != null) ...[
            _buildTimer(),
            const SizedBox(height: 10),
          ],
          if (_started)
            _primaryBtn(
                'Complete Session', Icons.check_circle_outline, _completeSession)
          else ...[
            _primaryBtn('Start Session', Icons.play_arrow_rounded, _startSession),
            // A duration typed by hand needs no timer.
            if (_recordedDurationMinutes != null) ...[
              const SizedBox(height: 10),
              _outlineBtn('Complete Session', Icons.check_circle_outline,
                  _completeSession),
            ],
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _outlineBtn('Record Video', Icons.videocam_outlined,
                  () => _capture(video: true)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _outlineBtn('Take Photo', Icons.photo_camera_outlined,
                  () => _capture(video: false)),
            ),
          ]),
          const SizedBox(height: 10),
          _outlineBtn('Save Draft', Icons.save_outlined, _saveDraft),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _primaryBtn(
                    'Save Changes', Icons.check_circle_outline, _saveCompletedEdits),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _outlineBtn('Cancel', null, _cancelCompletedEdits),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        _card(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _detailRow(Icons.edit_outlined, 'Title', _title,
                  chevron: true, onTap: () async {
                final v = await _promptText('Session Title', 'Title', _title);
                if (v != null && v.isNotEmpty) {
                  setState(() => _title = v);
                  if (_isDraft && _started) _persistToStore();
                }
              }),
              _detailRow(Icons.calendar_today_outlined, 'Date', _fmtDate(_date),
                  chevron: true, onTap: _pickDate),
              _detailRow(Icons.schedule, 'Start Time', _started ? _fmtTime(_start) : 'Not started',
                  chevron: true, onTap: () => _pickTime(isStart: true)),
              _detailRow(
                  Icons.update,
                  'Finish Time',
                  _finish == null ? 'Not set' : _fmtTime(_finish!),
                  chevron: true,
                  onTap: () => _pickTime(isStart: false)),
              _detailRow(Icons.timer_outlined, 'Duration', _durationDisplay,
                  chevron: true, onTap: _editDurationMinutes),
              if (_targetDurationMinutes != null)
                _detailRow(Icons.timelapse_outlined, 'Target Duration', '$_targetDurationMinutes min'),
              _detailRow(Icons.place_outlined, 'Location', _location.isEmpty ? 'Not set' : _location,
                  chevron: true, onTap: () async {
                final v = await _pickOption(
                  'Location',
                  _savedLocations,
                  _location,
                  allowCustom: true,
                  saveTo: _savedLocations,
                  storeKey: 'store.customLocations',
                );
                if (v != null) {
                  setState(() => _location = v);
                  if (_isDraft && _started) _persistToStore();
                }
              }),
              _detailRow(Icons.cloud_outlined, 'Weather', _weatherLabel,
                  chevron: true, onTap: _refreshWeather),
              _detailRow(Icons.flag_outlined, 'Purpose', _purpose.isEmpty ? 'Not set' : _purpose,
                  chevron: true, last: true, onTap: () async {
                final v = await _pickOption('Purpose', _savedPurposes, _purpose,
                    allowCustom: true,
                    saveTo: _savedPurposes,
                    storeKey: 'store.customPurposes');
                if (v != null) {
                  setState(() => _purpose = v);
                  if (_isDraft && _started) _persistToStore();
                }
              }),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (_plan.trim().isNotEmpty) ...[
          _label('SESSION PLAN'),
          const SizedBox(height: 8),
          _card(
            child: UText(
              _plan,
              style: _ts(14, AppColors.primaryTextOffWhite, FontWeight.w400, 1.45),
            ),
          ),
          const SizedBox(height: 24),
        ],
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              _label('SKILLS & EXERCISES'),
              UText(
                '${preview.formattedSkillCount} · ${preview.formattedExerciseCount}',
                style: _ts(12, AppColors.primaryForestGreen, FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_skills.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _card(
              child: UText(
                'No skills recorded yet. Add a skill and its exercises below — Ulvenik automatically calculates distinct skills and exercises for you.',
                style: _ts(
                    13, AppColors.secondaryTextStoneGrey, FontWeight.w400, 1.45),
              ),
            ),
          ),
        ..._skills.map(_buildEditableSkillCard),
        _dashedButton('Add Skill', Icons.add, _showAddSkillSheet),
        const SizedBox(height: 24),
        // Optional, session-wide; identical behaviour in S&C recording.
        SessionItemsField(
          kind: SessionItemKind.rewards,
          selected: _rewards,
          onChanged: (v) {
            setState(() => _rewards = v);
            if (_isDraft && _started) _persistToStore();
          },
        ),
        const SizedBox(height: 10),
        SessionItemsField(
          kind: SessionItemKind.equipment,
          selected: _equipment,
          onChanged: (v) {
            setState(() => _equipment = v);
            if (_isDraft && _started) _persistToStore();
          },
        ),
        const SizedBox(height: 24),
        _label('SESSION NOTES'),
        const SizedBox(height: 8),
        _card(
          child: TextField(
            controller: _notes,
            maxLines: null,
            minLines: 3,
            onChanged: (_) {
              if (_isDraft) {
                _persistToStore();
                if (!_notesSaved) setState(() => _notesSaved = true);
              }
            },
            cursorColor: AppColors.primaryForestGreen,
            style:
                _ts(14, AppColors.primaryTextOffWhite, FontWeight.w400, 1.5),
            decoration: InputDecoration(
              hintText: AppStrings.tr('Add notes about this session...'),
              hintStyle: _ts(14, AppColors.secondaryTextStoneGrey),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        if (_notesSaved) ...[
          const SizedBox(height: 6),
          UText('Notes saved', style: _ts(12, AppColors.secondaryTextStoneGrey)),
        ],
        const SizedBox(height: 24),
        _buildMedia(),
      ],
    );
  }

  Widget _buildEditableSkillCard(_EditableSkill skill) {
    final distinctEx = skill.toEntry().distinctExerciseCount;
    final exLabel =
        '$distinctEx ${distinctEx == 1 ? 'Exercise' : 'Exercises'}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => skill.open = !skill.open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.skills,
                        color: AppColors.primaryForestGreen, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: UText(
                                  skill.skillName,
                                  overflow: TextOverflow.ellipsis,
                                  style: _ts(17, AppColors.primaryTextOffWhite,
                                      FontWeight.w600),
                                ),
                              ),
                              if (skill.isCustom) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryForestGreen
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: UText(
                                    'CUSTOM',
                                    style: _ts(
                                        9,
                                        AppColors.primaryForestGreen,
                                        FontWeight.w700),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          UText(
                            exLabel,
                            style: _ts(12, AppColors.secondaryTextStoneGrey),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.tr('Edit Skill'),
                      icon: Icon(Icons.edit_outlined,
                          size: 19, color: AppColors.secondaryTextStoneGrey),
                      onPressed: () => _renameSkill(skill),
                    ),
                    IconButton(
                      tooltip: AppStrings.tr('Remove Skill'),
                      icon: Icon(Icons.delete_outline,
                          size: 19, color: AppColors.secondaryTextStoneGrey),
                      onPressed: () {
                        setState(() => _skills.remove(skill));
                        if (_isDraft && _started) _persistToStore();
                      },
                    ),
                    AnimatedRotation(
                      turns: skill.open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(Icons.expand_more,
                          color: AppColors.secondaryTextStoneGrey),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: skill.open
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...skill.exercises.map(
                            (ex) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.only(
                                  left: 12, top: 8, bottom: 8, right: 4),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundObsidian,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        UText(
                                          ex.name,
                                          style: _ts(
                                              14,
                                              AppColors.primaryTextOffWhite,
                                              FontWeight.w500),
                                        ),
                                        if (ex.isCustom)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: UText(
                                              'Custom exercise',
                                              style: _ts(
                                                  11,
                                                  AppColors.primaryForestGreen,
                                                  FontWeight.w500),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: AppStrings.tr('Edit Exercise'),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.edit_outlined,
                                        size: 17,
                                        color:
                                            AppColors.secondaryTextStoneGrey),
                                    onPressed: () => _renameExercise(skill, ex),
                                  ),
                                  // Separate repetitions stepper
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardsCarbon,
                                      borderRadius: BorderRadius.circular(8),
                                      border:
                                          Border.all(color: AppColors.cardBorder),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: ex.repetitions > 1
                                              ? () {
                                                  setState(
                                                      () => ex.repetitions--);
                                                  if (_isDraft &&
                                                      _started) {
                                                    _persistToStore();
                                                  }
                                                }
                                              : null,
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Icon(Icons.remove,
                                              size: 14,
                                              color: ex.repetitions > 1
                                                  ? AppColors
                                                      .secondaryTextStoneGrey
                                                  : AppColors.cardBorder,
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6),
                                          child: UText(
                                            '${ex.repetitions} ${ex.repetitions == 1 ? 'rep' : 'reps'}',
                                            style: _ts(
                                                12,
                                                AppColors.primaryTextOffWhite,
                                                FontWeight.w600),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () {
                                            setState(() => ex.repetitions++);
                                            if (_isDraft &&
                                                _started) {
                                              _persistToStore();
                                            }
                                          },
                                          child: Padding(
                                            padding: EdgeInsets.all(4),
                                            child: UlvenikIcon(UlvenikIcons.add,
                                              size: 14,
                                              color:
                                                  AppColors.primaryForestGreen,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: AppStrings.tr('Remove Exercise'),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.close,
                                        size: 18,
                                        color:
                                            AppColors.secondaryTextStoneGrey),
                                    onPressed: () {
                                      setState(() => skill.exercises.remove(ex));
                                      if (_isDraft && _started) {
                                        _persistToStore();
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _dashedButton(
                            'Add Exercise',
                            Icons.add,
                            () => _showAddExerciseSheet(skill),
                            compact: true,
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  // ── Completed state ───────────────────────────────────────────────────────

  Widget _buildCompleted(TrainingSession preview) {
    final hasNotes = _notes.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(preview),
        const SizedBox(height: 20),
        // One Edit Session entry point; the ⋮ menu holds the other actions.
        SizedBox(
          width: double.infinity,
          child: _primaryBtn('Edit Session', Icons.edit, _enterEditMode),
        ),
        const SizedBox(height: 20),
        _card(
          child: Column(
            children: [
              _metaRow('Dog', preview.dogName, first: true),
              _metaRow('Location', _location.isEmpty ? 'Not set' : _location),
              _metaRow('Weather', _weather.isEmpty ? 'Not recorded' : _weather),
              _metaRow('Purpose', _purpose.isEmpty ? 'Not set' : _purpose),
              if (_targetDurationMinutes != null)
                _metaRow('Target Duration', '$_targetDurationMinutes min'),
              _metaRow(
                'Recorded Duration',
                preview.duration ?? 'Not recorded',
                valueColor: AppColors.primaryForestGreen,
                last: true,
              ),
            ],
          ),
        ),
        if (_plan.trim().isNotEmpty) ...[
          const SizedBox(height: 24),
          _label('SESSION PLAN'),
          const SizedBox(height: 8),
          _card(
            child: UText(
              _plan,
              style: _ts(14, AppColors.primaryTextOffWhite, FontWeight.w400, 1.45),
            ),
          ),
        ],
        const SizedBox(height: 24),
        if (_plan.trim().isNotEmpty) ...[
          _label('SESSION PLAN'),
          const SizedBox(height: 8),
          _card(
            child: UText(
              _plan,
              style: _ts(14, AppColors.primaryTextOffWhite, FontWeight.w400, 1.45),
            ),
          ),
          const SizedBox(height: 24),
        ],
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              _label('SKILLS & EXERCISES'),
              UText(
                '${preview.formattedSkillCount} · ${preview.formattedExerciseCount}',
                style: _ts(12, AppColors.primaryForestGreen, FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_skills.isEmpty)
          _card(
            child: UText(
              'No skills recorded in this session.',
              style: _ts(13, AppColors.secondaryTextStoneGrey),
            ),
          )
        else
          ..._skills.map(_buildCompletedSkillCard),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label('SESSION NOTES'),
            if (!hasNotes)
              GestureDetector(
                onTap: _enterEditMode,
                child: UText('Add Note',
                    style: _ts(
                        13, AppColors.primaryForestGreen, FontWeight.w600)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _card(
          child: UText(
            hasNotes ? _notes.text.trim() : 'No notes added',
            style: _ts(
              14,
              hasNotes
                  ? AppColors.primaryTextOffWhite
                  : AppColors.secondaryTextStoneGrey,
              FontWeight.w400,
              1.55,
            ),
          ),
        ),
        const SizedBox(height: 24),
        _buildMedia(),
        // Rewards / Equipment: read-only here; change them with Edit Session.
        if (_rewards.isNotEmpty) ...[
          const SizedBox(height: 24),
          _usedCard(SessionItemKind.rewards, _rewards),
        ],
        if (_equipment.isNotEmpty) ...[
          const SizedBox(height: 12),
          _usedCard(SessionItemKind.equipment, _equipment),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _usedCard(SessionItemKind kind, List<String> items) {
    return SizedBox(
      width: double.infinity,
      child: _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            UlvenikIcon(kind.icon, size: 18, color: AppColors.secondarySage),
            const SizedBox(width: 8),
            _label(kind.usedTitle.toUpperCase()),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in items)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.backgroundObsidian,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: UText(i, style: _ts(12.5, AppColors.primaryTextOffWhite)),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _buildCompletedSkillCard(_EditableSkill skill) {
    final entry = skill.toEntry();
    final distinctEx = entry.distinctExerciseCount;
    final exCountChip =
        '$distinctEx ${distinctEx == 1 ? 'Exercise' : 'Exercises'}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => skill.open = !skill.open),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.skills,
                        color: AppColors.primaryForestGreen, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: UText(skill.skillName,
                          style: _ts(18, AppColors.primaryTextOffWhite,
                              FontWeight.w600)),
                    ),
                    _miniTag(exCountChip),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: skill.open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(Icons.expand_more,
                          color: AppColors.secondaryTextStoneGrey),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: skill.open
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            children: skill.exercises
                                .map(
                                  (ex) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryForestGreen,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: UText(
                                            ex.name,
                                            style: _ts(
                                                14,
                                                AppColors.primaryTextOffWhite),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _miniTag(
                                          '${ex.repetitions} ${ex.repetitions == 1 ? 'rep' : 'reps'}',
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _renameSkill(_EditableSkill skill) async {
    final name = (await _promptText('Edit Skill (renames it in all sessions)',
            'Skill name', skill.skillName))
        ?.trim();
    if (name == null || name.isEmpty || name == skill.skillName) return;
    if (_skills.any((s) =>
        s != skill &&
        normalizeTrainingKey(s.skillName) == normalizeTrainingKey(name))) {
      _toast('"$name" is already in this session', SnackbarType.info);
      return;
    }
    final old = skill.skillName;
    setState(() => skill.skillName = name);
    TrainingSessionStore.renameSkill(old, name);
    if (_isDraft && _started) _persistToStore();
  }

  Future<void> _renameExercise(
      _EditableSkill skill, _EditableExercise ex) async {
    final name = (await _promptText('Edit Exercise (renames it in all sessions)',
            'Exercise name', ex.name))
        ?.trim();
    if (name == null || name.isEmpty || name == ex.name) return;
    if (skill.exercises.any((e) =>
        e != ex && normalizeTrainingKey(e.name) == normalizeTrainingKey(name))) {
      _toast('"$name" is already in this skill', SnackbarType.info);
      return;
    }
    final old = ex.name;
    setState(() => ex.name = name);
    TrainingSessionStore.renameExercise(skill.skillName, old, name);
    if (_isDraft && _started) _persistToStore();
  }

  /// Camera and gallery files start in a cache the phone may clear.
  Future<MediaFile> _keep(String path, String original) async {
    final name = readableMediaName(original, DateTime.now());
    var kept = path;
    var size = 0;
    try {
      if (!kIsWeb) {
        final dir = await getApplicationDocumentsDirectory();
        kept = (await File(path)
                .copy('${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$name'))
            .path;
      }
      size = await XFile(kept).length();
    } catch (_) {
      kept = path;
    }
    return MediaFile(name, kept, size);
  }

  void _link(List<MediaFile> files) {
    if (files.isEmpty || !mounted) return;
    // A draft must exist for the file to stay attached to it.
    if (_isDraft) _persistToStore();
    MediaStore.instance.attach(
      widget.session.dogName,
      files,
      MediaLinks.training(_buildUpdatedSession()),
      mediaDate: _date,
    );
  }

  Future<void> _capture({required bool video}) async {
    // Saved first: Android may close the app while the camera is open.
    if (_isDraft) _persistToStore();
    try {
      final picker = ImagePicker();
      final f = video
          ? await picker.pickVideo(source: ImageSource.camera)
          : await picker.pickImage(source: ImageSource.camera);
      if (f != null) _link([await _keep(f.path, f.name)]);
    } catch (_) {
      if (mounted) _toast('Camera isn’t available', SnackbarType.error);
    }
  }

  Future<void> _attachSessionMedia() async {
    Widget option(BuildContext c, IconData icon, String label, String value) =>
        ListTile(
          leading: Icon(icon, color: AppColors.primaryTextOffWhite),
          title: UText(label, style: _ts(15, AppColors.primaryTextOffWhite)),
          onTap: () => Navigator.pop(c, value),
        );
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          option(c, Icons.photo_library_outlined, 'Photos & Videos', 'gallery'),
          option(c, Icons.description_outlined, 'Files', 'files'),
          option(c, Icons.close, 'Cancel', 'cancel'),
        ]),
      ),
    );
    if (!mounted) return;
    try {
      if (choice == 'gallery') {
        final picked = await ImagePicker().pickMultipleMedia();
        _link([for (final f in picked) await _keep(f.path, f.name)]);
      } else if (choice == 'files') {
        _link(await pickMediaFiles());
      }
    } catch (_) {
      if (mounted) _toast('Couldn’t add that file', SnackbarType.error);
    }
  }

  Widget _buildMedia() {
    final linkKey = 'training:${widget.session.id}';
    return ListenableBuilder(
      listenable: MediaStore.instance,
      builder: (context, _) {
        final items = MediaStore.instance
            .items(widget.session.dogName)
            .where((m) => m.links.any((l) => l.key == linkKey))
            .toList();
        final visible = _mediaExpanded ? items : items.take(4).toList();
        final hidden = items.length - 4;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _label('MEDIA'),
                if (_inEditorMode)
                  TextButton.icon(
                    onPressed: _attachSessionMedia,
                    icon: Icon(Icons.add_photo_alternate_outlined,
                        size: 16, color: AppColors.accentMint),
                    label: UText(
                      'Add Media',
                      style: _ts(12.5, AppColors.accentMint, FontWeight.w600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              _card(
                child: InkWell(
                  onTap: _attachSessionMedia,
                  child: Row(
                    children: [
                      Icon(Icons.photo_library_outlined,
                          size: 20, color: AppColors.secondaryTextStoneGrey),
                      const SizedBox(width: 10),
                      Expanded(
                        child: UText(
                          'No media attached yet. Tap to add photos, videos or files to ${widget.session.dogName}\'s Media Library.',
                          style: _ts(13, AppColors.secondaryTextStoneGrey,
                              FontWeight.w400, 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              LayoutBuilder(builder: (context, c) {
                const gap = 8.0;
                final size = (c.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MediaViewerScreen(
                              dogName: widget.session.dogName,
                              items: items,
                              initialIndex: i,
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: size,
                            height: size,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (visible[i].type == MediaType.photo &&
                                    visible[i].path != null)
                                  Image.file(
                                    File(visible[i].path!),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: AppColors.surfaceElevated,
                                      child: Icon(Icons.image_outlined,
                                          color:
                                              AppColors.secondaryTextStoneGrey),
                                    ),
                                  )
                                else
                                  Container(
                                    color: AppColors.surfaceElevated,
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          visible[i].type == MediaType.video
                                              ? Icons.videocam_outlined
                                              : visible[i].type ==
                                                      MediaType.document
                                                  ? Icons.description_outlined
                                                  : Icons.image_outlined,
                                          color: AppColors.accentMint,
                                          size: 26,
                                        ),
                                        const SizedBox(height: 4),
                                        UText(
                                          visible[i].displayTitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: _ts(
                                              10.5,
                                              AppColors
                                                  .secondaryTextStoneGrey),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (_inEditorMode)
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: GestureDetector(
                                      onTap: () => MediaStore.instance
                                          .unlink(visible[i], linkKey),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle),
                                        child: const Icon(Icons.close,
                                            size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                if (visible[i].type == MediaType.video)
                                  Positioned(
                                    right: 6,
                                    bottom: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Icon(Icons.videocam,
                                          size: 12,
                                          color: AppColors.onForestGreen),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (!_mediaExpanded && hidden > 0)
                      GestureDetector(
                        onTap: () => setState(() => _mediaExpanded = true),
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            color: AppColors.cardsCarbon,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Center(
                            child: UText('+$hidden more',
                                style: _ts(13, AppColors.secondaryTextStoneGrey,
                                    FontWeight.w500)),
                          ),
                        ),
                      ),
                  ],
                );
              }),
          ],
        );
      },
    );
  }


  // ── Small building blocks ─────────────────────────────────────────────────

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: child,
    );
  }

  Widget _label(String t) => UText(t,
      style: _ts(11, AppColors.secondaryTextStoneGrey, FontWeight.w700)
          .copyWith(letterSpacing: 0.8));

  Widget _miniTag(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.backgroundObsidian,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: UText(t, style: _ts(11, AppColors.secondaryTextStoneGrey)),
      );

  Widget _detailRow(IconData icon, String label, String value,
      {VoidCallback? onTap, bool chevron = false, bool last = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.vertical(
        top: label == 'Title' ? const Radius.circular(16) : Radius.zero,
        bottom: last ? const Radius.circular(16) : Radius.zero,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          border: last
              ? null
              : Border(bottom: BorderSide(color: AppColors.cardBorder)),
        ),
        child: Row(
          children: [
            UlvenikIcon.fromMaterial(icon, size: 20, color: AppColors.secondaryTextStoneGrey),
            const SizedBox(width: 12),
            UText(label, style: _ts(14, AppColors.secondaryTextStoneGrey)),
            const SizedBox(width: 12),
            Expanded(
              child: UText(value,
                  textAlign: TextAlign.right,
                  maxLines: label == 'Weather' ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(
                      14, AppColors.primaryTextOffWhite, FontWeight.w500)),
            ),
            if (chevron) ...[
              const SizedBox(width: 4),
              UlvenikIcon(UlvenikIcons.details,
                  size: 18, color: AppColors.secondaryTextStoneGrey),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metaRow(String label, String value,
      {Color? valueColor, bool first = false, bool last = false}) {
    return Container(
      padding: EdgeInsets.only(top: first ? 0 : 12, bottom: last ? 0 : 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Row(
        children: [
          UText(label,
              style: _ts(
                  13, AppColors.secondaryTextStoneGrey, FontWeight.w500)),
          const SizedBox(width: 16),
          Expanded(
            child: UText(value,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: _ts(14, valueColor ?? AppColors.primaryTextOffWhite,
                    valueColor != null ? FontWeight.w600 : FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _primaryBtn(String label, IconData? icon, VoidCallback onTap) =>
      _filledBtn(label, AppColors.primaryForestGreen, onTap, icon: icon);

  Widget _filledBtn(String label, Color color, VoidCallback onTap,
      {IconData? icon}) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                UlvenikIcon.fromMaterial(icon, size: 18, color: AppColors.onForestGreen),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: UText(label,
                    overflow: TextOverflow.ellipsis,
                    style: _ts(
                        14, AppColors.onForestGreen, FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _outlineBtn(String label, IconData? icon, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                UlvenikIcon.fromMaterial(icon, size: 18, color: AppColors.primaryTextOffWhite),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: UText(label,
                    overflow: TextOverflow.ellipsis,
                    style: _ts(
                        14, AppColors.primaryTextOffWhite, FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dashedButton(String label, IconData icon, VoidCallback onTap,
      {bool compact = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              UlvenikIcon.fromMaterial(icon, size: 18, color: AppColors.secondaryTextStoneGrey),
              const SizedBox(width: 6),
              UText(label,
                  style: _ts(
                      13, AppColors.secondaryTextStoneGrey, FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}
