import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/chart_kit.dart';
import '../theme/app_colors.dart';
import '../l10n/app_strings.dart';
import 'training_screen.dart';

/// A training session record used to calculate the analytics below.
/// Built from the dog's saved training sessions.
class _Sess {
  final int id;
  final DateTime at;
  final int? minutes; // only when the user recorded a duration
  final List<String> skills;
  final List<String> exercises;
  final String? location; // optional, user-entered
  const _Sess(this.id, this.at, this.minutes, this.skills, this.exercises, this.location);
}

class _Bucket {
  final String label;
  final String fullLabel;
  final DateTime start;
  final DateTime end; // exclusive
  const _Bucket(this.label, this.fullLabel, this.start, this.end);
}

/// Dog › Training › analytics (Training Remaining Screens v34).
///
/// Overview | Skills | Exercises | Locations share one layout: four
/// statistics, a Training Activity line chart, a single-month heatmap and
/// Training Patterns. Every figure is calculated from the selected dog's
/// sessions and the chosen period; a session counts once, and skills /
/// exercises / locations count once per grouping. The heatmap has its own
/// month arrows and ignores the period.
class StatisticsTab extends StatefulWidget {
  final bool hasData;
  final String dogName;
  const StatisticsTab({super.key, required this.hasData, this.dogName = 'Arlo'});

  @override
  State<StatisticsTab> createState() => _StatisticsTabState();
}

class _StatisticsTabState extends State<StatisticsTab> {
  static const _categories = ['Overview', 'Skills', 'Exercises', 'Locations'];
  static const _periods = ['Lifetime', 'This Year', 'Last 6 Months', 'This Month'];
  static const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _monthLong = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static Color get _green => AppColors.primaryForestGreen;
  static Color get _mint => AppColors.accentMint;

  String _category = 'Overview';
  String _period = 'This Year';
  int? _selectedBucket;
  int? _selectedWeekday;
  DateTime? _selectedDay;
  late DateTime _heatMonth;
  late List<_Sess> _all;

  @override
  void initState() {
    super.initState();
    _all = _generate(widget.dogName);
    final now = DateTime.now();
    _heatMonth = DateTime(now.year, now.month);
    TrainingSessionStore.sessionsNotifier.addListener(_reload);
  }

  @override
  void dispose() {
    TrainingSessionStore.sessionsNotifier.removeListener(_reload);
    super.dispose();
  }

  /// Sessions added, edited or removed elsewhere are reflected straight away.
  void _reload() {
    if (mounted) setState(() => _all = _generate(widget.dogName));
  }

  @override
  void didUpdateWidget(StatisticsTab old) {
    super.didUpdateWidget(old);
    _all = _generate(widget.dogName);
  }

  // ── Recorded sessions ───────────────────────────────────────────────────
  /// This dog's completed training sessions. Nothing is sampled or estimated.
  static List<_Sess> _generate(String dog) {
    var id = 0;
    return [
      for (final s in TrainingSessionStore.sessionsNotifier.value)
        if (s.dogName == dog && s.status != SessionStatus.draft)
          _Sess(
            id++,
            DateTime(s.date.year, s.date.month, s.date.day, s.startTime.hour,
                s.startTime.minute),
            s.durationMinutes,
            s.skillTags,
            [
              for (final k in s.recordedSkills)
                for (final e in k.exercises) e.name,
            ],
            s.location.isEmpty ? null : s.location,
          ),
    ];
  }

  // ── Calculations ──────────────────────────────────────────────────────────
  DateTime get _now => DateTime.now();

  DateTime get _periodStart {
    final n = _now;
    switch (_period) {
      case 'This Year':
        return DateTime(n.year);
      case 'Last 6 Months':
        return DateTime(n.year, n.month - 5);
      case 'This Month':
        return DateTime(n.year, n.month);
      default:
        if (_all.isEmpty) return DateTime(n.year, n.month);
        final first = _all.map((s) => s.at).reduce((a, b) => a.isBefore(b) ? a : b);
        return DateTime(first.year, first.month);
    }
  }

  List<_Sess> get _inPeriod {
    final start = _periodStart;
    return _all.where((s) => !s.at.isBefore(start) && !s.at.isAfter(_now)).toList();
  }

  Set<String> _items(_Sess s) => switch (_category) {
        'Skills' => s.skills.toSet(),
        'Exercises' => s.exercises.toSet(),
        'Locations' => {if (s.location != null) s.location!},
        _ => {'#${s.id}'}, // Overview counts each session once
      };

  int _distinct(Iterable<_Sess> sessions) => sessions.expand(_items).toSet().length;

  String _noun(int n) {
    final base = switch (_category) {
      'Skills' => 'skill',
      'Exercises' => 'exercise',
      'Locations' => 'location',
      _ => 'session',
    };
    return n == 1 ? base : '${base}s';
  }

  String _fmtMinutes(num m) {
    final mins = m.round();
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60;
    final r = mins % 60;
    return r == 0 ? '${h}h' : '${h}h ${r}m';
  }

  List<_Bucket> get _buckets {
    final n = _now;
    if (_period == 'This Month') {
      return [
        for (var d = 1; d <= n.day; d++)
          _Bucket('$d', '$d ${_monthLong[n.month - 1]}', DateTime(n.year, n.month, d), DateTime(n.year, n.month, d + 1)),
      ];
    }
    final start = _periodStart;
    final out = <_Bucket>[];
    var cur = DateTime(start.year, start.month);
    final spansYears = start.year != n.year;
    // A year view always shows all twelve months.
    final last = DateTime(n.year, _period == 'This Year' ? 12 : n.month);
    while (!cur.isAfter(last)) {
      final short = _monthShort[cur.month - 1];
      out.add(_Bucket(
        spansYears && cur.month == 1 || (spansYears && out.isEmpty) ? "$short '${cur.year % 100}" : short,
        '${_monthLong[cur.month - 1]} ${cur.year}',
        cur,
        DateTime(cur.year, cur.month + 1),
      ));
      cur = DateTime(cur.year, cur.month + 1);
    }
    return out;
  }

  /// Items-per-session ranking: how many sessions include each item.
  List<MapEntry<String, int>> _ranking(List<_Sess> sessions) {
    final counts = <String, int>{};
    for (final s in sessions) {
      for (final i in _items(s)) {
        counts[i] = (counts[i] ?? 0) + 1;
      }
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return list;
  }

  List<int> _weekdayCounts(List<_Sess> sessions) {
    return List.generate(7, (i) => _distinct(sessions.where((s) => s.at.weekday == i + 1)));
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!widget.hasData) return _buildEmptyState();
    final sessions = _inPeriod;
    final hasScrollableAncestor = Scrollable.maybeOf(context) != null;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFilters(),
        const SizedBox(height: 20),
        if (sessions.isEmpty)
          _card(
            Column(children: [
              UlvenikIcon(UlvenikIcons.progress, size: 28, color: AppColors.secondarySage),
              const SizedBox(height: 12),
              UText('No Statistics Yet',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              UText('No sessions recorded for ${_period.toLowerCase()}.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
            ]),
          )
        else ...[
          _buildStatCards(sessions),
          const SizedBox(height: 16),
          _buildActivityChart(sessions),
          const SizedBox(height: 16),
          _buildHeatmap(),
          const SizedBox(height: 16),
          _buildPatterns(sessions),
          if (_category != 'Overview') ...[
            const SizedBox(height: 16),
            _buildRankingChart(sessions),
          ],
        ],
        const SizedBox(height: 40),
      ],
    );

    return Material(
      type: MaterialType.transparency,
      child: hasScrollableAncestor
          ? content
          : SingleChildScrollView(child: content),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );

  Widget _title(String t, {String? sub, Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(t, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              if (sub != null) ...[
                const SizedBox(height: 3),
                UText(sub, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
              ],
            ]),
          ),
          ?trailing,
        ]),
      );

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(children: [
        UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 32),
        const SizedBox(height: 16),
        UText('No Statistics Yet',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        UText('Record your first training session to start building ${widget.dogName}’s statistics.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.5)),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () => openNewTrainingSession(context, dogName: widget.dogName),
          icon: const UlvenikIcon(UlvenikIcons.recordSession, size: 18),
          label: const UText('Record Session'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _green,
            foregroundColor: AppColors.primaryTextOffWhite,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ]),
    );
  }

  // ── Filters ───────────────────────────────────────────────────────────────
  Widget _buildFilters() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Scrolls sideways on narrow screens instead of squeezing the labels.
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            border: Border.all(color: AppColors.cardBorder),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            for (final c in _categories) _pill(c),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerRight,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _openPeriodSheet,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              border: Border.all(color: AppColors.cardBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              UlvenikIcon(UlvenikIcons.calendar, size: 16, color: AppColors.secondaryTextStoneGrey),
              const SizedBox(width: 8),
              UText(_period, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5)),
              const SizedBox(width: 4),
              Icon(Icons.expand_more, color: AppColors.secondaryTextStoneGrey, size: 18),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _pill(String label) {
    final selected = _category == label;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() {
          _category = label;
          _selectedBucket = null;
          _selectedWeekday = null;
          _selectedDay = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: UText(label,
              style: TextStyle(
                color: selected ? AppColors.primaryTextOffWhite : AppColors.secondaryTextStoneGrey,
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              )),
        ),
      ),
    );
  }

  void _openPeriodSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText('Select Time Period',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (final p in _periods)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: UText(p, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15)),
                trailing: _period == p ? const Icon(Icons.check, color: Color(0xFF6FBF8E)) : null,
                onTap: () {
                  setState(() {
                    _period = p;
                    _selectedBucket = null;
                    _selectedWeekday = null;
                  });
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    );
  }

  // ── Statistics ────────────────────────────────────────────────────────────
  Widget _buildStatCards(List<_Sess> sessions) {
    final List<(String, String)> stats;
    if (_category == 'Overview') {
      final timed = sessions.where((s) => s.minutes != null).toList();
      final avg = timed.isEmpty ? '—' : _fmtMinutes(timed.fold<int>(0, (a, s) => a + s.minutes!) / timed.length);
      final start = _periodStart;
      final days = _now.difference(start).inDays + 1;
      final perWeek = sessions.length / (days / 7 < 1 ? 1 : days / 7);
      // Two decimals for very low rates, so one session never reads as 0.0.
      final rate = perWeek.toStringAsFixed(perWeek < 1 ? 2 : 1);
      final top = ChartKit.leaders(_weekdayCounts(sessions));
      stats = [
        ('Avg. Duration', avg),
        ('Sessions / Week', rate),
        ('Total Sessions', '${sessions.length}'),
        (
          'Most Active Day',
          top.isEmpty
              ? '—'
              : top.length == 7
                  ? 'All tied'
                  : top.map((i) => _dayShort[i]).join(', ')
        ),
      ];
    } else {
      final rank = _ranking(sessions);
      final String top;
      if (rank.isEmpty) {
        top = '—';
      } else {
        final maxVal = rank.first.value;
        final tied = rank.where((e) => e.value == maxVal).map((e) => e.key).toList();
        top = tied.length > 1 ? '${tied.take(2).join(' · ')} (tie)' : tied.first;
      }
      final label = switch (_category) {
        'Skills' => ('Skills Trained', 'Most Trained Skill'),
        'Exercises' => ('Exercises Trained', 'Most Trained Exercise'),
        _ => ('Locations Trained', 'Most Used Location'),
      };
      stats = [(label.$1, '${rank.length}'), (label.$2, top)];
    }
    return _card(Wrap(spacing: 0, runSpacing: 16, children: [
      for (final s in stats)
        FractionallySizedBox(
          widthFactor: 0.5,
          child: LayoutBuilder(builder: (_, _) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(s.$1, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              const SizedBox(height: 4),
              UText(s.$2,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: s.$2.length > 8 ? 17 : 24,
                    fontWeight: FontWeight.w600,
                  )),
            ]),
          )),
        ),
    ]));
  }

  // ── Training Activity (line chart) ────────────────────────────────────────
  Widget _buildActivityChart(List<_Sess> sessions) {
    final buckets = _buckets;
    final values = [
      for (final b in buckets)
        if (!b.start.isAfter(_now))
          _distinct(sessions.where((s) => !s.at.isBefore(b.start) && s.at.isBefore(b.end))),
    ];
    final per = _period == 'This Month' ? 'day' : 'month';
    final sub = switch (_category) {
      'Skills' => 'Distinct skills you trained each $per.',
      'Exercises' => 'Distinct exercises you trained each $per.',
      'Locations' => 'Distinct locations you trained at each $per.',
      _ => 'How many sessions you trained each $per.',
    };

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Training Activity', sub: sub),
      ActivityLineChart(
        labels: [for (final b in buckets) b.label],
        fullLabels: [for (final b in buckets) b.fullLabel],
        values: values,
        noun: _noun(1),
        selected: _selectedBucket,
        onSelect: (i) => setState(() => _selectedBucket = i),
      ),
    ]));
  }

  // ── Heatmap (one month, own arrows) ───────────────────────────────────────
  Widget _buildHeatmap() {
    final month = _heatMonth;
    final now = _now;
    final isCurrent = month.year == now.year && month.month == now.month;
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Training Activity Heatmap', sub: 'See your training consistency throughout the month.'),
      MonthHeatmap(
        month: month,
        noun: _noun(1),
        countOn: (day) => _distinct(_all.where((s) =>
            s.at.year == day.year && s.at.month == day.month && s.at.day == day.day && !s.at.isAfter(now))),
        selected: _selectedDay,
        onSelect: (day) => setState(() => _selectedDay = day),
        onPrevious: () => setState(() {
          _heatMonth = DateTime(month.year, month.month - 1);
          _selectedDay = null;
        }),
        onNext: isCurrent
            ? null
            : () => setState(() {
                  _heatMonth = DateTime(month.year, month.month + 1);
                  _selectedDay = null;
                }),
      ),
    ]));
  }

  // ── Training Patterns (weekday bars) ──────────────────────────────────────
  Widget _buildPatterns(List<_Sess> sessions) {
    final counts = _weekdayCounts(sessions);
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Training Patterns', trailing: Flexible(child: MostActiveLabel(counts))),
      WeekdayBars(
        counts: counts,
        noun: _noun(1),
        selected: _selectedWeekday,
        onSelect: (i) => setState(() => _selectedWeekday = i),
      ),
    ]));
  }

  // ── Most Trained Skills / Exercises, Most Used Locations ─────────────────
  Widget _buildRankingChart(List<_Sess> sessions) {
    final rank = _ranking(sessions).take(5).toList();
    final title = switch (_category) {
      'Skills' => 'Most Trained Skills',
      'Exercises' => 'Most Trained Exercises',
      _ => 'Most Used Locations',
    };
    final top = rank.isEmpty ? 1 : rank.first.value;
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title(title),
      if (rank.isEmpty)
        UText('Nothing recorded for this period.',
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13))
      else
        for (final e in rank)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: UText(e.key,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5, fontWeight: FontWeight.w500)),
                ),
                UText('${e.value} ${e.value == 1 ? 'session' : 'sessions'}',
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: e.value / top,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceElevated,
                  color: _green,
                ),
              ),
            ]),
          ),
    ]));
  }
}
