import '../services/plan.dart';
import '../theme/app_colors.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../data/trainer_store.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import '../l10n/app_strings.dart';
import 'clients_page_screen.dart';
import 'trainer_analytics_screen.dart';
import 'trainer_dashboard_screen.dart';
import 'training_screen.dart';

class _AnalyticsDataset {
  final String totalTime;
  final String totalTimeDelta;
  final String sessions;
  final String sessionsDelta;
  final String frequency;
  final String goalsCompleted;
  final String goalsSubtitle;
  final List<double> timeSpark;
  final List<double> sessionsSpark;
  final List<double> freqSpark;
  final List<double> goalsSpark;
  final List<double> weeklyValues;
  final List<String> weeklyLabels;
  final List<String> weeklyFormatted;
  final String generalTime;
  final double generalRatio;
  final String scTime;
  final double scRatio;
  final String compTime;
  final double compRatio;
  final String peakLabel;
  final String activeWindow;
  final List<List<int>> heatmap;
  final int streakDays;
  final String streakSubtext;

  const _AnalyticsDataset({
    required this.totalTime,
    required this.totalTimeDelta,
    required this.sessions,
    required this.sessionsDelta,
    required this.frequency,
    required this.goalsCompleted,
    required this.goalsSubtitle,
    required this.timeSpark,
    required this.sessionsSpark,
    required this.freqSpark,
    required this.goalsSpark,
    required this.weeklyValues,
    required this.weeklyLabels,
    required this.weeklyFormatted,
    required this.generalTime,
    required this.generalRatio,
    required this.scTime,
    required this.scRatio,
    required this.compTime,
    required this.compRatio,
    required this.peakLabel,
    required this.activeWindow,
    required this.heatmap,
    required this.streakDays,
    required this.streakSubtext,
  });
}

class TrainerWorkspaceSettingsScreen extends StatefulWidget {
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;
  final bool hasRecordedCompetitionActivity;

  const TrainerWorkspaceSettingsScreen({
    super.key,
    bool? hasSportPack,
    this.hasRecordedCompetitionActivity = false,
  }) : _hasSportPack = hasSportPack;

  @override
  State<TrainerWorkspaceSettingsScreen> createState() =>
      _TrainerWorkspaceSettingsScreenState();
}

class _TrainerWorkspaceSettingsScreenState
    extends State<TrainerWorkspaceSettingsScreen>
    with SingleTickerProviderStateMixin {
  static Color get _bg => AppColors.backgroundObsidian;
  static Color get _cardBg => AppColors.cardsCarbon;
  static Color get _cardBorder => AppColors.cardBorder;
  static Color get _mintBright => AppColors.accentMint;
  static const Color _emerald = Color(0xFF10B981);
  static const Color _emeraldBorder = Color(0xFF059669);
  static const Color _emeraldDark = Color(0xFF064E3B);
  static const Color _skyBlue = Color(0xFF38BDF8);
  static const Color _purple = Color(0xFFC084FC);
  static Color get _textSecondary => AppColors.secondaryTextStoneGrey;
  static Color get _textMuted => AppColors.secondaryTextStoneGrey;
  static Color get _textLight => AppColors.primaryTextOffWhite;
  static Color get _trackBg => AppColors.surfaceElevated;

  static const List<String> _periods = [
    'This Week',
    'This Month',
    'Last 3 Months',
    'This Year',
  ];

  static const List<String> _tabs = [
    'Overview',
    'Training',
    'S&C',
    'Skills',
    'Health',
  ];

  late final AnimationController _animController;
  late final Animation<double> _curvedAnim;

  String _selectedPeriod = 'This Month';
  bool _showClientAnalytics = true;
  int _selectedTabIndex = 0;
  int? _selectedTrendPoint;
  int? _selectedBreakdownIndex;
  (int, int)? _selectedHeatCell;
  int? _highlightedKpiIndex;

  static const List<String> _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _formatMinutes(int mins) {
    if (mins <= 0) return '0m';
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h 00m';
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  static String _formatDelta(num current, num previous) {
    if (current == 0 && previous == 0) return '0%';
    if (previous <= 0) return '+100%';
    final pct = (((current - previous) / previous) * 100).round();
    return pct >= 0 ? '+$pct%' : '$pct%';
  }

  static List<double> _normalizeSeries(List<num> raw) {
    final maxVal = raw.fold<double>(0, (m, v) => math.max(m, v.toDouble()));
    if (maxVal <= 0) return List<double>.filled(raw.length, 0.0);
    return raw.map((v) => (v.toDouble() / maxVal).clamp(0.0, 1.0)).toList();
  }

  bool _shouldShowCompetition(_AnalyticsDataset data) {
    final hasAnyComp = DogsStore.instance.all.any(
      (d) => SportStore.instance.competitions(d.name).any((c) => !c.archived),
    );
    return (widget.hasSportPack || hasAnyComp) &&
        (data.compRatio > 0 || hasAnyComp) &&
        data.compTime.trim().isNotEmpty;
  }

  String _trackingSubtitle() {
    final dogs = DogsStore.instance.all;
    if (dogs.isEmpty) return 'No dogs added yet';
    if (dogs.length == 1) return "Tracking ${dogs.first.name}'s performance";
    final preview = dogs.take(2).map((d) => d.name).join(', ');
    final suffix = dogs.length > 2 ? ' +${dogs.length - 2}' : '';
    return 'Tracking ${dogs.length} dogs ($preview$suffix)';
  }

  _AnalyticsDataset get _activeData {
    final now = DateTime.now();
    late final DateTime winStart;
    late final DateTime winEnd;
    late final DateTime prevStart;
    late final DateTime prevEnd;
    late final double periodWeeks;

    switch (_selectedPeriod) {
      case 'This Week':
        final mon = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - 1));
        winStart = mon;
        winEnd = mon.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        prevStart = mon.subtract(const Duration(days: 7));
        prevEnd = mon.subtract(const Duration(seconds: 1));
        periodWeeks = 1.0;
      case 'Last 3 Months':
        winStart = DateTime(now.year, now.month - 2, 1);
        winEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        prevStart = DateTime(now.year, now.month - 5, 1);
        prevEnd = winStart.subtract(const Duration(seconds: 1));
        periodWeeks = 13.0;
      case 'This Year':
        winStart = DateTime(now.year, 1, 1);
        winEnd = DateTime(now.year, 12, 31, 23, 59, 59);
        prevStart = DateTime(now.year - 1, 1, 1);
        prevEnd = DateTime(now.year - 1, 12, 31, 23, 59, 59);
        periodWeeks = 52.0;
      case 'This Month':
      default:
        winStart = DateTime(now.year, now.month, 1);
        winEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        prevStart = DateTime(now.year, now.month - 1, 1);
        prevEnd = winStart.subtract(const Duration(seconds: 1));
        periodWeeks = math.max(1.0, winEnd.day / 7.0);
    }

    final dogs = DogsStore.instance.all;
    final allItems = <({DateTime at, int minutes, String kind, int skills})>[];
    final seenSessionIds = <String>{};

    for (final s in TrainingSessionStore.sessionsNotifier.value) {
      if (s.status == SessionStatus.draft) continue;
      if (!seenSessionIds.add('tr:${s.id}')) continue;
      final at = DateTime(
        s.date.year,
        s.date.month,
        s.date.day,
        s.startTime.hour,
        s.startTime.minute,
      );
      allItems.add((
        at: at,
        minutes: s.durationMinutes ?? 0,
        kind: 'training',
        skills: s.skillCount,
      ));
    }

    for (final dog in dogs) {
      for (final sc in SCStore.instance.sessions(dog.name)) {
        if (!seenSessionIds.add('sc:${sc.id}')) continue;
        allItems.add((
          at: sc.at,
          minutes: sc.durationMinutes ?? 0,
          kind: 'sc',
          skills: 0,
        ));
      }
      for (final sp in SportStore.instance.sessions(dog.name)) {
        if (!seenSessionIds.add('sp:${sp.id}')) continue;
        allItems.add((
          at: sp.at,
          minutes: sp.durationMinutes ?? 0,
          kind: 'sport',
          skills: 0,
        ));
      }
      for (final log in HealthStore.instance.allLogs(dog.name)) {
        if (!seenSessionIds.add('hl:${log.id}')) continue;
        allItems.add((at: log.date, minutes: 0, kind: 'health', skills: 0));
      }
      for (final w in HealthStore.instance.weights(dog.name)) {
        if (!seenSessionIds.add('hw:${w.id}')) continue;
        allItems.add((at: w.date, minutes: 0, kind: 'health', skills: 0));
      }
      for (final b in HealthStore.instance.bcs(dog.name)) {
        if (!seenSessionIds.add('hb:${b.id}')) continue;
        allItems.add((at: b.date, minutes: 0, kind: 'health', skills: 0));
      }
      for (final rem in HealthStore.instance.reminders(dog.name)) {
        if (!rem.completed) continue;
        if (!seenSessionIds.add('hr:${rem.id}')) continue;
        allItems.add((at: rem.due, minutes: 0, kind: 'health', skills: 0));
      }
    }

    final tabName = _tabs[_selectedTabIndex];
    bool matchesTab(({DateTime at, int minutes, String kind, int skills}) item) {
      return switch (tabName) {
        'Training' => item.kind == 'training',
        'S&C' => item.kind == 'sc',
        'Skills' => item.kind == 'training' && item.skills > 0,
        'Health' => item.kind == 'health',
        _ => item.kind == 'training' || item.kind == 'sc' || item.kind == 'sport',
      };
    }

    bool inRange(DateTime d, DateTime start, DateTime end) =>
        !d.isBefore(start) && !d.isAfter(end);

    final filtered = allItems.where(matchesTab).toList();
    final curItems =
        filtered.where((e) => inRange(e.at, winStart, winEnd)).toList();
    final prevItems =
        filtered.where((e) => inRange(e.at, prevStart, prevEnd)).toList();

    final curMins = curItems.fold<int>(0, (sum, e) => sum + e.minutes);
    final prevMins = prevItems.fold<int>(0, (sum, e) => sum + e.minutes);
    final curCount = curItems.length;
    final prevCount = prevItems.length;

    // Goals calculation across synced dogs
    final seenGoalIds = <String>{};
    final tabGoals = <GoalInfo>[];
    for (final dog in dogs) {
      for (final g in GoalsStore.instance.goalsFor(dog.name)) {
        if (g.archived || !seenGoalIds.add(g.id)) continue;
        final matchesGoalTab = switch (tabName) {
          'Training' || 'Skills' => g.category == 'Training',
          'S&C' => g.category == 'S&C',
          'Health' => g.category == 'Health',
          _ => true,
        };
        if (matchesGoalTab) tabGoals.add(g);
      }
    }
    final completedGoals = tabGoals
        .where((g) => g.status == GoalStatus.completed)
        .where((g) => g.completedAt == null || inRange(g.completedAt!, winStart, winEnd))
        .length;
    final activeGoals =
        tabGoals.where((g) => g.status == GoalStatus.active).length;

    // 7 chronological buckets across [winStart, winEnd]
    const bucketCount = 7;
    final totalSpanMs =
        math.max(1, winEnd.difference(winStart).inMilliseconds);
    final bucketMins = List<int>.filled(bucketCount, 0);
    final bucketCounts = List<int>.filled(bucketCount, 0);
    final bucketGoals = List<int>.filled(bucketCount, 0);

    int bucketFor(DateTime d) {
      final frac = d.difference(winStart).inMilliseconds / totalSpanMs;
      return (frac * bucketCount).floor().clamp(0, bucketCount - 1);
    }

    for (final e in curItems) {
      final idx = bucketFor(e.at);
      bucketMins[idx] += e.minutes;
      bucketCounts[idx] += 1;
    }
    for (final g in tabGoals) {
      if (g.status != GoalStatus.completed) continue;
      final d = g.completedAt ?? g.dueDate;
      if (d == null || !inRange(d, winStart, winEnd)) continue;
      bucketGoals[bucketFor(d)] += 1;
    }

    final useCountTrend = tabName == 'Health' || curMins == 0;
    final trendRaw = useCountTrend ? bucketCounts : bucketMins;
    final weeklyValues = _normalizeSeries(trendRaw);
    final weeklyFormatted = List<String>.generate(bucketCount, (i) {
      if (useCountTrend) {
        final c = bucketCounts[i];
        return '$c ${c == 1 ? (tabName == 'Health' ? 'log' : 'session') : (tabName == 'Health' ? 'logs' : 'sessions')}';
      }
      return _formatMinutes(bucketMins[i]);
    });

    final weeklyLabels = List<String>.generate(5, (i) {
      final d = winStart.add(
        Duration(milliseconds: ((totalSpanMs * i) / 4).round()),
      );
      return '${d.day} ${_monthsShort[d.month - 1]}';
    });

    // Session breakdown across General Training, S&C, Competition/Sport
    final breakdownSource = tabName == 'Health'
        ? allItems.where((e) => e.kind != 'health' && inRange(e.at, winStart, winEnd))
        : curItems;
    var genMins = 0;
    var scMins = 0;
    var compMins = 0;
    for (final e in breakdownSource) {
      if (e.kind == 'training') {
        genMins += e.minutes;
      } else if (e.kind == 'sc') {
        scMins += e.minutes;
      } else if (e.kind == 'sport') {
        compMins += e.minutes;
      }
    }
    final breakdownTotal = genMins + scMins + compMins;

    // Heatmap 3 (Morning/Afternoon/Evening) x 7 (Mon..Sun)
    final heatmap = List.generate(3, (_) => List<int>.filled(7, 0));
    for (final e in curItems) {
      final col = (e.at.weekday - 1).clamp(0, 6);
      final h = e.at.hour;
      final row = h < 12 ? 0 : (h < 18 ? 1 : 2);
      heatmap[row][col] += 1;
    }
    const dayPlurals = [
      'Mondays',
      'Tuesdays',
      'Wednesdays',
      'Thursdays',
      'Fridays',
      'Saturdays',
      'Sundays',
    ];
    var bestCol = 0;
    var bestColSum = 0;
    for (var c = 0; c < 7; c++) {
      final sum = heatmap[0][c] + heatmap[1][c] + heatmap[2][c];
      if (sum > bestColSum) {
        bestColSum = sum;
        bestCol = c;
      }
    }
    var bestRow = 0;
    var bestRowSum = 0;
    for (var r = 0; r < 3; r++) {
      final sum = heatmap[r].fold<int>(0, (a, b) => a + b);
      if (sum > bestRowSum) {
        bestRowSum = sum;
        bestRow = r;
      }
    }
    final clampedHeatmap = [
      for (final row in heatmap) [for (final v in row) v.clamp(0, 4)],
    ];
    final peakLabel = bestColSum == 0
        ? 'No activity yet'
        : '${dayPlurals[bestCol]} peak';
    final activeWindow = bestRowSum == 0
        ? 'Most active time: —'
        : switch (bestRow) {
            0 => 'Most active time: 07:00 - 12:00',
            1 => 'Most active time: 12:00 - 18:00',
            _ => 'Most active time: 18:00 - 22:00',
          };

    // Streak calculation across all matching active days
    final activeDaysSet = <DateTime>{
      for (final e in filtered) DateTime(e.at.year, e.at.month, e.at.day),
    };
    final sortedDays = activeDaysSet.toList()..sort();
    var bestStreak = 0;
    var bestStreakStart = 0;
    var bestStreakEnd = 0;
    var curStreak = 0;
    var curStreakStart = 0;
    for (var i = 0; i < sortedDays.length; i++) {
      if (i == 0 || sortedDays[i].difference(sortedDays[i - 1]).inDays != 1) {
        curStreak = 1;
        curStreakStart = i;
      } else {
        curStreak += 1;
      }
      if (curStreak >= bestStreak) {
        bestStreak = curStreak;
        bestStreakStart = curStreakStart;
        bestStreakEnd = i;
      }
    }
    var streakSessions = 0;
    if (bestStreak > 0) {
      final sStart = sortedDays[bestStreakStart];
      final sEnd = sortedDays[bestStreakEnd].add(const Duration(hours: 23, minutes: 59, seconds: 59));
      streakSessions = filtered.where((e) => inRange(e.at, sStart, sEnd)).length;
    }

    final freq = curCount / periodWeeks;

    return _AnalyticsDataset(
      totalTime: tabName == 'Health'
          ? '$curCount ${curCount == 1 ? 'log' : 'logs'}'
          : _formatMinutes(curMins),
      totalTimeDelta: tabName == 'Health'
          ? _formatDelta(curCount, prevCount)
          : _formatDelta(curMins, prevMins),
      sessions: '$curCount',
      sessionsDelta: _formatDelta(curCount, prevCount),
      frequency: freq.toStringAsFixed(1),
      goalsCompleted: '$completedGoals',
      goalsSubtitle:
          '$activeGoals active ${activeGoals == 1 ? 'goal' : 'goals'}',
      timeSpark: _normalizeSeries(useCountTrend ? bucketCounts : bucketMins),
      sessionsSpark: _normalizeSeries(bucketCounts),
      freqSpark: _normalizeSeries(bucketCounts),
      goalsSpark: _normalizeSeries(bucketGoals),
      weeklyValues: weeklyValues,
      weeklyLabels: weeklyLabels,
      weeklyFormatted: weeklyFormatted,
      generalTime: _formatMinutes(genMins),
      generalRatio: breakdownTotal > 0 ? genMins / breakdownTotal : 0.0,
      scTime: _formatMinutes(scMins),
      scRatio: breakdownTotal > 0 ? scMins / breakdownTotal : 0.0,
      compTime: _formatMinutes(compMins),
      compRatio: breakdownTotal > 0 ? compMins / breakdownTotal : 0.0,
      peakLabel: peakLabel,
      activeWindow: activeWindow,
      heatmap: clampedHeatmap,
      streakDays: bestStreak,
      streakSubtext: bestStreak == 0
          ? 'Log sessions to build your streak'
          : '$streakSessions ${streakSessions == 1 ? 'session' : 'sessions'} during this streak',
    );
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _curvedAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _triggerReplay() {
    _animController
      ..reset()
      ..forward();
  }

  void _showPeriodPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                UText(
                  'Select Timeframe',
                  style: TextStyle(
                    color: _textLight,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 10),
                ..._periods.map((period) {
                  final isSelected = period == _selectedPeriod;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      Navigator.pop(ctx);
                      if (period != _selectedPeriod) {
                        setState(() {
                          _selectedPeriod = period;
                          _selectedTrendPoint = null;
                        });
                        _triggerReplay();
                      }
                    },
                    title: UText(
                      period,
                      style: TextStyle(
                        color: isSelected ? _mintBright : _textLight,
                        fontSize: 14,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                        fontFamily: 'Inter',
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded,
                            color: _mintBright,
                            size: 20,
                          )
                        : null,
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bg,
      bottomNavigationBar:
          const UlvenikBottomNav(activeTab: UlvenikNavTab.more),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            DogsStore.instance,
            TrainingSessionStore.sessionsNotifier,
            SCStore.instance,
            SportStore.instance,
            HealthStore.instance,
            GoalsStore.instance,
            TrainerPackStore.clientsNotifier,
          ]),
          builder: (context, _) {
            final data = _activeData;
            return AnimatedBuilder(
              animation: _curvedAnim,
              builder: (context, _) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(canPop),
                      const SizedBox(height: 16),
                      _buildAnalyticsScopeToggle(),
                      const SizedBox(height: 20),
                      if (_showClientAnalytics)
                        _buildClientAnalyticsSection()
                      else ...[
                        _buildTabs(),
                        const SizedBox(height: 20),
                        _buildKpiGrid(data),
                        const SizedBox(height: 16),
                        _buildTrainingTimeCard(data),
                        const SizedBox(height: 16),
                        _buildSessionBreakdownCard(data),
                        const SizedBox(height: 16),
                        _buildHeatmapCard(data),
                        const SizedBox(height: 16),
                        _buildBestStreakCard(data),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(bool canPop) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (canPop) ...[
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: _cardBg,
                shape: BoxShape.circle,
                border: Border.all(color: _cardBorder),
              ),
              child: UlvenikIcon(UlvenikIcons.back,
                color: _textLight,
                size: 15,
              ),
            ),
          ),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(
                _showClientAnalytics ? 'Client Analytics' : 'Personal Dog Analytics',
                style: TextStyle(
                  color: _textLight,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  fontFamily: 'Inter',
                ),
              ),
              SizedBox(height: 3),
              UText(
                _showClientAnalytics
                    ? _clientTrackingSubtitle()
                    : _trackingSubtitle(),
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _showPeriodPicker,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _cardBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UText(
                  _selectedPeriod,
                  style: TextStyle(
                    color: _textLight,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(width: 5),
                Icon(Icons.keyboard_arrow_down_rounded,
                  color: _textSecondary,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _clientTrackingSubtitle() {
    final active = TrainerPackStore.clientsNotifier.value
        .where((c) => c.status == 'Active')
        .toList();
    if (active.isEmpty) return 'No active clients yet';
    final dogs = active.fold<int>(0, (s, c) => s + c.dogs.length);
    return '${active.length} active ${active.length == 1 ? 'client' : 'clients'} · $dogs client ${dogs == 1 ? 'dog' : 'dogs'}';
  }

  Widget _buildAnalyticsScopeToggle() {
    Widget pill(String label, bool selected, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _emerald.withValues(alpha: 0.16) : _cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? _emeraldBorder : _cardBorder,
              ),
            ),
            alignment: Alignment.center,
            child: UText(
              label,
              style: TextStyle(
                color: selected ? _mintBright : _textSecondary,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFamily: 'Inter',
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        pill('Client Analytics', _showClientAnalytics, () {
          if (!_showClientAnalytics) {
            setState(() => _showClientAnalytics = true);
          }
        }),
        const SizedBox(width: 10),
        pill('Personal Dogs', !_showClientAnalytics, () {
          if (_showClientAnalytics) {
            setState(() => _showClientAnalytics = false);
          }
        }),
      ],
    );
  }

  Widget _buildClientAnalyticsSection() {
    final clients = TrainerPackStore.clientsNotifier.value;
    final activeClients = clients.where((c) => c.status == 'Active').toList();
    final clientDogs = activeClients.fold<int>(0, (s, c) => s + c.dogs.length);
    final clientSessions = clients.fold<int>(0, (s, c) => s + c.lessonsCompleted);
    final storeClients = TrainerStore.instance.clients();
    var hwTotal = 0;
    var hwDone = 0;
    for (final c in storeClients) {
      final hw = TrainerStore.instance.homework(c.id).where((h) => h.assigned);
      hwTotal += hw.length;
      hwDone += hw.where((h) => h.progress == 'Completed').length;
    }
    final hwRate = hwTotal == 0 ? '0%' : '${((hwDone / hwTotal) * 100).round()}%';

    Widget statCard(String label, String value, String sub) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UText(
              label,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 8),
            UText(
              value,
              style: TextStyle(
                color: _textLight,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 4),
            UText(
              sub,
              style: TextStyle(
                color: _mintBright,
                fontSize: 11.5,
                fontFamily: 'Inter',
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.groups_outlined, color: _mintBright, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: UText(
                  'Client analytics are separated from your personal dogs. Switch to Personal Dogs above to view your own dogs.',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: statCard(
                'Active Clients',
                '${activeClients.length}',
                'Client workspace',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: statCard(
                'Client Dogs',
                '$clientDogs',
                'Linked to clients',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: statCard(
                'Client Sessions',
                '$clientSessions',
                _selectedPeriod,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: statCard(
                'Homework Done',
                hwRate,
                '$hwDone of $hwTotal tasks',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ClientsPageScreen()),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textLight,
                  side: BorderSide(color: _cardBorder),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.groups_outlined, size: 18),
                label: const UText('Manage Clients'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TrainerAnalyticsScreen()),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _emeraldDark,
                  foregroundColor: _textLight,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.analytics_outlined, size: 18),
                label: const UText('Full Analytics'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTabs() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: _cardBorder, width: 1),
        ),
      ),
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_tabs.length, (i) {
            final isSelected = i == _selectedTabIndex;
            return Padding(
              padding: EdgeInsets.only(right: i == _tabs.length - 1 ? 0 : 8),
              child: GestureDetector(
                onTap: () {
                  if (_selectedTabIndex != i) {
                    setState(() {
                      _selectedTabIndex = i;
                      _selectedTrendPoint = null;
                      _selectedBreakdownIndex = null;
                      _selectedHeatCell = null;
                    });
                    _triggerReplay();
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _emerald.withValues(alpha: 0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected ? _emeraldBorder : Colors.transparent,
                    ),
                  ),
                  child: UText(
                    _tabs[i],
                    style: TextStyle(
                      color: isSelected ? _mintBright : _textSecondary,
                      fontSize: 13,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildKpiGrid(_AnalyticsDataset data) {
    final compLabel = switch (_selectedPeriod) {
      'This Week' => 'vs last week',
      'Last 3 Months' => 'vs prior quarter',
      'This Year' => 'vs last year',
      _ => 'vs last month',
    };

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                index: 0,
                title: 'Total Training Time',
                badge: data.totalTimeDelta,
                value: data.totalTime,
                subtitle: compLabel,
                sparkPoints: data.timeSpark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                index: 1,
                title: 'Sessions',
                badge: data.sessionsDelta,
                value: data.sessions,
                subtitle: compLabel,
                sparkPoints: data.sessionsSpark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                index: 2,
                title: 'Training Frequency',
                value: data.frequency,
                subtitle: 'Sessions per week',
                sparkPoints: data.freqSpark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                index: 3,
                title: 'Goals Completed',
                value: data.goalsCompleted,
                subtitle: data.goalsSubtitle,
                sparkPoints: data.goalsSpark,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required int index,
    required String title,
    String? badge,
    required String value,
    required String subtitle,
    required List<double> sparkPoints,
  }) {
    final isHighlighted = _highlightedKpiIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _highlightedKpiIndex = isHighlighted ? null : index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHighlighted ? _emeraldBorder : _cardBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: UText(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
                if (badge != null)
                  UText(
                    badge,
                    style: TextStyle(
                      color: _mintBright,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            UText(
              value,
              style: TextStyle(
                color: _textLight,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 4),
            UText(
              subtitle,
              style: TextStyle(
                color: _textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w400,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 28,
              width: double.infinity,
              child: CustomPaint(
                painter: _SparklinePainter(
                  values: sparkPoints,
                  progress: _curvedAnim.value,
                  lineColor: _mintBright,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrainingTimeCard(_AnalyticsDataset data) {
    final selectedIdx = _selectedTrendPoint;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(
                'Training Time',
                style: TextStyle(
                  color: _textLight,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
              UText(
                selectedIdx != null
                    ? 'Point ${selectedIdx + 1}: ${data.weeklyFormatted[selectedIdx]}'
                    : 'Weekly trend',
                style: TextStyle(
                  color: selectedIdx != null ? _mintBright : _textSecondary,
                  fontSize: 12,
                  fontWeight:
                      selectedIdx != null ? FontWeight.w600 : FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: _cardBorder, height: 1),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              void handleTouch(Offset localPos) {
                final count = data.weeklyValues.length;
                if (count <= 1) return;
                final ratio = (localPos.dx / width).clamp(0.0, 1.0);
                final idx = (ratio * (count - 1)).round();
                if (_selectedTrendPoint != idx) {
                  setState(() => _selectedTrendPoint = idx);
                }
              }

              return GestureDetector(
                onTapDown: (d) => handleTouch(d.localPosition),
                onHorizontalDragUpdate: (d) => handleTouch(d.localPosition),
                child: SizedBox(
                  height: 118,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WeeklyTrendPainter(
                      values: data.weeklyValues,
                      progress: _curvedAnim.value,
                      selectedIndex: _selectedTrendPoint,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: data.weeklyLabels
                .map(
                  (label) => UText(
                    label,
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      fontFamily: 'Inter',
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionBreakdownCard(_AnalyticsDataset data) {
    final showComp = _shouldShowCompetition(data);
    final segments = [
      ('General Training', data.generalTime, data.generalRatio, _mintBright),
      ('Strength & Cond.', data.scTime, data.scRatio, _skyBlue),
      if (showComp) ('Competition', data.compTime, data.compRatio, _purple),
    ];

    final safeSelectedIdx = (_selectedBreakdownIndex != null &&
            _selectedBreakdownIndex! < segments.length)
        ? _selectedBreakdownIndex
        : null;
    final activeSeg =
        safeSelectedIdx != null ? segments[safeSelectedIdx] : null;

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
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
                  'Session Breakdown',
                  style: TextStyle(
                    color: _textLight,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              UText(
                'Time spent',
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    if (safeSelectedIdx == null) {
                      _selectedBreakdownIndex = 0;
                    } else if (safeSelectedIdx < segments.length - 1) {
                      _selectedBreakdownIndex = safeSelectedIdx + 1;
                    } else {
                      _selectedBreakdownIndex = null;
                    }
                  });
                },
                child: SizedBox(
                  width: 116,
                  height: 116,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(116, 116),
                        painter: _DonutBreakdownPainter(
                          progress: _curvedAnim.value,
                          selectedIndex: safeSelectedIdx,
                          ratios: segments.map((s) => s.$3).toList(),
                          colors: segments.map((s) => s.$4).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          UText(
                            activeSeg != null ? activeSeg.$2 : data.totalTime,
                            style: TextStyle(
                              color: _textLight,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Inter',
                            ),
                          ),
                          const SizedBox(height: 2),
                          UText(
                            activeSeg != null
                                ? activeSeg.$1.split(' ').first
                                : 'Total',
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w400,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: List.generate(segments.length, (i) {
                    final seg = segments[i];
                    final isSelected = safeSelectedIdx == i;
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: i == segments.length - 1 ? 0 : 14,
                      ),
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedBreakdownIndex = isSelected ? null : i;
                          });
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: seg.$4,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: UText(
                                    seg.$1,
                                    style: TextStyle(
                                      color: _textLight,
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                                UText(
                                  seg.$2,
                                  style: TextStyle(
                                    color: _textLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 5,
                                width: double.infinity,
                                child: Stack(
                                  children: [
                                    Container(color: _trackBg),
                                    FractionallySizedBox(
                                      widthFactor:
                                          (seg.$3 * _curvedAnim.value)
                                              .clamp(0.0, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: seg.$4,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeatmapCard(_AnalyticsDataset data) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const slotNames = ['Morning', 'Afternoon', 'Evening'];

    Color cellColor(int level) {
      return switch (level) {
        1 => _emeraldDark.withValues(alpha: 0.7),
        2 => const Color(0xFF047857),
        3 => _emerald,
        4 => _mintBright,
        _ => _trackBg.withValues(alpha: 0.65),
      };
    }

    String? cellDetail;
    if (_selectedHeatCell != null) {
      final (r, c) = _selectedHeatCell!;
      final lvl = data.heatmap[r][c];
      cellDetail =
          '${days[c]} · ${slotNames[r]}: ${lvl == 0 ? 'Rest slot' : '$lvl sessions recorded'}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      'Training Heatmap',
                      style: TextStyle(
                        color: _textLight,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 3),
                    UText(
                      cellDetail ?? data.activeWindow,
                      style: TextStyle(
                        color:
                            cellDetail != null ? _mintBright : _textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
              UText(
                data.peakLabel,
                style: TextStyle(
                  color: _mintBright,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: List.generate(7, (c) {
              return Expanded(
                child: Center(
                  child: UText(
                    days[c],
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          ...List.generate(data.heatmap.length, (r) {
            return Padding(
              padding: EdgeInsets.only(bottom: r == 2 ? 0 : 6),
              child: Row(
                children: List.generate(7, (c) {
                  final level = data.heatmap[r][c];
                  final isPeak = level == 4;
                  final isSelected = _selectedHeatCell == (r, c);
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: c == 6 ? 0 : 6),
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedHeatCell = isSelected ? null : (r, c);
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 28,
                          decoration: BoxDecoration(
                            color: cellColor(level),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isSelected
                                  ? _textLight
                                  : isPeak
                                      ? _emeraldBorder
                                      : Colors.transparent,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            );
          }),
          const SizedBox(height: 16),
          Divider(color: _cardBorder, height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(
                'Less active',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  fontFamily: 'Inter',
                ),
              ),
              Row(
                children: List.generate(5, (lvl) {
                  return Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: cellColor(lvl),
                      shape: BoxShape.circle,
                    ),
                  );
                }),
              ),
              UText(
                'Highly active',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBestStreakCard(_AnalyticsDataset data) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'BEST STREAK',
            style: TextStyle(
              color: _textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 4),
          UText(
            '${data.streakDays} days',
            style: TextStyle(
              color: _textLight,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 4),
          UText(
            data.streakSubtext,
            style: TextStyle(
              color: _mintBright,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final double progress;
  final Color lineColor;

  const _SparklinePainter({
    required this.values,
    required this.progress,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || progress <= 0) return;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final y =
          size.height - (values[i].clamp(0.0, 1.0) * size.height * 0.85) - 2;
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.22),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.values != values;
}

class _WeeklyTrendPainter extends CustomPainter {
  final List<double> values;
  final double progress;
  final int? selectedIndex;

  const _WeeklyTrendPainter({
    required this.values,
    required this.progress,
    required this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.cardBorder
      ..strokeWidth = 1;

    for (var g = 1; g <= 3; g++) {
      final gy = size.height * (g / 4);
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }

    if (values.length < 2 || progress <= 0) return;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = 8 + (i / (values.length - 1)) * (size.width - 16);
      final y =
          size.height - (values[i].clamp(0.0, 1.0) * (size.height - 22)) - 8;
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF10B981).withValues(alpha: 0.28),
          const Color(0xFF10B981).withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final glowPaint = Paint()
      ..color = const Color(0xFF34D399).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(path, glowPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF34D399)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    const nodeIndices = {1, 2, 4, 5, 6};
    for (var i = 0; i < points.length; i++) {
      if (!nodeIndices.contains(i) && selectedIndex != i) continue;
      final pt = points[i];
      final isSel = selectedIndex == i;
      canvas.drawCircle(
        pt,
        isSel ? 5.5 : 4.0,
        Paint()..color = AppColors.cardsCarbon,
      );
      canvas.drawCircle(
        pt,
        isSel ? 5.5 : 4.0,
        Paint()
          ..color = isSel ? AppColors.primaryTextOffWhite : AppColors.accentMint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WeeklyTrendPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.values != values ||
      oldDelegate.selectedIndex != selectedIndex;
}

class _DonutBreakdownPainter extends CustomPainter {
  final double progress;
  final int? selectedIndex;
  final List<double> ratios;
  final List<Color> colors;

  const _DonutBreakdownPainter({
    required this.progress,
    required this.selectedIndex,
    required this.ratios,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.surfaceElevated
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );

    final sum = ratios.fold<double>(0, (a, b) => a + b);
    if (sum <= 0 || progress <= 0) return;

    var startAngle = -math.pi * 0.92;
    final totalSweep = 2 * math.pi * progress;

    for (var i = 0; i < ratios.length; i++) {
      final sweep = (ratios[i] / sum) * totalSweep;
      final isDimmed = selectedIndex != null && selectedIndex != i;
      final paint = Paint()
        ..color = isDimmed ? colors[i].withValues(alpha: 0.35) : colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = selectedIndex == i ? 14 : 12
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        startAngle,
        math.max(0.01, sweep - 0.06),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutBreakdownPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.ratios != ratios;
}
