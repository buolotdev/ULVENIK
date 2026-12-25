import '../data/app_settings.dart';
import '../data/persist.dart';
import '../data/media_store.dart';
import '../widgets/health_ui.dart';
import 'sport_competition_screens.dart';
import 'sc_session_details_screen.dart';
import '../services/plan.dart';
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import '../l10n/app_strings.dart';
import 'health_log_screen.dart' show allHealthConfigs;
import 'training_screen.dart';

enum _CalendarViewTab { month, week, day, year, agenda }

enum _EventCategory { training, health, goal, physio, competition, reminder, sport }

class _CalendarEventItem {
  final String id;
  final DateTime date;
  final String title;
  final String dogName;
  final String timeOrDue;
  final String detailOrLocation;
  final _EventCategory category;
  final bool isPlannedBadge;
  /// Set when the record has its own status (a competition's Cancelled…).
  final String? status;
  final bool isCompleted;

  const _CalendarEventItem({
    required this.id,
    required this.date,
    required this.title,
    required this.dogName,
    required this.timeOrDue,
    required this.detailOrLocation,
    required this.category,
    this.isPlannedBadge = false,
    this.status,
    this.isCompleted = false,
  });

  _CalendarEventItem copyWith({
    bool? isPlannedBadge,
    bool? isCompleted,
    String? timeOrDue,
    String? detailOrLocation,
  }) {
    return _CalendarEventItem(
      id: id,
      date: date,
      title: title,
      dogName: dogName,
      timeOrDue: timeOrDue ?? this.timeOrDue,
      detailOrLocation: detailOrLocation ?? this.detailOrLocation,
      category: category,
      isPlannedBadge: isPlannedBadge ?? this.isPlannedBadge,
      status: status,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class GlobalCalendarScreen extends StatefulWidget {
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;

  const GlobalCalendarScreen({
    super.key,
    bool? hasSportPack,
  }) : _hasSportPack = hasSportPack;

  @override
  State<GlobalCalendarScreen> createState() => _GlobalCalendarScreenState();
}

class _GlobalCalendarScreenState extends State<GlobalCalendarScreen> {
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _innerCard => AppColors.surfaceElevated;
  static Color get _forest => AppColors.primaryForestGreen;
  static Color get _mint => AppColors.accentMint;
  static Color get _sageMint => AppColors.secondarySage;
  static Color get _alpineBlue => AppColors.infoAlpineBlue;
  static Color get _bronze => AppColors.bronzeAccent;
  static Color get _destructive => AppColors.errorDestructive;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static const Color _mutedOutMonth = Color(0xFF47504C);
  static Color get _cardBorder => AppColors.cardBorder;

  static const List<String> _monthNames = [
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

  static const List<String> _weekdayFull = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _shortWeekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final List<String> _extraDogs = [];
  List<String> get _dogs {
    final names = <String>[for (final d in DogsStore.instance.all) d.name];
    for (final extra in _extraDogs) {
      if (!names.any((n) => n.toLowerCase() == extra.toLowerCase())) {
        names.add(extra);
      }
    }
    return names;
  }

  String _selectedDogFilter = 'All Dogs';
  _EventCategory? _selectedCategoryFilter; // null == All Categories
  late _CalendarViewTab _activeTab = switch (AppSettings.instance.defaultCalendarView) {
    'week' => _CalendarViewTab.week,
    'agenda' => _CalendarViewTab.agenda,
    _ => _CalendarViewTab.month,
  };

  bool _searchVisible = false;
  final TextEditingController _searchController = TextEditingController();

  late DateTime _displayedMonth;
  late DateTime _selectedDate;
  final List<_CalendarEventItem> _customEvents = [];
  final Set<String> _hiddenLiveIds = {};
  final Map<String, bool> _completedOverrides = {};
  int _nextEventId = 100;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
    _loadCustomEvents();
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadCustomEvents() async {
    final raw = await Persist.read('calendar_custom_events');
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final id = item['id']?.toString() ?? '';
          final dateStr = item['date']?.toString() ?? '';
          final date = DateTime.tryParse(dateStr);
          if (id.isEmpty || date == null) continue;
          final catIdx = item['category'] is int ? item['category'] as int : 0;
          final cat = _EventCategory.values[catIdx.clamp(0, _EventCategory.values.length - 1)];
          _customEvents.add(_CalendarEventItem(
            id: id,
            date: date,
            title: item['title']?.toString() ?? 'Event',
            dogName: item['dogName']?.toString() ?? '',
            timeOrDue: item['timeOrDue']?.toString() ?? '',
            detailOrLocation: item['detailOrLocation']?.toString() ?? '',
            category: cat,
            isPlannedBadge: item['isPlannedBadge'] == true,
            isCompleted: item['isCompleted'] == true,
          ));
          final n = int.tryParse(id.replaceFirst('ev_', ''));
          if (n != null && n >= _nextEventId) _nextEventId = n + 1;
        }
      }
      if (mounted) setState(() {});
    }
  }

  void _saveCustomEvents() {
    Persist.write(
      'calendar_custom_events',
      [
        for (final e in _customEvents)
          {
            'id': e.id,
            'date': e.date.toIso8601String(),
            'title': e.title,
            'dogName': e.dogName,
            'timeOrDue': e.timeOrDue,
            'detailOrLocation': e.detailOrLocation,
            'category': e.category.index,
            'isPlannedBadge': e.isPlannedBadge,
            'isCompleted': e.isCompleted,
          },
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasAnyCompetition => DogsStore.instance.all.any(
        (d) => SportStore.instance.competitions(d.name).any((c) => !c.archived),
      );

  static String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  List<_CalendarEventItem> get _events {
    final items = <_CalendarEventItem>[];
    final seenIds = <String>{};
    final dogs = DogsStore.instance.all;

    for (final s in TrainingSessionStore.sessionsNotifier.value) {
      if (s.status == SessionStatus.draft) continue;
      final id = 'tr:${s.id}';
      if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
      final done = _completedOverrides[id] ?? (s.status == SessionStatus.completed);
      items.add(
        _CalendarEventItem(
          id: id,
          date: DateTime(s.date.year, s.date.month, s.date.day),
          title: s.title,
          dogName: s.dogName,
          timeOrDue:
              '${s.startTime.hour.toString().padLeft(2, '0')}:${s.startTime.minute.toString().padLeft(2, '0')}',
          detailOrLocation: s.duration ?? s.location,
          category: _EventCategory.training,
          isCompleted: done,
        ),
      );
    }

    for (final dog in dogs) {
      for (final sc in SCStore.instance.sessions(dog.name)) {
        final id = 'sc:${sc.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        final done = _completedOverrides[id] ?? true;
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(sc.at.year, sc.at.month, sc.at.day),
            title: sc.name.isEmpty ? 'S&C Session' : sc.name,
            dogName: dog.name,
            timeOrDue: _hhmm(sc.at),
            detailOrLocation: sc.durationSeconds != null
                ? 'S&C · ${scDurationSeconds(sc.durationSeconds!)}'
                : 'Strength & Conditioning',
            category: _EventCategory.physio,
            isCompleted: done,
          ),
        );
      }

      for (final sp in SportStore.instance.sessions(dog.name)) {
        final id = 'sp:${sp.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        final done = _completedOverrides[id] ?? true;
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(sp.at.year, sp.at.month, sp.at.day),
            title: sp.name.isEmpty ? 'Sport Session' : sp.name,
            dogName: dog.name,
            timeOrDue: _hhmm(sp.at),
            detailOrLocation: sp.durationMinutes != null && sp.durationMinutes! > 0
                ? 'Sport · ${sp.durationMinutes} min'
                : 'Sport Training',
            category: _EventCategory.sport,
            isCompleted: done,
          ),
        );
      }

      for (final c in SportStore.instance.competitions(dog.name)) {
        if (c.archived) continue;
        final id = 'cmp:${c.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        final done = c.status == 'Completed';
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(c.date.year, c.date.month, c.date.day),
            title: c.name,
            dogName: dog.name,
            timeOrDue: c.hasTime ? _hhmm(c.date) : 'Event',
            detailOrLocation: [c.sportName, if (c.location.isNotEmpty) c.location].join(' · '),
            category: _EventCategory.competition,
            isPlannedBadge: !done,
            status: c.status,
            isCompleted: done,
          ),
        );
      }

      for (final r in HealthStore.instance.reminders(dog.name)) {
        final occurrences = <DateTime>[DateTime(r.due.year, r.due.month, r.due.day)];
        if (!r.completed && r.repeat != 'None') {
          var next = occurrences.first;
          for (var step = 0; step < 30; step++) {
            next = switch (r.repeat) {
              'Daily' => next.add(const Duration(days: 1)),
              'Weekly' => next.add(const Duration(days: 7)),
              'Monthly' => DateTime(next.year, next.month + 1, next.day),
              _ => next,
            };
            if (next == occurrences.last) break;
            occurrences.add(next);
          }
        }
        for (var idx = 0; idx < occurrences.length; idx++) {
          final occ = occurrences[idx];
          final id = idx == 0 ? 'rem:${dog.name}:${r.id}' : 'rem:${dog.name}:${r.id}:$idx';
          if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
          items.add(
            _CalendarEventItem(
              id: id,
              date: occ,
              title: r.title,
              dogName: dog.name,
              timeOrDue: r.hasTime ? _hhmm(r.due) : 'Reminder',
              detailOrLocation: r.type.label,
              category: _EventCategory.reminder,
              isPlannedBadge: !r.completed,
              isCompleted: r.completed,
            ),
          );
        }
      }

      for (final log in HealthStore.instance.allLogs(dog.name)) {
        final id = 'hlog:${log.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        final cfg = allHealthConfigs.where((c) => c.area == log.area).firstOrNull;
        final logDateOnly = DateTime(log.date.year, log.date.month, log.date.day);
        final todayOnly = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
        final hasReminder = (log.fields['_reminderId'] ?? '').isNotEmpty;
        final isFutureVet = log.area == 'vet' && logDateOnly.isAfter(todayOnly) && log.fields['Status'] != 'Completed';
        if (isFutureVet && hasReminder) continue;

        final explicitTime = log.fields['Appointment Time'] ?? log.fields['Mating Time'] ?? '';
        final hasExplicitTime = explicitTime.contains(':') || log.date.hour != 0 || log.date.minute != 0;
        final timeLabel = explicitTime.contains(':')
            ? explicitTime
            : (hasExplicitTime ? _hhmm(log.date) : (isFutureVet ? 'Planned' : 'Logged'));
        final done = _completedOverrides[id] ?? !isFutureVet;
        items.add(
          _CalendarEventItem(
            id: id,
            date: logDateOnly,
            title: log.title.isNotEmpty ? log.title : (cfg?.noun ?? 'Health Record'),
            dogName: dog.name,
            timeOrDue: timeLabel,
            detailOrLocation: cfg?.tabTitle ?? log.area,
            category: _EventCategory.health,
            isPlannedBadge: !done,
            isCompleted: done,
          ),
        );
      }

      for (final w in HealthStore.instance.weights(dog.name)) {
        final id = 'wt:${w.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(w.date.year, w.date.month, w.date.day),
            title: 'Weight · ${w.value} ${w.unit}',
            dogName: dog.name,
            timeOrDue: w.time ?? 'Logged',
            detailOrLocation: w.notes.isNotEmpty ? w.notes : 'Weight Check',
            category: _EventCategory.health,
            isCompleted: true,
          ),
        );
      }

      for (final b in HealthStore.instance.bcs(dog.name)) {
        final id = 'bcs:${b.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(b.date.year, b.date.month, b.date.day),
            title: 'Body Condition Score · ${b.score}/9',
            dogName: dog.name,
            timeOrDue: 'Logged',
            detailOrLocation: b.notes.isNotEmpty ? b.notes : 'BCS Check',
            category: _EventCategory.health,
            isCompleted: true,
          ),
        );
      }

      for (final g in GoalsStore.instance.goalsFor(dog.name)) {
        if (g.archived || g.dueDate == null) continue;
        final id = 'goal:${g.id}';
        if (_hiddenLiveIds.contains(id) || !seenIds.add(id)) continue;
        final due = g.dueDate!;
        final done = _completedOverrides[id] ?? (g.status == GoalStatus.completed);
        items.add(
          _CalendarEventItem(
            id: id,
            date: DateTime(due.year, due.month, due.day),
            title: g.title,
            dogName: dog.name,
            timeOrDue: 'Goal Due',
            detailOrLocation: g.category,
            category: _EventCategory.goal,
            isPlannedBadge: !done,
            isCompleted: done,
          ),
        );
      }
    }

    items.addAll(_customEvents);
    items.sort((a, b) {
      final d = a.date.compareTo(b.date);
      if (d != 0) return d;
      return a.timeOrDue.compareTo(b.timeOrDue);
    });
    return items;
  }

  List<_EventCategory> get _availableCategories => _EventCategory.values
      .where(
        (cat) =>
            (cat != _EventCategory.sport || widget.hasSportPack) &&
            (cat != _EventCategory.competition ||
                widget.hasSportPack ||
                _hasAnyCompetition),
      )
      .toList();

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Color _categoryColor(_EventCategory cat) {
    switch (cat) {
      case _EventCategory.training:
        return _forest;
      case _EventCategory.health:
        return _destructive;
      case _EventCategory.goal:
        return _sageMint;
      case _EventCategory.physio:
        return _alpineBlue;
      case _EventCategory.competition:
        return _bronze;
      case _EventCategory.reminder:
        return _mint;
      case _EventCategory.sport:
        return _bronze;
    }
  }

  IconData _categoryIcon(_EventCategory cat) {
    switch (cat) {
      case _EventCategory.training:
        return Icons.fitness_center_rounded;
      case _EventCategory.health:
        return Icons.favorite_border_rounded;
      case _EventCategory.goal:
        return Icons.adjust_rounded;
      case _EventCategory.physio:
        return Icons.waves_rounded;
      case _EventCategory.competition:
        return Icons.military_tech_outlined;
      case _EventCategory.reminder:
        return Icons.notifications_none_rounded;
      case _EventCategory.sport:
        return Icons.sports_outlined;
    }
  }

  String _categoryLabel(_EventCategory cat) {
    switch (cat) {
      case _EventCategory.training:
        return 'Training';
      case _EventCategory.health:
        return 'Health';
      case _EventCategory.goal:
        return 'Goals';
      case _EventCategory.physio:
        return 'Strength & Conditioning (S&C)';
      case _EventCategory.competition:
        return 'Competitions';
      case _EventCategory.reminder:
        return 'Reminders';
      case _EventCategory.sport:
        return 'Sport';
    }
  }

  bool _matchesActiveFilters(_CalendarEventItem item) {
    if (!widget.hasSportPack && item.category == _EventCategory.sport) {
      return false;
    }
    if (!widget.hasSportPack &&
        !_hasAnyCompetition &&
        item.category == _EventCategory.competition) {
      return false;
    }
    if (_selectedDogFilter != 'All Dogs' && item.dogName != _selectedDogFilter) {
      return false;
    }
    if (_selectedCategoryFilter != null &&
        item.category != _selectedCategoryFilter) {
      return false;
    }
    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      final hay =
          '${item.title} ${item.dogName} ${item.detailOrLocation}'.toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }

  List<_CalendarEventItem> _eventsForDate(DateTime date) {
    return _events
        .where((e) => _isSameDay(e.date, date) && _matchesActiveFilters(e))
        .toList();
  }

  List<_CalendarEventItem> get _upcomingEvents {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final cutoff = selectedDay.isAfter(today) ? selectedDay : today;
    final list = _events.where((e) {
      final isFuture = e.date.isAfter(cutoff);
      final dropped = e.isCompleted ||
          e.status == 'Cancelled' ||
          e.status == 'Withdrawn' ||
          e.status == 'Completed';
      return isFuture && !dropped && _matchesActiveFilters(e);
    }).toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list.take(6).toList();
  }

  void _navigatePeriod(int delta) {
    if (_activeTab == _CalendarViewTab.week) {
      setState(() {
        _selectedDate = _selectedDate.add(Duration(days: 7 * delta));
        _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
      });
      return;
    }
    if (_activeTab == _CalendarViewTab.day) {
      setState(() {
        _selectedDate = _selectedDate.add(Duration(days: delta));
        _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
      });
      return;
    }
    if (_activeTab == _CalendarViewTab.year) {
      _changeMonth(delta * 12);
      return;
    }
    _changeMonth(delta);
  }

  String _periodHeaderTitle() {
    if (_activeTab == _CalendarViewTab.day) {
      return _formatSelectedDayHeading(_selectedDate);
    }
    if (_activeTab == _CalendarViewTab.week) {
      final start = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
      final end = start.add(const Duration(days: 6));
      if (start.month == end.month) {
        return '${start.day}–${end.day} ${_shortMonths[start.month - 1]} ${start.year}';
      }
      return '${start.day} ${_shortMonths[start.month - 1]} – ${end.day} ${_shortMonths[end.month - 1]}';
    }
    if (_activeTab == _CalendarViewTab.year) {
      return '${_displayedMonth.year}';
    }
    return _formatMonthYear(_displayedMonth);
  }

  void _changeMonth(int delta) {
    setState(() {
      final nextMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
      final maxDays = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
      _displayedMonth = nextMonth;
      _selectedDate = DateTime(
        nextMonth.year,
        nextMonth.month,
        _selectedDate.day.clamp(1, maxDays),
      );
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _displayedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  String _formatMonthYear(DateTime d) =>
      '${_monthNames[d.month - 1]} ${d.year}';

  String _formatSelectedDayHeading(DateTime d) {
    final wd = _weekdayFull[d.weekday - 1];
    return '$wd, ${d.day} ${_monthNames[d.month - 1]}';
  }

  String _formatUpcomingDate(DateTime d) {
    final wd = _shortWeekdays[d.weekday - 1];
    return '$wd ${d.day} ${_shortMonths[d.month - 1]}';
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSheetHandle(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        UText(
                          'Filter Calendar Events',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: _offWhite,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedDogFilter = 'All Dogs';
                              _selectedCategoryFilter = null;
                            });
                            setModalState(() {});
                          },
                          child: UText(
                            'Reset All',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _mint,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    UText(
                      'CATEGORY',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: _stoneGrey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildSheetCategoryChip(
                          label: 'All Categories',
                          active: _selectedCategoryFilter == null,
                          dotColor: _mint,
                          onTap: () {
                            setState(() => _selectedCategoryFilter = null);
                            setModalState(() {});
                          },
                        ),
                        ..._availableCategories.map((cat) {
                          return _buildSheetCategoryChip(
                            label: _categoryLabel(cat),
                            active: _selectedCategoryFilter == cat,
                            dotColor: _categoryColor(cat),
                            onTap: () {
                              setState(() => _selectedCategoryFilter = cat);
                              setModalState(() {});
                            },
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: _offWhite,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: const UText(
                          'Apply Filters',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14.5,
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
      },
    );
  }

  Widget _buildSheetCategoryChip({
    required String label,
    required bool active,
    required Color dotColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _forest.withValues(alpha: 0.22) : _obsidian,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? _forest : _cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            UText(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? _offWhite : _stoneGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openEventDetailsSheet(_CalendarEventItem item) {
    if (item.id.startsWith('cmp:')) {
      _openCompetitionSheet(item);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        final accent = _categoryColor(item.category);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSheetHandle(),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: UlvenikIcon.fromMaterial(
                        _categoryIcon(item.category),
                        color: accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText(
                            item.title,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: _offWhite,
                            ),
                          ),
                          const SizedBox(height: 3),
                          UText(
                            '${item.dogName} · ${_formatUpcomingDate(item.date)} · ${item.timeOrDue}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              color: _stoneGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.detailOrLocation.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _obsidian,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: UText(
                      'Details: ${item.detailOrLocation}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: _stoneGrey,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (item.id.startsWith('rem:') || item.id.startsWith('ev_')) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _destructive,
                            side: BorderSide(
                              color: _destructive.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              if (item.id.startsWith('rem:')) {
                                final rest = item.id.substring(4);
                                final idx = rest.lastIndexOf(':');
                                if (idx > 0) {
                                  final dName = rest.substring(0, idx);
                                  final rId = rest.substring(idx + 1);
                                  HealthStore.instance.deleteReminder(dName, rId);
                                }
                              } else if (item.id.startsWith('ev_')) {
                                _customEvents.removeWhere((e) => e.id == item.id);
                                _saveCustomEvents();
                              }
                            });
                            Navigator.of(sheetCtx).pop();
                            AppSnackbar.show(
                              context,
                              title: 'Event Removed',
                              message: 'Removed "${item.title}" from calendar.',
                              type: SnackbarType.info,
                            );
                          },
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const UText(
                            'Delete',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _forest,
                            foregroundColor: _offWhite,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            final nextCompleted = !item.isCompleted;
                            setState(() {
                              if (item.id.startsWith('rem:')) {
                                final rest = item.id.substring(4);
                                final idx = rest.lastIndexOf(':');
                                if (idx > 0) {
                                  final dName = rest.substring(0, idx);
                                  final rId = rest.substring(idx + 1);
                                  final existing = HealthStore.instance
                                      .reminders(dName)
                                      .where((r) => r.id == rId)
                                      .firstOrNull;
                                  if (existing != null) {
                                    existing.completed = nextCompleted;
                                    existing.recordVersion += 1;
                                    HealthStore.instance
                                        .saveReminder(dName, existing);
                                  }
                                }
                              } else if (item.id.startsWith('ev_')) {
                                final idx = _customEvents
                                    .indexWhere((e) => e.id == item.id);
                                if (idx != -1) {
                                  _customEvents[idx] = item.copyWith(
                                    isCompleted: nextCompleted,
                                    isPlannedBadge: nextCompleted
                                        ? false
                                        : item.isPlannedBadge,
                                  );
                                  _saveCustomEvents();
                                }
                              }
                            });
                            Navigator.of(sheetCtx).pop();
                            AppSnackbar.show(
                              context,
                              title: item.isCompleted
                                  ? 'Marked Upcoming'
                                  : 'Marked Completed',
                              message: 'Updated status for "${item.title}".',
                              type: SnackbarType.success,
                            );
                          },
                          icon: UlvenikIcon.fromMaterial(
                            item.isCompleted
                                ? Icons.replay_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: UText(
                            item.isCompleted ? 'Mark Upcoming' : 'Complete',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _obsidian,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _cardBorder),
                          ),
                          child: UText(
                            'Logged from ${item.dogName} records (read-only on calendar).',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              color: _stoneGrey,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// A competition's preview acts on the record itself, so the Sport tab,
  /// history and reminders all follow.
  void _openCompetitionSheet(_CalendarEventItem item) {
    final store = SportStore.instance;
    final dog = item.dogName;
    final c = store.competition(dog, item.id.substring(4));
    if (c == null) return;
    final closed = c.status == 'Cancelled' || c.status == 'Withdrawn';
    final line = TextStyle(fontFamily: 'Inter', fontSize: 13, color: _stoneGrey, height: 1.5);

    void open(BuildContext sheetCtx, Widget screen) {
      Navigator.of(sheetCtx).pop();
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => screen));
    }

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildSheetHandle(),
            const SizedBox(height: 16),
            Row(children: [
              Icon(Icons.military_tech_outlined, color: _categoryColor(item.category), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: UText(c.name,
                    style: TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700, color: _offWhite)),
              ),
              if (c.reminder != null && c.isUpcoming)
                Icon(Icons.notifications_active_outlined, color: _stoneGrey, size: 20),
            ]),
            const SizedBox(height: 10),
            UText('$dog · ${competitionWhen(c)}', style: line),
            UText(item.detailOrLocation, style: line),
            UText('Status: ${c.status}', style: line),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => open(sheetCtx, CompetitionDetailsScreen(dogName: dog, competitionId: c.id)),
              child: const UText('View Competition Details'),
            ),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _destructive,
                    side: BorderSide(color: _destructive.withValues(alpha: 0.45)),
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () async {
                    final ok = await confirmDelete(sheetCtx,
                        title: 'Delete competition?', message: competitionDeleteMessage);
                    if (!ok || !sheetCtx.mounted) return;
                    Navigator.of(sheetCtx).pop();
                    MediaStore.instance.unlinkRecord(dog, 'competition:${c.id}');
                    store.deleteCompetition(dog, c.id);
                    if (mounted) {
                      AppSnackbar.show(context, message: 'Competition deleted', type: SnackbarType.success);
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const UText('Delete'),
                ),
              ),
              if (!closed && c.status != 'Completed') ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forest,
                      foregroundColor: _offWhite,
                      elevation: 0,
                      minimumSize: const Size(0, 48),
                    ),
                    // Opens the form with Completed selected; nothing changes until Save.
                    onPressed: () => open(
                        sheetCtx, CompetitionFormScreen(dogName: dog, competition: c, initialStatus: 'Completed')),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: const UText('Complete'),
                  ),
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }

  void _openAddEventSheet({_EventCategory initialCategory = _EventCategory.training}) {
    _EventCategory chosenCat = initialCategory;
    final availableDogs = _dogs.isNotEmpty ? _dogs : const ['My Dog'];
    String chosenDog = _selectedDogFilter != 'All Dogs'
        ? _selectedDogFilter
        : availableDogs.first;
    String chosenTime = '09:00';
    final titleCtrl = TextEditingController();
    final durationCtrl = TextEditingController();
    final locationCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSheetHandle(),
                    const SizedBox(height: 16),
                    UText(
                      'Add Event · ${_selectedDate.day} ${_shortMonths[_selectedDate.month - 1]} ${_selectedDate.year}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _offWhite,
                      ),
                    ),
                    const SizedBox(height: 14),
                    UText(
                      'EVENT TYPE',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: _stoneGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _availableCategories.map((cat) {
                          final selected = chosenCat == cat;
                          final color = _categoryColor(cat);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () {
                                setModalState(() => chosenCat = cat);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? color.withValues(alpha: 0.22)
                                      : _obsidian,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected ? color : _cardBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    UlvenikIcon.fromMaterial(
                                      _categoryIcon(cat),
                                      size: 14,
                                      color: color,
                                    ),
                                    const SizedBox(width: 6),
                                    UText(
                                      _categoryLabel(cat),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        fontWeight: selected
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: selected ? _offWhite : _stoneGrey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    UText(
                      'DOG WORKSPACE',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: _stoneGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: availableDogs.map((dog) {
                        final selected = chosenDog == dog;
                        return GestureDetector(
                          onTap: () => setModalState(() => chosenDog = dog),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? _forest.withValues(alpha: 0.22)
                                  : _obsidian,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected ? _forest : _cardBorder,
                              ),
                            ),
                            child: UText(
                              dog,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selected ? _mint : _stoneGrey,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    UText(
                      'EVENT TITLE',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: _stoneGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: titleCtrl,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        color: _offWhite,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.tr('Enter event title'),
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          color: _stoneGrey.withValues(alpha: 0.6),
                        ),
                        filled: true,
                        fillColor: _obsidian,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: _forest,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UText(
                                'TIME',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  color: _stoneGrey,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children:
                                    ['09:00', '11:30', '14:30', '17:30'].map((t) {
                                  final active = chosenTime == t;
                                  return GestureDetector(
                                    onTap: () =>
                                        setModalState(() => chosenTime = t),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? _forest.withValues(alpha: 0.24)
                                            : _obsidian,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: active ? _forest : _cardBorder,
                                        ),
                                      ),
                                      child: UText(
                                        t,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          fontWeight: active
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: active ? _offWhite : _stoneGrey,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: durationCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: _offWhite,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.tr('Enter duration in minutes'),
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: _stoneGrey.withValues(alpha: 0.6),
                        ),
                        filled: true,
                        fillColor: _obsidian,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: _forest,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: locationCtrl,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: _offWhite,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.tr('Enter location'),
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: _stoneGrey.withValues(alpha: 0.6),
                        ),
                        filled: true,
                        fillColor: _obsidian,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: _forest,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: _offWhite,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () {
                          final finalTitle = titleCtrl.text.trim().isEmpty
                              ? _categoryLabel(chosenCat)
                              : titleCtrl.text.trim();
                          final durText = durationCtrl.text.trim();
                          final locText = locationCtrl.text.trim();
                          final detailParts = <String>[
                            if (durText.isNotEmpty)
                              (int.tryParse(durText) != null ? '$durText min' : durText),
                            if (locText.isNotEmpty) locText,
                          ];
                          final finalDetail = detailParts.join(' · ');

                          _nextEventId++;
                          final parts = chosenTime.split(':');
                          final hh = int.tryParse(parts.first) ?? 9;
                          final mm = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
                          final matchedDog = DogsStore.instance.all
                              .where((d) =>
                                  d.name.toLowerCase() == chosenDog.toLowerCase())
                              .firstOrNull;

                          if ((chosenCat == _EventCategory.health ||
                                  chosenCat == _EventCategory.reminder) &&
                              matchedDog != null) {
                            HealthStore.instance.saveReminder(
                              matchedDog.name,
                              HealthReminder(
                                id: HealthStore.instance.newId(),
                                title: finalTitle,
                                due: DateTime(
                                  _selectedDate.year,
                                  _selectedDate.month,
                                  _selectedDate.day,
                                  hh,
                                  mm,
                                ),
                                hasTime: true,
                                type: ReminderType.other,
                                notes: finalDetail,
                              ),
                            );
                          } else {
                            final created = _CalendarEventItem(
                              id: 'ev_$_nextEventId',
                              date: _selectedDate,
                              title: finalTitle,
                              dogName: chosenDog,
                              timeOrDue: chosenCat == _EventCategory.goal
                                  ? 'Due $chosenTime'
                                  : chosenTime,
                              detailOrLocation: finalDetail,
                              category: chosenCat,
                              isPlannedBadge: chosenCat == _EventCategory.goal ||
                                  chosenCat == _EventCategory.competition,
                            );
                            setState(() {
                              _customEvents.add(created);
                              _saveCustomEvents();
                            });
                          }

                          setState(() {
                            if (_selectedDogFilter != 'All Dogs' &&
                                _selectedDogFilter != chosenDog) {
                              _selectedDogFilter = 'All Dogs';
                            }
                            if (_selectedCategoryFilter != null &&
                                _selectedCategoryFilter != chosenCat) {
                              _selectedCategoryFilter = null;
                            }
                          });

                          Navigator.of(sheetCtx).pop();
                          AppSnackbar.show(
                            context,
                            title: 'Event Scheduled',
                            message:
                                'Added "$finalTitle" for $chosenDog on ${_selectedDate.day} ${_shortMonths[_selectedDate.month - 1]}.',
                            type: SnackbarType.success,
                          );
                        },
                        child: const UText(
                          'Save to Calendar',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14.5,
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      bottomNavigationBar: const UlvenikBottomNav(
        activeTab: UlvenikNavTab.more,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddEventSheet(),
        backgroundColor: _forest,
        foregroundColor: _offWhite,
        elevation: 4,
        shape: const CircleBorder(),
        child: const UlvenikIcon(UlvenikIcons.add, size: 28),
      ),
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            DogsStore.instance,
            TrainingSessionStore.sessionsNotifier,
            SCStore.instance,
            SportStore.instance,
            HealthStore.instance,
            GoalsStore.instance,
          ]),
          builder: (context, _) {
            final dayEvents = _eventsForDate(_selectedDate);
            final upcoming = _upcomingEvents;
            return Column(
              children: [
                _buildTopBar(),
                if (_searchVisible) _buildSearchFieldBar(),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildForestHeroBanner(),
                        _buildDogFilterStrip(),
                        _buildMonthNavigationRow(),
                        _buildViewModeTabsRow(),
                        _buildCategoryFilterPillsBar(),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _searchVisible && _searchController.text.trim().isNotEmpty
                              ? _buildSearchResultsGrouped()
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildActiveCalendarView(),
                                    const SizedBox(height: 20),
                                    _buildSelectedDayAgendaCard(dayEvents),
                                    const SizedBox(height: 24),
                                    Padding(
                                      padding: EdgeInsets.only(left: 2),
                                      child: UText(
                                        'UPCOMING',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.2,
                                          color: _stoneGrey,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    _buildUpcomingListCard(upcoming),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final hasActiveCategory = _selectedCategoryFilter != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 12),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(
          bottom: BorderSide(color: _cardBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: UlvenikIcon(UlvenikIcons.back,
              color: _stoneGrey,
              size: 28,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: UText(
              'Calendar',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: _offWhite,
                letterSpacing: -0.3,
              ),
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() {
                _searchVisible = !_searchVisible;
                if (!_searchVisible) _searchController.clear();
              });
            },
            icon: UlvenikIcon.fromMaterial(
              _searchVisible ? Icons.close_rounded : Icons.search_rounded,
              color: _searchVisible ? _mint : _stoneGrey,
              size: 21,
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: _openFilterSheet,
                icon: Icon(Icons.tune_rounded,
                  color: hasActiveCategory ? _mint : _stoneGrey,
                  size: 21,
                ),
              ),
              if (hasActiveCategory)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _mint,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchFieldBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(bottom: BorderSide(color: _cardBorder)),
      ),
      child: TextField(
        controller: _searchController,
        autofocus: true,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: _offWhite,
        ),
        decoration: InputDecoration(
          isDense: true,
          hintText: AppStrings.tr('Search calendar events...'),
          hintStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            color: _stoneGrey.withValues(alpha: 0.65),
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.all(12),
            child: UlvenikIcon(
              UlvenikIcons.search,
              size: 18,
              color: _stoneGrey,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 42,
            minHeight: 42,
          ),
          filled: true,
          fillColor: _carbon,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _forest),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResultsGrouped() {
    final matches = _events.where(_matchesActiveFilters).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (matches.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _carbon,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardBorder),
        ),
        child: UText(
          'No calendar events match your search.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            color: _stoneGrey,
          ),
        ),
      );
    }

    final grouped = <DateTime, List<_CalendarEventItem>>{};
    for (final item in matches) {
      final key = DateTime(item.date.year, item.date.month, item.date.day);
      grouped.putIfAbsent(key, () => []).add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, top: 8, bottom: 8),
            child: UText(
              _formatUpcomingDate(entry.key).toUpperCase(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: _stoneGrey,
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: _carbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _cardBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < entry.value.length; i++) ...[
                  if (i > 0) Container(height: 1, color: _cardBorder),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        final item = entry.value[i];
                        setState(() {
                          _selectedDate = item.date;
                          _displayedMonth = DateTime(item.date.year, item.date.month, 1);
                          _searchVisible = false;
                          _searchController.clear();
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                        child: Row(
                          children: [
                            Container(
                              width: 5,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _categoryColor(entry.value[i].category),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  UText(
                                    entry.value[i].title,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: _offWhite,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  UText(
                                    [
                                      entry.value[i].dogName,
                                      _categoryLabel(entry.value[i].category),
                                      entry.value[i].timeOrDue,
                                      if (entry.value[i].detailOrLocation.isNotEmpty)
                                        entry.value[i].detailOrLocation,
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12.5,
                                      color: _stoneGrey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: _stoneGrey, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildForestHeroBanner() {
    final selectedDog = _selectedDogFilter == 'All Dogs'
        ? null
        : DogsStore.instance.dogNamed(_selectedDogFilter);
    final heroTitle = _selectedDogFilter == 'All Dogs'
        ? 'All Dogs'
        : _selectedDogFilter;
    final dogPhoto = selectedDog?.photoProvider;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: _carbon,
        border: Border(bottom: BorderSide(color: _cardBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UText(
                  heroTitle,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: _offWhite,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  _formatMonthYear(_displayedMonth),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: _stoneGrey,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: dogPhoto != null
                  ? Image(
                      image: dogPhoto,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: _obsidian,
                        child: UlvenikIcon(
                          UlvenikIcons.dogs,
                          color: _mint,
                          size: 20,
                        ),
                      ),
                    )
                  : Container(
                      color: _obsidian,
                      child: UlvenikIcon(
                        UlvenikIcons.dogs,
                        color: _mint,
                        size: 20,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDogFilterStrip() {
    final pills = ['All Dogs', ..._dogs];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        border: Border(
          top: BorderSide(color: _cardBorder),
          bottom: BorderSide(color: _cardBorder),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final label in pills) ...[
              _buildDogPill(label),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDogPill(String label) {
    final active = _selectedDogFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedDogFilter = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _forest.withValues(alpha: 0.22) : _carbon,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? _forest.withValues(alpha: 0.75)
                : AppColors.cardBorder,
          ),
        ),
        child: UText(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? _mint : _stoneGrey,
          ),
        ),
      ),
    );
  }

  Widget _buildMonthNavigationRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        border: Border(
          bottom: BorderSide(color: _cardBorder),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _navigatePeriod(-1),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: UlvenikIcon(UlvenikIcons.back,
                color: _stoneGrey,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: UText(
                _periodHeaderTitle(),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18.5,
                  fontWeight: FontWeight.w700,
                  color: _offWhite,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: _jumpToToday,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: UText(
                'Today',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _mint,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => _navigatePeriod(1),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: UlvenikIcon(UlvenikIcons.details,
                color: _stoneGrey,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewModeTabsRow() {
    const items = <(_CalendarViewTab, String)>[
      (_CalendarViewTab.month, 'Month'),
      (_CalendarViewTab.week, 'Week'),
      (_CalendarViewTab.day, 'Day'),
      (_CalendarViewTab.year, 'Year'),
      (_CalendarViewTab.agenda, 'Agenda'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        border: Border(
          bottom: BorderSide(color: _cardBorder),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((entry) {
          final selected = _activeTab == entry.$1;
          return GestureDetector(
            onTap: () => setState(() => _activeTab = entry.$1),
            behavior: HitTestBehavior.opaque,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  child: UText(
                    entry.$2,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? _offWhite : _stoneGrey,
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 2.2,
                  width: selected ? 44 : 0,
                  decoration: BoxDecoration(
                    color: _forest,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCategoryFilterPillsBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          _buildInlineCategoryPill(
            label: 'All Categories',
            dotColor: _mint,
            active: _selectedCategoryFilter == null,
            onTap: () => setState(() => _selectedCategoryFilter = null),
          ),
          for (final cat in _availableCategories) ...[
            const SizedBox(width: 8),
            _buildInlineCategoryPill(
              label: _categoryLabel(cat),
              dotColor: _categoryColor(cat),
              active: _selectedCategoryFilter == cat,
              onTap: () {
                setState(() {
                  _selectedCategoryFilter =
                      _selectedCategoryFilter == cat ? null : cat;
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInlineCategoryPill({
    required String label,
    required Color dotColor,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _forest.withValues(alpha: 0.20) : _carbon,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? _forest.withValues(alpha: 0.7) : _cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6.5,
              height: 6.5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            UText(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? _offWhite : _stoneGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCalendarView() {
    switch (_activeTab) {
      case _CalendarViewTab.month:
        return _buildMonthGridCard();
      case _CalendarViewTab.week:
        return _buildWeekLoadCard();
      case _CalendarViewTab.day:
        return _buildDayFocusCard();
      case _CalendarViewTab.year:
        return _buildYearOverviewCard();
      case _CalendarViewTab.agenda:
        return _buildMasterAgendaSummaryCard();
    }
  }

  Widget _buildMonthGridCard() {
    final firstOfMonth = DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final leadingDays = firstOfMonth.weekday - 1; // MON=0 .. SUN=6
    final startCellDate = firstOfMonth.subtract(Duration(days: leadingDays));
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final totalUsedCells = leadingDays + daysInMonth;
    final rowCount = (totalUsedCells / 7).ceil();

    const headers = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: headers
                .map(
                  (h) => Expanded(
                    child: Center(
                      child: UText(
                        h,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: _stoneGrey,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Container(height: 1, color: _cardBorder),
          ),
          const SizedBox(height: 12),
          for (int row = 0; row < rowCount; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Row(
              children: [
                for (int col = 0; col < 7; col++)
                  Expanded(
                    child: _buildMonthDayCell(
                      startCellDate.add(Duration(days: row * 7 + col)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthDayCell(DateTime cellDate) {
    final inCurrentMonth = cellDate.month == _displayedMonth.month &&
        cellDate.year == _displayedMonth.year;
    final isSelected = _isSameDay(cellDate, _selectedDate);
    final cellEvents = inCurrentMonth ? _eventsForDate(cellDate) : const <_CalendarEventItem>[];

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedDate = cellDate;
          if (!inCurrentMonth) {
            _displayedMonth = DateTime(cellDate.year, cellDate.month, 1);
          }
        });
      },
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: isSelected
                  ? BoxDecoration(
                      color: _forest.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _forest,
                        width: 1.3,
                      ),
                    )
                  : null,
              child: UText(
                '${cellDate.day}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: !inCurrentMonth
                      ? _mutedOutMonth
                      : (isSelected ? _mint : _offWhite),
                ),
              ),
            ),
            const SizedBox(height: 3),
            if (cellEvents.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0;
                      i < (cellEvents.length > 3 ? 2 : cellEvents.length);
                      i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: _categoryColor(cellEvents[i].category),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  if (cellEvents.length > 3) ...[
                    const SizedBox(width: 3),
                    UText(
                      '+${cellEvents.length - 2}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 8.5,
                        height: 1.0,
                        fontWeight: FontWeight.w600,
                        color: _stoneGrey,
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekLoadCard() {
    final monday =
        _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    final weekDates = List.generate(7, (i) => monday.add(Duration(days: i)));
    final counts = weekDates.map((d) => _eventsForDate(d).length).toList();
    final maxCount = counts.fold<int>(1, (m, c) => c > m ? c : m);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(
                'Week of ${monday.day} ${_shortMonths[monday.month - 1]}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: _offWhite,
                ),
              ),
              UText(
                '${counts.fold<int>(0, (a, b) => a + b)} scheduled items',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: _mint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDate = weekDates[i]),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      children: [
                        UText(
                          '${counts[i]}',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            color: _isSameDay(weekDates[i], _selectedDate)
                                ? _mint
                                : _stoneGrey,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          width: 18,
                          height: 10.0 + (counts[i] / maxCount) * 52.0,
                          decoration: BoxDecoration(
                            color: _isSameDay(weekDates[i], _selectedDate)
                                ? _forest
                                : _forest.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        UText(
                          _shortWeekdays[i].toUpperCase(),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _isSameDay(weekDates[i], _selectedDate)
                                ? _mint
                                : _stoneGrey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        UText(
                          '${weekDates[i].day}',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: _isSameDay(weekDates[i], _selectedDate)
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: _offWhite,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayFocusCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                _displayedMonth =
                    DateTime(_selectedDate.year, _selectedDate.month, 1);
              });
            },
            icon: UlvenikIcon(UlvenikIcons.back, color: _stoneGrey),
          ),
          Column(
            children: [
              UText(
                'FOCUSED DAY SCHEDULE',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: _mint,
                ),
              ),
              const SizedBox(height: 4),
              UText(
                _formatSelectedDayHeading(_selectedDate),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _offWhite,
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.add(const Duration(days: 1));
                _displayedMonth =
                    DateTime(_selectedDate.year, _selectedDate.month, 1);
              });
            },
            icon: UlvenikIcon(UlvenikIcons.details, color: _stoneGrey),
          ),
        ],
      ),
    );
  }

  Widget _buildYearOverviewCard() {
    final year = _displayedMonth.year;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 12,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
        ),
        itemBuilder: (context, idx) {
          final monthNum = idx + 1;
          final isCurrent = _displayedMonth.month == monthNum;
          final count = _events
              .where(
                (e) =>
                    e.date.year == year &&
                    e.date.month == monthNum &&
                    _matchesActiveFilters(e),
              )
              .length;

          return GestureDetector(
            onTap: () {
              setState(() {
                _displayedMonth = DateTime(year, monthNum, 1);
                _selectedDate = DateTime(year, monthNum, 1);
                _activeTab = _CalendarViewTab.month;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isCurrent
                    ? _forest.withValues(alpha: 0.22)
                    : _obsidian,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCurrent ? _forest : _cardBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  UText(
                    _shortMonths[idx],
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isCurrent ? _mint : _offWhite,
                    ),
                  ),
                  const SizedBox(height: 3),
                  UText(
                    '$count events',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: _stoneGrey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMasterAgendaSummaryCard() {
    final monthItems = _events
        .where(
          (e) =>
              e.date.year == _displayedMonth.year &&
              e.date.month == _displayedMonth.month &&
              _matchesActiveFilters(e),
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            '${_formatMonthYear(_displayedMonth)} Master Agenda (${monthItems.length})',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _offWhite,
            ),
          ),
          const SizedBox(height: 12),
          if (monthItems.isEmpty)
            UText(
              'No events match your current filters this month.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: _stoneGrey,
              ),
            )
          else
            for (int i = 0; i < monthItems.take(6).length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _buildSelectedDayEventTile(monthItems[i], showDatePrefix: true),
            ],
        ],
      ),
    );
  }

  Widget _buildSelectedDayAgendaCard(List<_CalendarEventItem> dayEvents) {
    final countLabel =
        dayEvents.length == 1 ? '1 event' : '${dayEvents.length} events';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  _formatSelectedDayHeading(_selectedDate),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _offWhite,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              UText(
                countLabel,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: _stoneGrey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (dayEvents.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: _innerCard,
                borderRadius: BorderRadius.circular(12),
              ),
              child: UText(
                'No sessions, vet visits, or goals scheduled on this day yet. Use a quick action below to schedule one.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  height: 1.45,
                  color: _stoneGrey,
                ),
              ),
            )
          else
            for (int i = 0; i < dayEvents.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _buildSelectedDayEventTile(dayEvents[i]),
            ],
          const SizedBox(height: 16),
          Container(height: 1, color: _cardBorder),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildQuickAddLink(
                  label: '+ Add Training',
                  onTap: () => _openAddEventSheet(
                    initialCategory: _EventCategory.training,
                  ),
                ),
                const SizedBox(width: 16),
                _buildQuickAddLink(
                  label: '+ Add Health',
                  onTap: () => _openAddEventSheet(
                    initialCategory: _EventCategory.health,
                  ),
                ),
                const SizedBox(width: 16),
                _buildQuickAddLink(
                  label: '+ Add Reminder',
                  onTap: () => _openAddEventSheet(
                    initialCategory: _EventCategory.goal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayEventTile(
    _CalendarEventItem item, {
    bool showDatePrefix = false,
  }) {
    final accent = _categoryColor(item.category);
    final subtitleParts = <String>[
      if (showDatePrefix) '${item.date.day} ${_shortMonths[item.date.month - 1]}',
      item.dogName,
      item.timeOrDue,
      if (item.detailOrLocation.isNotEmpty) item.detailOrLocation,
    ];

    return Material(
      color: _innerCard,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openEventDetailsSheet(item),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 13, 12, 13),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _obsidian.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: UlvenikIcon.fromMaterial(
                          _categoryIcon(item.category),
                          size: 17,
                          color: item.category == _EventCategory.training
                              ? _mint
                              : accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: UText(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      decoration: item.isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: item.isCompleted
                                          ? _stoneGrey
                                          : _offWhite,
                                    ),
                                  ),
                                ),
                                if (item.isPlannedBadge || item.isCompleted) ...[
                                  const SizedBox(width: 8),
                                  _buildStatusPill(
                                    (item.status ?? (item.isCompleted ? 'Completed' : 'Upcoming')).toUpperCase(),
                                    isDone: item.isCompleted,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            UText(
                              subtitleParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: _stoneGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _stoneGrey,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAddLink({
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: UText(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _mint,
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingListCard(List<_CalendarEventItem> upcoming) {
    if (upcoming.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _carbon,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardBorder),
        ),
        child: UText(
          'No upcoming events after the selected date match your filters.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: _stoneGrey,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < upcoming.length; i++) ...[
            if (i > 0) Container(height: 1, color: _cardBorder),
            _buildUpcomingRow(upcoming[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildUpcomingRow(_CalendarEventItem item) {
    final accent = _categoryColor(item.category);
    final IconData upcomingIcon = item.title.contains('Vaccination')
        ? Icons.vaccines_outlined
        : (item.title.contains('Weight')
            ? Icons.hourglass_empty_rounded
            : _categoryIcon(item.category));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedDate = item.date;
            _displayedMonth = DateTime(item.date.year, item.date.month, 1);
          });
          _openEventDetailsSheet(item);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
          child: Row(
            children: [
              Container(
                width: 5.5,
                height: 5.5,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              UlvenikIcon.fromMaterial(
                upcomingIcon,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: UText(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: _offWhite,
                            ),
                          ),
                        ),
                        if (item.isPlannedBadge || item.isCompleted) ...[
                          const SizedBox(width: 8),
                          _buildStatusPill(
                            (item.status ?? (item.isCompleted ? 'Completed' : 'Upcoming')).toUpperCase(),
                            isDone: item.isCompleted,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    UText(
                      '${_formatUpcomingDate(item.date)} · ${item.dogName}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        color: _stoneGrey,
                      ),
                    ),
                  ],
                ),
              ),
              UlvenikIcon(UlvenikIcons.details,
                color: _stoneGrey,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(String text, {bool isDone = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDone
            ? _forest.withValues(alpha: 0.22)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
      ),
      child: UText(
        text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: isDone ? _mint : _stoneGrey,
        ),
      ),
    );
  }

  Widget _buildSheetHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.cardBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
