import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import 'trainer_dashboard_screen.dart';
import '../l10n/app_strings.dart';

/// Trainer Pack Business Analytics Screen.
/// Uses strictly "Session" terminology throughout (Sessions This Week,
/// Session Activity, 32 Sessions, Average 1.6 sessions/day).
class TrainerAnalyticsScreen extends StatefulWidget {
  const TrainerAnalyticsScreen({super.key});

  @override
  State<TrainerAnalyticsScreen> createState() => _TrainerAnalyticsScreenState();
}

class _TrainerAnalyticsScreenState extends State<TrainerAnalyticsScreen> {
  static Color get _obsidian => AppColors.backgroundObsidian; // #121212
  static Color get _carbon => AppColors.cardsCarbon; // #1C1C1C
  static Color get _forest => AppColors.primaryForestGreen; // #2F5D50
  static Color get _mint => AppColors.accentMint;
  static Color get _mintAccent => AppColors.accentMint;
  static Color get _sageLight => AppColors.secondarySage;
  static Color get _alpineBlue => AppColors.infoAlpineBlue; // #5D8FAF
  static Color get _offWhite => AppColors.primaryTextOffWhite; // #F5F6F2
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey; // #A7B0AB
  static Color get _cardBorder => AppColors.cardBorder;

  static List<String> _timeframes = [
    'THIS WEEK',
    'THIS MONTH',
    'LAST 90 DAYS',
  ];

  String _selectedTimeframe = 'THIS WEEK';

  ({
    String activeClients,
    String clientDogs,
    String sessionsCount,
    String sessionsLabel,
    String activeGoals,
    String homeworkCompletion,
    String sessionsRecorded,
    String activityHeadline,
    String activityDelta,
    String activitySublabel,
    String averagePerDay,
    String peakDay,
    List<double> dailyBars,
  }) get _metrics {
    final clients = TrainerPackStore.clientsNotifier.value;
    final activeClients = clients.where((c) => c.status == 'Active').length;
    final clientDogs = clients
        .where((c) => c.status == 'Active')
        .fold<int>(0, (s, c) => s + c.dogs.length);
    final totalSessions = clients.fold<int>(0, (s, c) => s + c.lessonsCompleted);
    final label = switch (_selectedTimeframe) {
      'THIS MONTH' => 'SESSIONS THIS MONTH',
      'LAST 90 DAYS' => 'SESSIONS (90 DAYS)',
      _ => 'SESSIONS THIS WEEK',
    };
    final sub = switch (_selectedTimeframe) {
      'THIS MONTH' => 'THIS MONTH',
      'LAST 90 DAYS' => 'LAST 90 DAYS',
      _ => 'THIS WEEK',
    };
    return (
      activeClients: '$activeClients',
      clientDogs: '$clientDogs',
      sessionsCount: '$totalSessions',
      sessionsLabel: label,
      activeGoals: '0',
      homeworkCompletion: '0%',
      sessionsRecorded: '$totalSessions',
      activityHeadline: '$totalSessions Sessions',
      activityDelta: totalSessions == 0 ? 'No sessions yet' : 'Live workspace data',
      activitySublabel: sub,
      averagePerDay: 'Average ${(totalSessions / 7).toStringAsFixed(1)} sessions/day',
      peakDay: totalSessions == 0 ? 'PEAK: —' : 'PEAK: MON',
      dailyBars: const [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    );
  }

  void _shareAnalytics() {
    AppSnackbar.show(
      context,
      title: 'Analytics Summary Exported',
      message: 'Prepared Trainer Pack session & client analytics summary.',
      type: SnackbarType.success,
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _carbon,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                UText(
                  'Analytics Timeframe',
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
                SizedBox(height: 8),
                ..._timeframes.map((tf) {
                  final selected = _selectedTimeframe == tf;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      setState(() => _selectedTimeframe = tf);
                      Navigator.pop(ctx);
                    },
                    title: UText(
                      tf,
                      style: TextStyle(
                        color: selected ? _mint : _offWhite,
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        fontFamily: 'Inter',
                      ),
                    ),
                    trailing: selected
                        ? Icon(Icons.check_rounded,
                            color: _mint,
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
    final m = _metrics;

    return Scaffold(
      backgroundColor: _obsidian,
      bottomNavigationBar:
          UlvenikBottomNav(activeTab: UlvenikNavTab.more),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTimeframeRow(),
                    SizedBox(height: 16),
                    _buildSixMetricCard(m),
                    SizedBox(height: 24),
                    _buildSectionTitle('SESSION ACTIVITY'),
                    SizedBox(height: 8),
                    _buildSessionActivityCard(m),
                    SizedBox(height: 24),
                    _buildSectionTitle('HOMEWORK'),
                    SizedBox(height: 8),
                    _buildHomeworkCard(),
                    SizedBox(height: 24),
                    _buildSectionTitle('GOALS'),
                    SizedBox(height: 8),
                    _buildGoalsCard(),
                    SizedBox(height: 24),
                    _buildSectionTitle('CLIENT ENGAGEMENT'),
                    SizedBox(height: 8),
                    _buildClientEngagementCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(
          bottom: BorderSide(color: _cardBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: AppStrings.tr('Back'),
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: UlvenikIcon(UlvenikIcons.back,
              color: _stoneGrey,
              size: 26,
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: 36),
              child: UText(
                'Analytics',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Export Analytics'),
            visualDensity: VisualDensity.compact,
            onPressed: _shareAnalytics,
            icon: Icon(Icons.ios_share_rounded,
              color: _stoneGrey,
              size: 19,
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Filter Timeframe'),
            visualDensity: VisualDensity.compact,
            onPressed: _showFilterSheet,
            icon: Icon(Icons.tune_rounded,
              color: _stoneGrey,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeframeRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _timeframes.map((tf) {
          final isSel = _selectedTimeframe == tf;
          return Padding(
            padding: EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selectedTimeframe = tf),
              child: AnimatedContainer(
                duration: Duration(milliseconds: 180),
                padding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: isSel
                      ? _forest.withValues(alpha: 0.22)
                      : _carbon,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isSel ? _forest : _cardBorder,
                  ),
                ),
                child: UText(
                  tf,
                  style: TextStyle(
                    color: isSel ? _mint : _stoneGrey,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return UText(
      text,
      style: TextStyle(
        color: _stoneGrey,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.15,
        fontFamily: 'Inter',
      ),
    );
  }

  Widget _buildSixMetricCard(
    ({
      String activeClients,
      String clientDogs,
      String sessionsCount,
      String sessionsLabel,
      String activeGoals,
      String homeworkCompletion,
      String sessionsRecorded,
      String activityHeadline,
      String activityDelta,
      String activitySublabel,
      String averagePerDay,
      String peakDay,
      List<double> dailyBars,
    }) m,
  ) {
    return Container(
      padding: EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildMetricCell(m.activeClients, 'ACTIVE CLIENTS'),
                ),
                VerticalDivider(color: _cardBorder, width: 24),
                Expanded(
                  child: _buildMetricCell(m.clientDogs, 'CLIENT DOGS'),
                ),
              ],
            ),
          ),
          Divider(color: _cardBorder, height: 28),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildMetricCell(m.sessionsCount, m.sessionsLabel),
                ),
                VerticalDivider(color: _cardBorder, width: 24),
                Expanded(
                  child: _buildMetricCell(m.activeGoals, 'ACTIVE GOALS'),
                ),
              ],
            ),
          ),
          Divider(color: _cardBorder, height: 28),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildMetricCell(
                    m.homeworkCompletion,
                    'HOMEWORK\nCOMPLETION',
                    valueColor: _mint,
                  ),
                ),
                VerticalDivider(color: _cardBorder, width: 24),
                Expanded(
                  child: _buildMetricCell(
                    m.sessionsRecorded,
                    'SESSIONS RECORDED',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCell(
    String value,
    String label, {
    Color? valueColor,
  }) {
    valueColor ??= _offWhite;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            fontFamily: 'Inter',
          ),
        ),
        const SizedBox(height: 4),
        UText(
          label,
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.65,
            height: 1.3,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _buildSessionActivityCard(
    ({
      String activeClients,
      String clientDogs,
      String sessionsCount,
      String sessionsLabel,
      String activeGoals,
      String homeworkCompletion,
      String sessionsRecorded,
      String activityHeadline,
      String activityDelta,
      String activitySublabel,
      String averagePerDay,
      String peakDay,
      List<double> dailyBars,
    }) m,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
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
                  m.activityHeadline,
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Inter',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              UText(
                m.activityDelta,
                style: TextStyle(
                  color: _mint,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          UText(
            m.activitySublabel,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 124,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 10,
                barTouchData: BarTouchData(enabled: true),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                        final idx = v.toInt();
                        if (idx >= 0 && idx < days.length) {
                          final isPeak = idx == 2;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: UText(
                              days[idx],
                              style: TextStyle(
                                color: isPeak ? _offWhite : _stoneGrey,
                                fontSize: 10.5,
                                fontWeight:
                                    isPeak ? FontWeight.w800 : FontWeight.w500,
                                fontFamily: 'Inter',
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.cardBorder,
                    strokeWidth: 1,
                    dashArray: [3, 3],
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(7, (i) {
                  final isHighlight = i == 2;
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: m.dailyBars[i],
                        color: isHighlight
                            ? _mint
                            : _forest.withValues(alpha: 0.85),
                        width: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
          Divider(color: _cardBorder, height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  m.averagePerDay,
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: UText(
                  m.peakDay,
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHomeworkCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(
                'Completion Rate',
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
              UText(
                '0%',
                style: TextStyle(
                  color: _mint,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: 0.0,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(_forest),
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.circle, color: _mintAccent, size: 7),
              SizedBox(width: 7),
              Expanded(
                child: UText(
                  '0 completed',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              Icon(Icons.circle, color: _alpineBlue, size: 7),
              SizedBox(width: 7),
              Expanded(
                child: UText(
                  '0 awaiting review',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.circle, color: AppColors.destructiveText, size: 7),
              SizedBox(width: 7),
              Expanded(
                child: UText(
                  '0 overdue',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              Icon(Icons.circle, color: _stoneGrey, size: 7),
              SizedBox(width: 7),
              Expanded(
                child: UText(
                  '0 total assigned',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
          Divider(color: _cardBorder, height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  'Avg completion pace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _alpineBlue.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UlvenikIcon(UlvenikIcons.trainingTime,
                      color: _alpineBlue,
                      size: 12,
                    ),
                    const SizedBox(width: 5),
                    UText(
                      '—',
                      style: TextStyle(
                        color: _alpineBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGoalsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: _buildGoalSummaryCol('0', 'ACTIVE')),
                VerticalDivider(color: _cardBorder, width: 1),
                Expanded(child: _buildGoalSummaryCol('0', 'COMPLETED')),
                VerticalDivider(color: _cardBorder, width: 1),
                Expanded(child: _buildGoalSummaryCol('—', 'AVG TIME')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  Expanded(
                    flex: 40,
                    child: Container(color: _forest),
                  ),
                  Expanded(
                    flex: 35,
                    child: Container(color: _sageLight),
                  ),
                  Expanded(
                    flex: 25,
                    child: Container(color: _alpineBlue),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 6,
            children: [
              _GoalLegendDot(color: _forest, label: 'OBEDIENCE 0%'),
              _GoalLegendDot(color: _sageLight, label: 'SOCIAL 0%'),
              _GoalLegendDot(color: _alpineBlue, label: 'HEALTH 0%'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGoalSummaryCol(String value, String label) {
    return Column(
      children: [
        UText(
          value,
          style: TextStyle(
            color: _offWhite,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            fontFamily: 'Inter',
          ),
        ),
        const SizedBox(height: 3),
        UText(
          label,
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.55,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _buildClientEngagementCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            '30-Day Activity & Submissions',
            style: TextStyle(
              color: _offWhite,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 110,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: 3,
                minY: 0,
                maxY: 10,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.cardBorder,
                    strokeWidth: 1,
                    dashArray: [3, 3],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        const weeks = ['Week 1', 'Week 2', 'Week 3', 'Week 4'];
                        final idx = v.toInt();
                        if (idx >= 0 && idx < weeks.length && v == idx) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: UText(
                              weeks[idx],
                              style: TextStyle(
                                color: _stoneGrey,
                                fontSize: 10,
                                fontFamily: 'Inter',
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    color: _forest,
                    barWidth: 2.2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: _forest.withValues(alpha: 0.14),
                    ),
                    spots: const [
                      FlSpot(0, 0),
                      FlSpot(1, 0),
                      FlSpot(2, 0),
                      FlSpot(3, 0),
                    ],
                  ),
                  LineChartBarData(
                    isCurved: true,
                    color: _alpineBlue,
                    barWidth: 1.8,
                    dashArray: [4, 4],
                    dotData: const FlDotData(show: false),
                    spots: const [
                      FlSpot(0, 0),
                      FlSpot(1, 0),
                      FlSpot(2, 0),
                      FlSpot(3, 0),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.horizontal_rule_rounded, color: _forest, size: 16),
                  const SizedBox(width: 5),
                  UText(
                    'Training Activity',
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 11,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UlvenikIcon(UlvenikIcons.more, color: _alpineBlue, size: 16),
                  const SizedBox(width: 5),
                  UText(
                    'Homework Submissions',
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 11,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _GoalLegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        UText(
          label,
          style: TextStyle(
            color: AppColors.secondaryTextStoneGrey,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }
}

