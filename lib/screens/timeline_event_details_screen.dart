import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import 'session_details_screen.dart';
import 'vet_visits_screen.dart';
import '../l10n/app_strings.dart';

/// Event Variant (Batch 6 - Lines 174 & 175)
enum TimelineEventVariant { training, health }

/// Timeline Event Details Screen
/// Supports both:
/// 1. Training Session variant (Figma Image 1)
/// 2. Health Record variant (Figma Image 2)
class TimelineEventDetailsScreen extends StatefulWidget {
  final TimelineEventVariant initialVariant;
  final String? eventId;
  final String? initialTitle;
  final String? initialDog;

  const TimelineEventDetailsScreen({
    super.key,
    this.initialVariant = TimelineEventVariant.training,
    this.eventId,
    this.initialTitle,
    this.initialDog,
  });

  @override
  State<TimelineEventDetailsScreen> createState() =>
      _TimelineEventDetailsScreenState();
}

class _TimelineEventDetailsScreenState extends State<TimelineEventDetailsScreen>
    with SingleTickerProviderStateMixin {
  // ─── Design Tokens ──────────────────────────────────────────────────────────
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _surfaceVariant => AppColors.cardsCarbon;
  static Color get _surfaceDim => AppColors.backgroundObsidian;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _mint => AppColors.accentMint;
  static Color get _forest => AppColors.primaryForestGreen;
  static Color get _alpineBlue => AppColors.infoAlpineBlue;
  static Color get _error => AppColors.destructiveText;
  static Color get _secondary => AppColors.secondarySage;

  // ─── Media Assets ──────────────────────────────────────────────────────────
  static const String _trainingPhotoUrl = 'assets/images/photo_viewer_1.jpg';

  static const String _videoThumbUrl = 'assets/images/video_viewer_thumb.jpg';

  static const String _healthCertPhotoUrl = 'assets/images/image_editor_sample.jpg';

  // ─── State ─────────────────────────────────────────────────────────────────
  late TimelineEventVariant _variant;
  bool _isStarFavorite = false;
  bool _showGraph = true;
  String _selectedTelemetryMetric = 'HEART RATE'; // 'HEART RATE', 'SPEED', 'WORK LOAD'

  // Chart Animation
  late AnimationController _chartAnimController;
  late Animation<double> _chartAnim;

  @override
  void initState() {
    super.initState();
    _variant = widget.initialVariant;
    if (_variant == TimelineEventVariant.health) {
      _isStarFavorite = true;
    }

    _chartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _chartAnim = CurvedAnimation(
      parent: _chartAnimController,
      curve: Curves.easeOutCubic,
    );
    _chartAnimController.forward();
  }

  @override
  void dispose() {
    _chartAnimController.dispose();
    super.dispose();
  }

  void _toggleVariant() {
    setState(() {
      _variant = _variant == TimelineEventVariant.training
          ? TimelineEventVariant.health
          : TimelineEventVariant.training;
      _chartAnimController.reset();
      _chartAnimController.forward();
    });
  }

  // ─── Full-Screen Image Lightbox ────────────────────────────────────────────

  void _openMediaLightbox(String url, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black.withValues(alpha: 0.92),
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: url.startsWith('assets/')
                    ? Image.asset(url, fit: BoxFit.contain)
                    : Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: Icon(Icons.close, color: _offWhite, size: 24),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            Positioned(
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: UText(
                  title,
                  style: TextStyle(color: _offWhite, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Build Method ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isTraining = _variant == TimelineEventVariant.training;

    return Scaffold(
      backgroundColor: _obsidian,
      appBar: _buildAppBar(),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
        children: [
          // 1. Event Header Card (Figma Images 1 & 2)
          _buildEventHeaderCard(isTraining),
          const SizedBox(height: 16),

          // 2. Primary Action: View Original Record
          _buildPrimaryActionButton(isTraining),
          const SizedBox(height: 24),

          // 3. Summary Section
          _buildSummarySection(isTraining),
          const SizedBox(height: 20),

          // 4. Interactive Animated Telemetry / Trend Chart
          if (_showGraph) ...[
            _buildAnimatedTelemetryCard(isTraining),
            const SizedBox(height: 20),
          ],

          // 5. Event Details High-Density Grid
          _buildHighDensityDetailsGrid(isTraining),
          const SizedBox(height: 24),

          // 6. Session Notes / Clinical Notes
          _buildNotesSection(isTraining),
          const SizedBox(height: 24),

          // 7. Attachments (2 Files Grid)
          _buildAttachmentsSection(isTraining),
          const SizedBox(height: 24),

          // 8. Related Context (Figma Image 1)
          _buildRelatedContextSection(),
          const SizedBox(height: 24),

          // 9. Timeline Context Navigator (Figma Image 1)
          _buildTimelineNavigator(isTraining),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ─── AppBar ────────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _obsidian,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: UlvenikIcon(UlvenikIcons.back, color: _secondary),
        onPressed: () => Navigator.maybePop(context),
      ),
      title: GestureDetector(
        onDoubleTap: _toggleVariant,
        child: UText(
          'Timeline Event Details',
          style: TextStyle(
            color: _offWhite,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      centerTitle: true,
      actions: [
        PopupMenuButton<String>(
          icon: UlvenikIcon(UlvenikIcons.more, color: _secondary, size: 24),
          color: _carbon,
          onSelected: (val) {
            if (val == 'toggle_variant') {
              _toggleVariant();
            } else if (val == 'toggle_graph') {
              setState(() => _showGraph = !_showGraph);
            } else if (val == 'view_original') {
              _handleViewOriginalRecord(_variant == TimelineEventVariant.training);
            } else if (val == 'star_toggle') {
              setState(() => _isStarFavorite = !_isStarFavorite);
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'toggle_variant',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _variant == TimelineEventVariant.training
                        ? Icons.medical_services_outlined
                        : Icons.fitness_center_outlined,
                    color: _mint,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  UText(
                    _variant == TimelineEventVariant.training
                        ? 'Switch to Health Record Variant'
                        : 'Switch to Training Session Variant',
                    style: TextStyle(color: _offWhite, fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'toggle_graph',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _showGraph ? Icons.timeline : Icons.show_chart,
                    color: _mint,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  UText(
                    _showGraph ? 'Hide Trend Chart' : 'Show Trend Chart',
                    style: TextStyle(color: _offWhite, fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'star_toggle',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _isStarFavorite ? Icons.star : Icons.star_border,
                    color: _mint,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  UText(
                    _isStarFavorite ? 'Remove from Favorites' : 'Mark as Favorite',
                    style: TextStyle(color: _offWhite, fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'view_original',
              child: Row(
                children: [
                  Icon(Icons.open_in_new, color: _mint, size: 18),
                  SizedBox(width: 8),
                  UText('View Original Record',
                      style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: AppColors.cardBorder, height: 1),
      ),
    );
  }

  // ─── Event Header Card (Figma Images 1 & 2) ─────────────────────────────────

  Widget _buildEventHeaderCard(bool isTraining) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Category Pill & Status/Time Badges
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _surfaceDim,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.cardBorder, width: 1),
                    ),
                    child: UlvenikIcon.fromMaterial(
                      isTraining ? Icons.fitness_center : Icons.medical_services,
                      color: isTraining ? _alpineBlue : _error,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isTraining
                          ? _alpineBlue.withValues(alpha: 0.14)
                          : _error.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isTraining
                            ? _alpineBlue.withValues(alpha: 0.3)
                            : _error.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: UText(
                      isTraining ? 'TRAINING' : 'HEALTH',
                      style: TextStyle(
                        color: isTraining ? _alpineBlue : _error,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isTraining ? _forest.withValues(alpha: 0.14) : _surfaceDim,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: isTraining
                            ? _forest.withValues(alpha: 0.4)
                            : AppColors.cardBorder,
                        width: 1,
                      ),
                    ),
                    child: UText(
                      'COMPLETED',
                      style: TextStyle(
                        color: isTraining ? _mint : _stoneGrey,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (isTraining)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _surfaceDim,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.cardBorder, width: 1),
                      ),
                      child: UText(
                        '45 MIN',
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    )
                  else
                    IconButton(
                      icon: UlvenikIcon.fromMaterial(
                        _isStarFavorite ? Icons.star : Icons.star_border,
                        color: _mint,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() => _isStarFavorite = !_isStarFavorite);
                      },
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Title
          UText(
            isTraining
                ? 'Obedience — Heel Work & Recall'
                : 'Vet Visit — Annual Health Check',
            style: TextStyle(
              color: _offWhite,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),

          // Metadata Rows (Date, Time, Dog, Location)
          Row(
            children: [
              UlvenikIcon(UlvenikIcons.calendar, color: _secondary, size: 15),
              const SizedBox(width: 6),
              UText(
                isTraining ? 'Aug 21, 2024' : 'Wed 20 Aug',
                style: TextStyle(color: _stoneGrey, fontSize: 13),
              ),
              const SizedBox(width: 10),
              Container(width: 3, height: 3, decoration: BoxDecoration(color: AppColors.cardBorder, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              UlvenikIcon(UlvenikIcons.trainingTime, color: _secondary, size: 15),
              const SizedBox(width: 6),
              UText(
                isTraining ? '07:30 AM' : '09:30 AM',
                style: TextStyle(color: _stoneGrey, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Row(
            children: [
              UlvenikIcon(UlvenikIcons.dogs, color: _secondary, size: 15),
              const SizedBox(width: 6),
              UText(
                isTraining ? 'Fenrir' : 'Atlas',
                style: TextStyle(color: _stoneGrey, fontSize: 13),
              ),
              const SizedBox(width: 10),
              Container(width: 3, height: 3, decoration: BoxDecoration(color: AppColors.cardBorder, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Icon(Icons.location_on, color: _secondary, size: 15),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => AppSnackbar.show(
                  context,
                  message: isTraining ? 'Location: Riverside Park' : 'Location: Barkcroft Veterinary',
                  type: SnackbarType.info,
                ),
                child: UText(
                  isTraining ? 'Riverside Park' : 'Barkcroft Veterinary',
                  style: TextStyle(
                    color: _secondary,
                    fontSize: 13,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.secondarySage.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Primary Action Button (View Original Record) ───────────────────────────

  Widget _buildPrimaryActionButton(bool isTraining) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _forest,
          foregroundColor: _offWhite,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () => _handleViewOriginalRecord(isTraining),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.open_in_new, size: 18),
            SizedBox(width: 8),
            UText(
              'View Original Record',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
            SizedBox(width: 6),
            UlvenikIcon(UlvenikIcons.details, size: 16),
          ],
        ),
      ),
    );
  }

  void _handleViewOriginalRecord(bool isTraining) {
    if (isTraining) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const SessionDetailsScreen(
            sessionTitle: 'Obedience — Heel Work & Recall',
            dateSubtitle: 'Aug 21, 2024 · 07:30 AM',
            shortDate: 'Aug 21',
            startTime: '07:30 AM',
            endTime: '08:15 AM',
            durationText: '45 mins',
            initialRating: 5,
            distance: '3.2 km',
            sets: '3 Exercises',
            restTime: '15m Total',
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const VetVisitsScreen(),
        ),
      );
    }
  }

  // ─── Summary Section ───────────────────────────────────────────────────────

  Widget _buildSummarySection(bool isTraining) {
    final summaryText = isTraining
        ? 'Off-leash obedience session recorded in a medium-distraction park environment. Practised focused heelwork (15 mins), recall with distraction (5 reps), and long down-stay (3 mins).'
        : 'Routine annual physical examination and core vaccination booster recorded. Weight logged at 34.2 kg. Vaccinations updated: Rabies (3-Yr Booster), DHPP Core Annual, and Leptospirosis 4-way.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: UText(
            'SUMMARY',
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: UText(
            summaryText,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 14,
              height: 1.55,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Animated Telemetry / Trend Graph Card ─────────────────────────────────

  Widget _buildAnimatedTelemetryCard(bool isTraining) {
    final metrics = isTraining
        ? ['HEART RATE', 'SPEED', 'WORK LOAD']
        : ['WEIGHT', 'VITALITY', 'CONDITION'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    isTraining ? Icons.monitor_heart : Icons.show_chart,
                    color: _mint,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  UText(
                    isTraining ? 'SESSION TELEMETRY' : 'HEALTH TREND',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.refresh, color: _stoneGrey, size: 16),
                tooltip: AppStrings.tr('Replay Telemetry'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  _chartAnimController.reset();
                  _chartAnimController.forward();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Metric segment tabs
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: _surfaceVariant.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: metrics.map((m) {
                final isSel = _selectedTelemetryMetric == m;
                return Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedTelemetryMetric = m;
                        _chartAnimController.reset();
                        _chartAnimController.forward();
                      });
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isSel ? _mint : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                      child: UText(
                        m,
                        style: TextStyle(
                          color: isSel ? _offWhite : _stoneGrey,
                          fontSize: 10,
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Interactive Animated FL LineChart
          AnimatedBuilder(
            animation: _chartAnim,
            builder: (context, _) {
              final p = _chartAnim.value;
              List<FlSpot> spots;
              double minY;
              double maxY;
              String unit;

              if (isTraining) {
                if (_selectedTelemetryMetric == 'HEART RATE') {
                  minY = 100;
                  maxY = 180;
                  unit = 'bpm';
                  spots = [
                    FlSpot(0, 110 + (10 * p)),
                    FlSpot(1, 110 + (25 * p)),
                    FlSpot(2, 110 + (42 * p)),
                    FlSpot(3, 110 + (58 * p)),
                    FlSpot(4, 110 + (35 * p)),
                    FlSpot(5, 110 + (20 * p)),
                  ];
                } else if (_selectedTelemetryMetric == 'SPEED') {
                  minY = 0;
                  maxY = 30;
                  unit = 'km/h';
                  spots = [
                    FlSpot(0, 4.0 * p),
                    FlSpot(1, 12.0 * p),
                    FlSpot(2, 28.5 * p),
                    FlSpot(3, 24.0 * p),
                    FlSpot(4, 15.0 * p),
                    FlSpot(5, 6.0 * p),
                  ];
                } else {
                  minY = 0;
                  maxY = 100;
                  unit = '%';
                  spots = [
                    FlSpot(0, 30.0 * p),
                    FlSpot(1, 55.0 * p),
                    FlSpot(2, 85.0 * p),
                    FlSpot(3, 92.0 * p),
                    FlSpot(4, 70.0 * p),
                    FlSpot(5, 40.0 * p),
                  ];
                }
              } else {
                // Health Trend (Weight Trajectory)
                minY = 30;
                maxY = 38;
                unit = 'kg';
                spots = [
                  FlSpot(0, 30 + (3.6 * p)),
                  FlSpot(1, 30 + (3.9 * p)),
                  FlSpot(2, 30 + (4.1 * p)),
                  FlSpot(3, 30 + (4.0 * p)),
                  FlSpot(4, 30 + (4.2 * p)),
                  FlSpot(5, 30 + (4.2 * p)),
                ];
              }

              return SizedBox(
                height: 100,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          getTitlesWidget: (val, _) {
                            final i = val.toInt();
                            final intervals = isTraining
                                ? ['0m', '9m', '18m', '27m', '36m', '45m']
                                : ['Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'];
                            if (i >= 0 && i < intervals.length) {
                              return UText(
                                intervals[i],
                                style: TextStyle(color: _stoneGrey, fontSize: 10),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    minX: 0,
                    maxX: 5,
                    minY: minY,
                    maxY: maxY,
                    lineTouchData: LineTouchData(
                      enabled: true,
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((s) {
                            return LineTooltipItem(
                              '${s.y.toStringAsFixed(1)} $unit',
                              TextStyle(
                                color: _mint,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        curveSmoothness: 0.35,
                        color: _mint,
                        barWidth: 2.2,
                        isStrokeCapRound: true,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (spot, percent, barData, index) =>
                              FlDotCirclePainter(
                            radius: 3,
                            color: _obsidian,
                            strokeWidth: 2,
                            strokeColor: _mint,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              _mint.withValues(alpha: 0.28),
                              _mint.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ─── Event Details High-Density Grid (Figma Image 1) ───────────────────────

  Widget _buildHighDensityDetailsGrid(bool isTraining) {
    final rows = isTraining
        ? [
            {'icon': Icons.category, 'label': 'SESSION TYPE', 'value': 'Obedience Session'},
            {'icon': Icons.psychology, 'label': 'SKILLS', 'value': 'Heelwork, Recall, Down Stay'},
            {
              'icon': Icons.checklist,
              'label': 'EXERCISES',
              'multi': ['Focused Heel (15m)', 'Recall with Distraction · 5 reps', 'Long Down-Stay (3m)'],
            },
            {'icon': Icons.timer, 'label': 'DURATION', 'value': '45 Minutes'},
            {'icon': Icons.emoji_events_outlined, 'label': 'REWARDS', 'value': 'High-Value Food, Tug Toy'},
            {'icon': Icons.construction, 'label': 'EQUIPMENT', 'value': 'Long Line, Clicker'},
            {'icon': Icons.wb_cloudy_outlined, 'label': 'WEATHER', 'value': '14°C, Overcast, Dry'},
          ]
        : [
            {'icon': Icons.category, 'label': 'RECORD TYPE', 'value': 'Annual Physical Exam'},
            {'icon': Icons.scale, 'label': 'WEIGHT', 'value': '34.2 kg'},
            {'icon': Icons.health_and_safety, 'label': 'CONDITION SCORE', 'value': '5/9'},
            {'icon': Icons.person, 'label': 'VETERINARIAN', 'value': 'Dr. Sarah Jenkins, DVM'},
            {'icon': Icons.local_hospital, 'label': 'CLINIC', 'value': 'Barkcroft Veterinary Hospital'},
            {
              'icon': Icons.vaccines,
              'label': 'VACCINATIONS',
              'multi': ['Rabies (3-Yr Booster)', 'DHPP Core Annual', 'Leptospirosis 4-way'],
            },
            {'icon': Icons.event, 'label': 'NEXT DUE DATE', 'value': 'Aug 20, 2025'},
          ];

    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        children: List.generate(rows.length, (index) {
          final item = rows[index];
          final hasBottom = index < rows.length - 1;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              border: Border(
                bottom: hasBottom
                    ? BorderSide(color: AppColors.cardBorder, width: 1)
                    : BorderSide.none,
              ),
            ),
            child: Row(
              crossAxisAlignment: item.containsKey('multi')
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    UlvenikIcon.fromMaterial(item['icon'] as IconData, color: _secondary, size: 18),
                    const SizedBox(width: 10),
                    UText(
                      item['label'] as String,
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                if (item.containsKey('multi'))
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: (item['multi'] as List<String>).map((ex) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: UText(
                            ex,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: _offWhite,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  Expanded(
                    child: UText(
                      item['value'] as String,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ─── Session Notes / Clinical Notes (Figma Image 1) ─────────────────────────

  Widget _buildNotesSection(bool isTraining) {
    final title = isTraining ? 'SESSION NOTES' : 'CLINICAL NOTES';
    final notes = isTraining
        ? '"Fenrir was unusually alert today, possibly due to the cooler weather. He required a higher rate of reinforcement during the first 10 minutes to lock into the heel position. Recall was flawless. Next session: introduce moving distractions during down-stay."'
        : '"Clear heart and lung sounds. Musculoskeletal palpation shows symmetry and excellent hip mobility. Teeth graded 1/4 tartar, no scaling needed at this time. Recommended continuing current joint supplement regimen."';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: UText(
            title,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: AppColors.primaryForestGreen, width: 3),
              ),
            ),
            padding: const EdgeInsets.only(left: 12),
            child: UText(
              notes,
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 14,
                fontStyle: FontStyle.italic,
                height: 1.55,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── Attachments Section (Figma Image 1) ───────────────────────────────────

  Widget _buildAttachmentsSection(bool isTraining) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: EdgeInsets.only(left: 4),
              child: UText(
                'ATTACHMENTS',
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _surfaceDim,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.cardBorder, width: 1),
              ),
              child: UText(
                '2 FILES',
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        Row(
          children: [
            // File 1: Photo
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openMediaLightbox(
                  isTraining ? _trainingPhotoUrl : _healthCertPhotoUrl,
                  isTraining ? 'training_21aug.jpg' : 'exam_record.jpg',
                ),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _carbon,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          children: [
                            Image.asset(
                              isTraining ? _trainingPhotoUrl : _healthCertPhotoUrl,
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Positioned(
                              bottom: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.photo, color: _offWhite, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      UText(
                        isTraining ? 'training_21aug.jpg' : 'exam_record.jpg',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _stoneGrey, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // File 2: Video or PDF Report
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openMediaLightbox(
                  _videoThumbUrl,
                  isTraining ? 'recall_drill.mp4' : 'vaccine_cert.mp4',
                ),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _carbon,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.asset(
                              _videoThumbUrl,
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _obsidian.withValues(alpha: 0.8),
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.cardBorder),
                              ),
                              child: UlvenikIcon(UlvenikIcons.play, color: _offWhite, size: 20),
                            ),
                            Positioned(
                              bottom: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black87,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: UText(
                                  '1:24',
                                  style: TextStyle(
                                    color: _offWhite,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      UText(
                        isTraining ? 'recall_drill.mp4' : 'vaccine_cert.mp4',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _stoneGrey, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─── Related Context Section (Figma Image 1) ───────────────────────────────

  Widget _buildRelatedContextSection() {
    final relatedItems = [
      {
        'icon': Icons.flag,
        'color': _mint,
        'title': 'Goal Progress Updated',
        'sub': 'Advanced Obedience Title',
      },
      {
        'icon': Icons.movie_outlined,
        'color': _alpineBlue,
        'title': 'Video Uploaded',
        'sub': 'Media Library · 2 items',
      },
      {
        'icon': Icons.inventory_2_outlined,
        'color': const Color(0xFFFFB4AC),
        'title': 'Reward Inventory Used',
        'sub': '-1 High Value Treats',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: UText(
            'RELATED CONTEXT',
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Column(
            children: List.generate(relatedItems.length, (index) {
              final it = relatedItems[index];
              final hasBottom = index < relatedItems.length - 1;

              return Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: hasBottom
                        ? BorderSide(color: AppColors.cardBorder, width: 1)
                        : BorderSide.none,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _surfaceDim,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: UlvenikIcon.fromMaterial(it['icon'] as IconData, color: it['color'] as Color, size: 16),
                  ),
                  title: UText(
                    it['title'] as String,
                    style: TextStyle(
                      color: _offWhite,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: UText(
                    it['sub'] as String,
                    style: TextStyle(color: _stoneGrey, fontSize: 11),
                  ),
                  trailing: UlvenikIcon(UlvenikIcons.details, color: _stoneGrey, size: 18),
                  onTap: () => AppSnackbar.show(context, message: it['title'] as String, type: SnackbarType.info),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  // ─── Timeline Context Navigator (Figma Image 1) ─────────────────────────────

  Widget _buildTimelineNavigator(bool isTraining) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        children: [
          UText(
            'TIMELINE NAVIGATION',
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Previous Event
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    // Switch to previous event (e.g. Health Record)
                    setState(() {
                      _variant = TimelineEventVariant.health;
                      _isStarFavorite = true;
                      _chartAnimController.reset();
                      _chartAnimController.forward();
                    });
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          UlvenikIcon(UlvenikIcons.back, color: _secondary, size: 14),
                          SizedBox(width: 4),
                          UText(
                            'Previous Event',
                            style: TextStyle(color: _stoneGrey, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      UText(
                        isTraining ? 'Weight Recorded' : 'Sprint Drills',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Center Dot with pulse ring
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _forest,
                  border: Border.all(color: _mint, width: 2),
                ),
              ),

              // Next Event
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    // Switch to next event (e.g. Training Session)
                    setState(() {
                      _variant = TimelineEventVariant.training;
                      _isStarFavorite = false;
                      _chartAnimController.reset();
                      _chartAnimController.forward();
                    });
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          UText(
                            'Next Event',
                            style: TextStyle(color: _stoneGrey, fontSize: 11),
                          ),
                          SizedBox(width: 4),
                          UlvenikIcon(UlvenikIcons.details, color: _secondary, size: 14),
                        ],
                      ),
                      const SizedBox(height: 2),
                      UText(
                        isTraining ? 'Goal Completed' : 'Obedience Heel Work',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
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

  // ─── Bottom Navigation Bar ─────────────────────────────────────────────────

  Widget _buildBottomNav() {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: _carbon,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildBottomNavItem(icon: Icons.home_outlined, label: 'Home', isActive: false),
          _buildBottomNavItem(icon: Icons.pets_outlined, label: 'Dogs', isActive: false),
          _buildBottomNavItem(icon: Icons.fitness_center_outlined, label: 'Training', isActive: false),
          _buildBottomNavItem(icon: Icons.event_note, label: 'Timeline', isActive: true),
          _buildBottomNavItem(icon: Icons.more_horiz_outlined, label: 'More', isActive: false),
        ],
      ),
    );
  }

  Widget _buildBottomNavItem({
    required IconData icon,
    required String label,
    required bool isActive,
  }) {
    return InkWell(
      onTap: () {
        if (!isActive) {
          Navigator.maybePop(context);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UlvenikIcon.fromMaterial(
              icon,
              color: isActive ? _mint : _stoneGrey,
              size: 22,
            ),
            const SizedBox(height: 2),
            UText(
              label,
              style: TextStyle(
                color: isActive ? _mint : _stoneGrey,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
