import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';

/// Shared graph design for the Training and S&C analytics (SC-016). Only
/// presentation lives here; every number is calculated by the caller.
class ChartKit {
  ChartKit._();

  static const moss = Color(0xFF7E9F6A);

  /// Calendar colours: charcoal for 0, then muted, medium and strong green.
  static Color heatColor(int n) {
    if (n <= 0) return AppColors.surfaceElevated;
    if (n == 1) return const Color(0xFF2F5D50);
    if (n == 2) return const Color(0xFF47896F);
    return const Color(0xFF7FD0A4);
  }

  static Color heatTextColor(int n) {
    if (n <= 0) return AppColors.primaryTextOffWhite;
    return n >= 3 ? const Color(0xFF0E1F17) : Colors.white;
  }

  /// "1 session", "2 sessions", "1 activity", "0 activities".
  static String count(int n, String singular) {
    final plural = singular.endsWith('y') ? '${singular.substring(0, singular.length - 1)}ies' : '${singular}s';
    return '$n ${n == 1 ? singular : plural}';
  }

  /// Indexes of the highest weekday(s); empty when nothing was recorded.
  static List<int> leaders(List<int> counts) {
    final best = counts.fold<int>(0, (m, v) => v > m ? v : m);
    if (best == 0) return const [];
    return [
      for (var i = 0; i < counts.length; i++)
        if (counts[i] == best) i
    ];
  }

  // One look for every graph: gridlines, markers, bars and tooltips.
  static FlLine gridLine(double _) => FlLine(color: AppColors.cardBorder, strokeWidth: 0.6);
  static Color get tooltipColor => AppColors.backgroundObsidian;
  static TextStyle get tooltipStyle =>
      TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12, fontWeight: FontWeight.w600);
  static FlDotCirclePainter dot({bool selected = false}) => FlDotCirclePainter(
        radius: selected ? 5 : 3,
        color: selected ? moss : AppColors.cardsCarbon,
        strokeWidth: 2,
        strokeColor: AppColors.primaryForestGreen,
      );
  static BarAreaData get areaFill =>
      BarAreaData(show: true, color: AppColors.primaryForestGreen.withValues(alpha: 0.12));

  static TextStyle get axisStyle => TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 9.5);
  static TextStyle get detailStyle =>
      TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13, fontWeight: FontWeight.w600);
}

/// Counts over time. [labels] covers the whole range (a full year shows all
/// twelve months); [values] may be shorter when later periods are still ahead.
class ActivityLineChart extends StatelessWidget {
  final List<String> labels;
  final List<String> fullLabels;
  final List<int> values;
  final String noun;
  final int? selected;
  final ValueChanged<int> onSelect;
  const ActivityLineChart({
    super.key,
    required this.labels,
    required this.fullLabels,
    required this.values,
    required this.noun,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<int>(0, (m, v) => v > m ? v : m);
    final step = maxV <= 4 ? 1 : (maxV / 4).ceil();
    final top = ((maxV ~/ step) + 1) * step;
    // Up to 12 labels are all shown; longer ranges (days) are thinned evenly.
    final every = labels.length <= 12 ? 1 : (labels.length / 7).ceil();
    final sel = selected != null && selected! < values.length ? selected : null;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 180,
        child: LineChart(LineChartData(
          // Half a step of room at each end, so the first and last labels sit
          // under their points instead of being pushed into their neighbours.
          minX: -0.45,
          maxX: (labels.length - 1).clamp(1, 9999) + 0.45,
          minY: 0,
          maxY: top.toDouble(),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: step.toDouble(),
            getDrawingHorizontalLine: ChartKit.gridLine,
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: step.toDouble(),
                getTitlesWidget: (v, m) => v == v.roundToDouble()
                    ? Text('${v.round()}', maxLines: 1, softWrap: false, style: ChartKit.axisStyle)
                    : const SizedBox.shrink(),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (v, m) {
                  final i = v.round();
                  if (v != v.roundToDouble() || i < 0 || i >= labels.length || i % every != 0) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: m,
                    space: 6,
                    child: UText(labels[i], style: ChartKit.axisStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchCallback: (event, resp) {
              final spots = resp?.lineBarSpots;
              if (event is FlTapUpEvent && spots != null && spots.isNotEmpty) onSelect(spots.first.spotIndex);
            },
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => ChartKit.tooltipColor,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${fullLabels[s.spotIndex]}\n${ChartKit.count(values[s.spotIndex], noun)}',
                    ChartKit.tooltipStyle,
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i].toDouble())],
              isCurved: false,
              color: AppColors.primaryForestGreen,
              barWidth: 2.5,
              dotData: FlDotData(
                checkToShowDot: (spot, _) => values.length <= 14 || spot.y > 0 || spot.x.toInt() == sel,
                getDotPainter: (spot, _, _, _) => ChartKit.dot(selected: spot.x.toInt() == sel),
              ),
              belowBarData: ChartKit.areaFill,
            ),
          ],
        )),
      ),
      const SizedBox(height: 10),
      UText(
        sel == null ? 'Tap a point for details' : '${fullLabels[sel]} · ${ChartKit.count(values[sel], noun)}',
        style: ChartKit.detailStyle,
      ),
    ]);
  }
}

/// One month with its own arrows. Selecting a day outlines it without
/// changing the count colour.
class MonthHeatmap extends StatelessWidget {
  final DateTime month;
  final int Function(DateTime day) countOn;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final String noun;
  const MonthHeatmap({
    super.key,
    required this.month,
    required this.countOn,
    required this.selected,
    required this.onSelect,
    required this.onPrevious,
    required this.onNext,
    required this.noun,
  });

  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = month.weekday - 1; // Monday first
    final rows = ((lead + daysInMonth) / 7).ceil();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sel = selected != null && selected!.year == month.year && selected!.month == month.month ? selected : null;
    final plural = ChartKit.count(0, noun).substring(2);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        IconButton(
          tooltip: AppStrings.tr('Previous month'),
          visualDensity: VisualDensity.compact,
          onPressed: onPrevious,
          icon: Icon(Icons.chevron_left, color: AppColors.primaryTextOffWhite),
        ),
        Expanded(
          child: UText('${AppStrings.monthLong(month.month)} ${month.year}',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          tooltip: AppStrings.tr('Next month'),
          visualDensity: VisualDensity.compact,
          onPressed: onNext,
          icon: Icon(Icons.chevron_right,
              color: onNext == null ? AppColors.cardBorder : AppColors.primaryTextOffWhite),
        ),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (final d in _days) Expanded(child: Center(child: UText(d, style: ChartKit.axisStyle))),
      ]),
      const SizedBox(height: 6),
      for (var r = 0; r < rows; r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            for (var c = 0; c < 7; c++)
              Expanded(
                child: Builder(builder: (_) {
                  final dayNum = r * 7 + c - lead + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) return const SizedBox(height: 36);
                  final day = DateTime(month.year, month.month, dayNum);
                  final future = day.isAfter(today);
                  final n = future ? 0 : countOn(day);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: InkWell(
                      key: ValueKey('heat-${month.year}-${month.month}-$dayNum'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: future ? null : () => onSelect(day),
                      child: Container(
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ChartKit.heatColor(n),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: sel == day ? AppColors.primaryTextOffWhite : Colors.transparent, width: 1.5),
                        ),
                        child: UText('$dayNum',
                            style: TextStyle(
                              color: future ? AppColors.secondaryTextStoneGrey : ChartKit.heatTextColor(n),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            )),
                      ),
                    ),
                  );
                }),
              ),
          ]),
        ),
      const SizedBox(height: 6),
      UText(
        sel == null
            ? 'Tap a day for details'
            : '${sel.day} ${AppStrings.monthLong(sel.month)} ${sel.year} · ${ChartKit.count(countOn(sel), noun)}',
        style: ChartKit.detailStyle,
      ),
      const SizedBox(height: 10),
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 8, spacing: 12, children: [
        UText('${plural.toUpperCase()} PER DAY',
            style: TextStyle(
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6)),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final k in const [(0, '0'), (1, '1'), (2, '2'), (3, '3+')]) ...[
            Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(color: ChartKit.heatColor(k.$1), borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 4),
            UText(k.$2, style: ChartKit.axisStyle),
            const SizedBox(width: 10),
          ],
        ]),
      ]),
    ]);
  }
}

/// "Most active day: Friday" with the day(s) in moss green; ties are named.
class MostActiveLabel extends StatelessWidget {
  final List<int> counts;
  const MostActiveLabel(this.counts, {super.key});

  static const _long = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final top = ChartKit.leaders(counts);
    final muted = TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5);
    if (top.isEmpty) return UText('No training activity', style: muted);
    final names = top.length == 1
        ? AppStrings.tr(_long[top.first])
        : top.map((i) => AppStrings.tr(_short[i])).join(', ');
    return Text.rich(
      TextSpan(style: muted, children: [
        TextSpan(text: '${AppStrings.tr(top.length == 1 ? 'Most active day' : 'Tied most active')}: '),
        TextSpan(text: names, style: const TextStyle(color: ChartKit.moss, fontWeight: FontWeight.w700)),
      ]),
      textAlign: TextAlign.right,
    );
  }
}

/// Seven bars, Monday first. Leading day(s) are moss green, the others
/// neutral; a selected bar gets an outline and keeps its fill.
class WeekdayBars extends StatelessWidget {
  final List<int> counts;
  final String noun;
  final int? selected;
  final ValueChanged<int> onSelect;
  const WeekdayBars({super.key, required this.counts, required this.noun, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = ChartKit.leaders(counts);
    final best = top.isEmpty ? 0 : counts[top.first];
    final neutral = AppColors.secondaryTextStoneGrey.withValues(alpha: 0.35);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 170,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Semantics(
                button: true,
                label: '${MostActiveLabel._long[i]}: ${ChartKit.count(counts[i], noun)}',
                child: GestureDetector(
                  key: ValueKey('weekday-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    UText('${counts[i]}', style: ChartKit.axisStyle),
                    const SizedBox(height: 4),
                    Expanded(
                      child: FractionallySizedBox(
                        heightFactor: best == 0 ? 0.03 : (counts[i] / best).clamp(0.03, 1.0),
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          key: ValueKey('bar-$i'),
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: top.contains(i) ? ChartKit.moss : neutral,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                            border: i == selected
                                ? Border.all(color: AppColors.primaryTextOffWhite, width: 1.2)
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    UText(MostActiveLabel._short[i],
                        style: TextStyle(
                          color: top.contains(i) ? ChartKit.moss : AppColors.secondaryTextStoneGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        )),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      UText(
        selected == null
            ? 'Tap a bar for details'
            : '${MostActiveLabel._long[selected!]} · ${ChartKit.count(counts[selected!], noun)}',
        style: ChartKit.detailStyle,
      ),
    ]);
  }
}
