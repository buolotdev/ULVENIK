import 'package:flutter/material.dart';
import '../data/sc_store.dart';
import '../theme/app_colors.dart';
import '../widgets/health_chart.dart';
import '../widgets/chart_kit.dart';
import '../widgets/health_ui.dart';
import '../widgets/period_sheet.dart';
import '../widgets/ulvenik_icon.dart';
import 'sc_record_session_screen.dart';
import 'sc_session_details_screen.dart';
import '../l10n/app_strings.dart';

Color get _green => AppColors.primaryForestGreen;
Color get _charcoal => AppColors.surfaceElevated;
const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// How a group of sessions is counted: Overview counts each session once;
/// Activities counts each distinct activity once per grouping.
typedef _Count = int Function(List<SCSession> group);
int _sessionCount(List<SCSession> g) => g.length;
int _distinctActivities(List<SCSession> g) => {for (final s in g) ...s.entries.map((e) => e.activityId)}.length;

/// Dog › S&C › analytics: Overview | Activities | Progress. Everything is
/// calculated from the selected dog's saved S&C sessions; nothing is invented.
class SCAnalytics extends StatefulWidget {
  final String dogName;
  const SCAnalytics({super.key, required this.dogName});

  @override
  State<SCAnalytics> createState() => _SCAnalyticsState();
}

class _SCAnalyticsState extends State<SCAnalytics> {
  static const _tabs = ['Overview', 'Activities', 'Progress'];
  final _store = SCStore.instance;
  String _tab = 'Overview';
  String _period = 'This Year';
  late DateTime _heatMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDay;
  int? _selectedWeekday;
  int? _selectedBucket;

  // Progress selection
  String? _progressActivity;
  SCMeasure? _progressMeasure;
  String? _progressUnit;

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  List<SCSession> get _all => _store.sessions(widget.dogName);

  List<SCSession> get _inPeriod {
    final from = periodStart(_period);
    return _all.where((s) => from == null || !s.at.isBefore(from)).toList();
  }

  Future<void> _pickPeriod() async {
    final p = await showPeriodSheet(context, _period);
    if (p != null) {
      setState(() {
        _period = p;
        _selectedBucket = null;
        _selectedWeekday = null;
      });
    }
  }

  Widget _periodPill() => Align(
        alignment: Alignment.centerRight,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _pickPeriod,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              UlvenikIcon(UlvenikIcons.calendar, size: 15, color: AppColors.secondaryTextStoneGrey),
              const SizedBox(width: 6),
              UText(_period,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13, fontWeight: FontWeight.w500)),
              Icon(Icons.keyboard_arrow_down, size: 18, color: AppColors.secondaryTextStoneGrey),
            ]),
          ),
        ),
      );

  Widget _stat(String label, String value) => Expanded(
        child: HealthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              const SizedBox(height: 8),
              UText(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _card(String title, Widget child, {Widget? trailing, String? subtitle}) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: HealthCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: UText(title,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              ?trailing,
            ]),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            child,
          ]),
        ),
      );

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: UText(text, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
        ),
      );

  // ── Line chart over time ────────────────────────────────────────────────
  List<(String, String, int)> _buckets(List<SCSession> sessions, _Count count) {
    final now = DateTime.now();
    final out = <(String, String, int)>[];
    if (_period == 'This Month') {
      for (var d = 1; d <= now.day; d++) {
        final g = sessions.where((s) => s.at.year == now.year && s.at.month == now.month && s.at.day == d).toList();
        out.add(('$d', '$d ${_monthLong[now.month - 1]}', count(g)));
      }
      return out;
    }
    var start = periodStart(_period) ?? (_all.isEmpty ? DateTime(now.year, now.month) : _all.last.at);
    start = DateTime(start.year, start.month);
    for (var m = start; !m.isAfter(DateTime(now.year, now.month)); m = DateTime(m.year, m.month + 1)) {
      final g = sessions.where((s) => s.at.year == m.year && s.at.month == m.month).toList();
      out.add((_monthShort[m.month - 1], '${_monthLong[m.month - 1]} ${m.year}', count(g)));
    }
    return out;
  }

  Widget _line(String title, String subtitle, _Count count, String noun) {
    final b = _buckets(_inPeriod, count);
    final now = DateTime.now();
    return _card(
      title,
      b.any((e) => e.$3 > 0)
          ? ActivityLineChart(
              // A year view always shows all twelve months.
              labels: [
                for (final e in b) e.$1,
                if (_period == 'This Year')
                  for (var m = now.month; m < 12; m++) _monthShort[m],
              ],
              fullLabels: [for (final e in b) e.$2],
              values: [for (final e in b) e.$3],
              noun: noun,
              selected: _selectedBucket,
              onSelect: (i) => setState(() => _selectedBucket = i),
            )
          : _empty('No sessions in this period.'),
      subtitle: subtitle,
    );
  }

  // ── One-month heatmap ───────────────────────────────────────────────────
  Widget _heatmap(String title, _Count count, String noun) {
    final month = _heatMonth;
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    return _card(
      title,
      MonthHeatmap(
        month: month,
        noun: noun,
        countOn: (day) => count(_all
            .where((s) => s.at.year == day.year && s.at.month == day.month && s.at.day == day.day)
            .toList()),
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
    );
  }

  // ── Weekday patterns ────────────────────────────────────────────────────
  Widget _patterns(String title, _Count count, String noun) {
    final sessions = _inPeriod;
    final counts = [for (var w = 1; w <= 7; w++) count(sessions.where((s) => s.at.weekday == w).toList())];
    return _card(
      title,
      WeekdayBars(
        counts: counts,
        noun: noun,
        selected: _selectedWeekday,
        onSelect: (i) => setState(() => _selectedWeekday = i),
      ),
      trailing: Flexible(child: MostActiveLabel(counts)),
    );
  }

  // ── Tabs ────────────────────────────────────────────────────────────────
  String get _per => _period == 'This Month' ? 'day' : 'month';

  Widget _overview() {
    final s = _inPeriod;
    final timed = s.where((e) => e.durationSeconds != null);
    final total = timed.fold<int>(0, (a, e) => a + e.durationSeconds!);
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _stat('Total S&C Sessions', '${s.length}'),
          const SizedBox(width: 10),
          _stat('Total Duration', timed.isEmpty ? 'Not recorded' : scDurationSeconds(total)),
        ]),
      ),
      _line('S&C Activity', 'How many S&C sessions you recorded each $_per.', _sessionCount, 'session'),
      _heatmap('S&C Session Heatmap', _sessionCount, 'session'),
      _patterns('S&C Training Patterns', _sessionCount, 'session'),
    ]);
  }

  Widget _activities() {
    final s = _inPeriod;
    final per = <String, ({String name, int sessions})>{};
    for (final sess in s) {
      for (final id in {for (final e in sess.entries) e.activityId}) {
        final name = sess.entries.firstWhere((e) => e.activityId == id).activityName;
        per[id] = (name: name, sessions: (per[id]?.sessions ?? 0) + 1);
      }
    }
    final ranked = per.values.toList()..sort((a, b) => b.sessions.compareTo(a.sessions));
    final maxS = ranked.isEmpty ? 1 : ranked.first.sessions;
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _stat('Activities Trained', '${per.length}'),
          const SizedBox(width: 10),
          _stat(
            'Most Trained Activity',
            ranked.isEmpty
                ? 'Not recorded'
                : () {
                    final maxVal = ranked.first.sessions;
                    final tied = ranked
                        .where((r) => r.sessions == maxVal)
                        .map((r) => r.name)
                        .toList();
                    return tied.length > 1
                        ? '${tied.take(2).join(' · ')} (tie)'
                        : tied.first;
                  }(),
          ),
        ]),
      ),
      _line('S&C Activity', 'Distinct activities trained each $_per.', _distinctActivities, 'activity'),
      _heatmap('S&C Activity Heatmap', _distinctActivities, 'activity'),
      _patterns('S&C Training Patterns', _distinctActivities, 'activity'),
      _card(
        'Most Trained Activities',
        ranked.isEmpty
            ? _empty('No activities in this period.')
            : Column(children: [
                for (final r in ranked.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      SizedBox(
                        width: 96,
                        child: UText(r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: r.sessions / maxS,
                            minHeight: 12,
                            backgroundColor: _charcoal,
                            valueColor: AlwaysStoppedAnimation(_green),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      UText('${r.sessions}',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                    ]),
                  ),
              ]),
        subtitle: 'Sessions per activity',
      ),
    ]);
  }

  Widget _dropdown<T>({required String label, required T? value, required List<(T, String)> items, required ValueChanged<T?> onChanged}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: UText(label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            isExpanded: true,
            value: value,
            dropdownColor: AppColors.cardsCarbon,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            icon: Icon(Icons.keyboard_arrow_down, color: AppColors.secondaryTextStoneGrey),
            selectedItemBuilder: (_) => [
              for (final i in items) Align(alignment: Alignment.centerLeft, child: UText(i.$2)),
            ],
            items: [
              for (final i in items)
                DropdownMenuItem<T>(
                  value: i.$1,
                  child: Row(children: [
                    Expanded(
                      child: UText(i.$2,
                          style: TextStyle(color: i.$1 == value ? _green : AppColors.primaryTextOffWhite)),
                    ),
                    if (i.$1 == value) Icon(Icons.check, size: 18, color: _green),
                  ]),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    ]);
  }

  Widget _progress() {
    final dog = widget.dogName;
    final activities = [..._store.activities(dog), ..._store.activities(dog, archived: true)];
    SCActivity? activity;
    for (final a in activities) {
      if (a.id == _progressActivity) activity = a;
    }
    activity ??= activities.isEmpty ? null : activities.first;

    Widget emptyState(String? preselect) => HealthCard(
          child: Column(children: [
            const SizedBox(height: 8),
            UText('No Progress Data Yet',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            UText('Record your first S&C session to start tracking progress.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5, height: 1.4)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Record S&C Session',
              icon: UlvenikIcons.recordSession,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SCRecordSessionScreen(dogName: dog, activityId: preselect)),
              ),
            ),
          ]),
        );

    if (activity == null) return emptyState(null);

    // Every reading recorded for this activity, from saved sessions only.
    final from = periodStart(_period);
    final readings = <({SCSession session, SCMeasure measure, SCValue value})>[];
    for (final s in _all) {
      for (final e in s.entries.where((e) => e.activityId == activity!.id)) {
        e.values.forEach((m, v) => readings.add((session: s, measure: m, value: v)));
      }
    }
    final measures = [for (final m in SCMeasure.values) if (readings.any((r) => r.measure == m)) m];
    final measure = measures.contains(_progressMeasure) ? _progressMeasure : (measures.isEmpty ? null : measures.first);

    // Compatible units are converted to the selected one for comparison; the
    // saved records keep what was entered. Unlike measures are never combined.
    final ofMeasure = readings.where((r) => r.measure == measure).toList()
      ..sort((a, b) => a.session.at.compareTo(b.session.at));
    final units = {for (final r in ofMeasure) r.value.unit}.toList();
    final unit = units.contains(_progressUnit) ? _progressUnit : (units.isEmpty ? null : ofMeasure.last.value.unit);
    final pts = ofMeasure
        .where((r) => scConvert(r.value, unit ?? '') != null && (from == null || !r.session.at.isBefore(from)))
        .toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _dropdown<String>(
        label: 'Activity',
        value: activity.id,
        items: [for (final a in activities) (a.id, a.name)],
        onChanged: (v) => setState(() {
          _progressActivity = v;
          _progressMeasure = null;
          _progressUnit = null;
        }),
      ),
      if (measures.isNotEmpty) ...[
        const SizedBox(height: 12),
        _dropdown<SCMeasure>(
          label: 'Measurement',
          value: measure,
          items: [for (final m in measures) (m, m.label)],
          onChanged: (v) => setState(() {
            _progressMeasure = v;
            _progressUnit = null;
          }),
        ),
      ],
      if (units.length > 1) ...[
        const SizedBox(height: 12),
        _dropdown<String>(
          label: 'Unit',
          value: unit,
          items: [for (final u in units) (u, u.isEmpty ? 'No unit' : u)],
          onChanged: (v) => setState(() => _progressUnit = v),
        ),
      ],
      const SizedBox(height: 14),
      if (pts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: UText(
              '${activity.name} · ${context.tr(measure!.label)}${(unit ?? '').isEmpty ? '' : ' ($unit)'}',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      if (pts.isEmpty)
        emptyState(activity.id)
      else
        HealthCard(
          padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
          child: SizedBox(
            height: 200,
            child: TrendChart(
              wholeNumbers: measure == SCMeasure.reps || measure == SCMeasure.sets,
              evenSpacing: true,
              points: [for (final r in pts) TrendPoint(r.session.at, scConvert(r.value, unit ?? '')!)],
              format: (v) => scFormatValue(SCValue(double.parse(v.toStringAsFixed(3)), unit ?? '')),
              onPointTap: (i) {
                final r = pts[i];
                final a = activity!;
                showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: AppColors.cardsCarbon,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                  builder: (ctx) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        UText(scFormatValue(r.value),
                            style: TextStyle(
                                color: AppColors.primaryTextOffWhite, fontSize: 24, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        UText('${a.name} · ${r.measure.label}',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                        UText('${fmtDate(r.session.at)} · ${fmtTime(r.session.at)}',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                        const SizedBox(height: 18),
                        PrimaryButton(
                          label: 'Open Session',
                          onPressed: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => SCSessionDetailsScreen(dogName: dog, sessionId: r.session.id)),
                            );
                          },
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionLabel('S&C Analytics'),
        ChoiceRow(options: _tabs, value: _tab, onChanged: (v) => setState(() => _tab = v)),
        const SizedBox(height: 12),
        _periodPill(),
        const SizedBox(height: 4),
        switch (_tab) {
          'Activities' => _activities(),
          'Progress' => Padding(padding: const EdgeInsets.only(top: 8), child: _progress()),
          _ => _overview(),
        },
      ]),
    );
  }
}
