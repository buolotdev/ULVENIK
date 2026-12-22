import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'chart_kit.dart';
import 'health_ui.dart';
import '../l10n/app_strings.dart';

class TrendPoint {
  final DateTime date;
  final double value;
  const TrendPoint(this.date, this.value);
}

const kTrendFilters = ['Lifetime', 'This Year', 'Last 6 Months', 'This Month'];

List<TrendPoint> filterTrend(List<TrendPoint> pts, String filter) {
  final now = DateTime.now();
  DateTime? from;
  switch (filter) {
    case 'This Year':
      from = DateTime(now.year);
    case 'Last 6 Months':
      from = DateTime(now.year, now.month - 6, now.day);
    case 'This Month':
      from = DateTime(now.year, now.month);
    default:
      from = null;
  }
  final l = pts.where((p) => from == null || !p.date.isBefore(from)).toList();
  l.sort((a, b) => a.date.compareTo(b.date));
  return l;
}

/// Line chart over dated points. Tap a point to see its exact value and date.
/// With [compact] it is a small non-interactive preview.
class TrendChart extends StatefulWidget {
  final List<TrendPoint> points;
  final bool compact;
  final double? minY;
  final double? maxY;
  final String Function(double) format;
  final ValueChanged<int>? onPointTap; // index into the (date-sorted) points
  /// Ticks fall on whole numbers only (counts such as repetitions and sets).
  final bool wholeNumbers;
  /// One evenly spaced slot per reading, so same-day readings stay apart and
  /// no in-between dates are invented.
  final bool evenSpacing;
  const TrendChart({
    super.key,
    required this.points,
    required this.format,
    this.compact = false,
    this.minY,
    this.maxY,
    this.onPointTap,
    this.wholeNumbers = false,
    this.evenSpacing = false,
  });

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final pts = [...widget.points]..sort((a, b) => a.date.compareTo(b.date));
    if (pts.isEmpty) return const SizedBox.shrink();
    final compact = widget.compact;
    final evenSpacing = widget.evenSpacing;
    final minY = widget.minY;
    final maxY = widget.maxY;
    final wholeNumbers = widget.wholeNumbers;
    final format = widget.format;
    final t0 = pts.first.date.millisecondsSinceEpoch.toDouble();
    final t1 = pts.last.date.millisecondsSinceEpoch.toDouble();
    final span = (t1 - t0) <= 0 ? 1.0 : (t1 - t0);
    final spots = [
      for (var i = 0; i < pts.length; i++)
        FlSpot(
          pts.length == 1
              ? 0.5
              : evenSpacing
                  ? i / (pts.length - 1)
                  : (pts[i].date.millisecondsSinceEpoch - t0) / span,
          pts[i].value,
        ),
    ];
    final vals = pts.map((p) => p.value);
    var lo = minY ?? (vals.reduce((a, b) => a < b ? a : b) - 1);
    var hi = maxY ?? (vals.reduce((a, b) => a > b ? a : b) + 1);
    double? step;
    if (wholeNumbers) {
      lo = lo < 0 ? 0 : lo.floorToDouble();
      step = ((hi - lo) / 4).ceilToDouble().clamp(1, double.infinity);
      hi = lo + (((hi - lo) / step).ceil() * step);
    }

    // Date labels sit under readings; a repeated date shows the time instead.
    final every = (pts.length / 5).ceil().clamp(1, 9999);
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    String slotLabel(int i) {
      final d = pts[i].date;
      final shared = pts.where((p) => sameDay(p.date, d)).length > 1;
      return shared ? '${fmtShort(d)}\n${fmtTime(d)}' : fmtShort(d);
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: 1,
        minY: lo,
        maxY: hi,
        gridData: FlGridData(
          show: !compact,
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: ChartKit.gridLine,
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: !compact,
              reservedSize: 50,
              interval: step,
              getTitlesWidget: (v, m) => v == m.min || v == m.max
                  ? const SizedBox.shrink()
                  : Text(format(v),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: ChartKit.axisStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: !compact,
              reservedSize: evenSpacing ? 34 : 24,
              interval: evenSpacing && pts.length > 1 ? 1 / (pts.length - 1) : 0.5,
              getTitlesWidget: (v, m) {
                if (pts.length == 1) {
                  return v == 0.5
                      ? UText(fmtShort(pts.first.date),
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 10))
                      : const SizedBox.shrink();
                }
                if (evenSpacing) {
                  final i = (v * (pts.length - 1)).round();
                  if (i < 0 || i >= pts.length || i % every != 0 || (i / (pts.length - 1) - v).abs() > 0.001) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: m,
                    space: 4,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(m, distanceFromEdge: 0),
                    child: UText(slotLabel(i),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 9.5)),
                  );
                }
                final d = DateTime.fromMillisecondsSinceEpoch((t0 + span * v).round());
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: UText(fmtShort(d),
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 10)),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          enabled: !compact,
          handleBuiltInTouches: false,
          touchCallback: (event, response) {
            final spots = response?.lineBarSpots;
            if (event is FlTapUpEvent) {
              if (spots != null && spots.isNotEmpty) {
                final idx = spots.first.spotIndex;
                setState(() => _selectedIndex = idx);
                widget.onPointTap?.call(idx);
              } else if (_selectedIndex != null) {
                setState(() => _selectedIndex = null);
              }
            } else if (event is FlPanUpdateEvent && spots != null && spots.isNotEmpty) {
              final idx = spots.first.spotIndex;
              if (_selectedIndex != idx) {
                setState(() => _selectedIndex = idx);
              }
            }
          },
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => ChartKit.tooltipColor,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${format(s.y)}\n${fmtDate(pts[s.spotIndex].date)}'
                  '${evenSpacing ? ' · ${fmtTime(pts[s.spotIndex].date)}' : ''}',
                  ChartKit.tooltipStyle,
                ),
            ],
          ),
        ),
        showingTooltipIndicators: !compact &&
                _selectedIndex != null &&
                _selectedIndex! < spots.length
            ? [
                ShowingTooltipIndicators([
                  LineBarSpot(
                    LineChartBarData(
                      spots: spots,
                      isCurved: !compact && pts.length > 2,
                      color: AppColors.primaryForestGreen,
                      barWidth: compact ? 2 : 2.5,
                      dotData: FlDotData(
                        show: !compact || pts.length == 1,
                        getDotPainter: (a, b, c, d) => ChartKit.dot(),
                      ),
                      belowBarData: ChartKit.areaFill,
                    ),
                    0,
                    spots[_selectedIndex!],
                  ),
                ])
              ]
            : const [],
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: !compact && pts.length > 2,
            color: AppColors.primaryForestGreen,
            barWidth: compact ? 2 : 2.5,
            dotData: FlDotData(
              show: !compact || pts.length == 1,
              getDotPainter: (a, b, c, d) => ChartKit.dot(),
            ),
            belowBarData: ChartKit.areaFill,
          ),
        ],
      ),
    );
  }
}

class TrendFilterBar extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const TrendFilterBar({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ChoiceRow(options: kTrendFilters, value: value, onChanged: onChanged),
    );
  }
}
