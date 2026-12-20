import 'dart:math' as math;
import '../theme/app_colors.dart';
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/media_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../data/timeline_store.dart';
import '../widgets/ulvenik_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import 'timeline_screen.dart';
import 'timeline_dashboard_screen.dart';
import 'timeline_statistics_screen.dart';
import 'timeline_export_screen.dart';
import 'timeline_settings_screen.dart';
import 'homepage_screen.dart';
import 'my_dogs_screen.dart';
import 'training_screen.dart';
import 'record_session_screen.dart';
import '../l10n/app_strings.dart';

// ─── Design Tokens ──────────────────────────────────────────────────────────
Color get _obsidian => AppColors.backgroundObsidian;
Color get _carbon => AppColors.cardsCarbon;
Color get _cardBorder => AppColors.cardBorder;
const Color _forest = Color(0xFF2F5D50);
Color get _mint => AppColors.accentMint;
Color get _offWhite => AppColors.primaryTextOffWhite;
Color get _stoneGrey => AppColors.secondaryTextStoneGrey;

// Category Colors
const Color _catTraining = Color(0xFF5D8FAF); // Alpine Blue
const Color _catSC = Color(0xFFDD6B20); // Orange / S&C
const Color _catHealth = Color(0xFFE53E3E); // Red / Coral
const Color _catGoals = Color(0xFFECC94B); // Yellow
const Color _catConsistency = Color(0xFF48BB78); // Green
const Color _catMilestone = Color(0xFF38B2AC); // Teal

class TimelineInsightsScreen extends StatefulWidget {
  final bool initialEmpty;
  final String initialDog;

  const TimelineInsightsScreen({
    super.key,
    this.initialEmpty = false,
    this.initialDog = 'All Dogs',
  });

  @override
  State<TimelineInsightsScreen> createState() => _TimelineInsightsScreenState();
}

class _TimelineInsightsScreenState extends State<TimelineInsightsScreen>
    with SingleTickerProviderStateMixin {
  late bool _isEmptyState;
  late String _selectedDog;
  String? _selectedCategoryFilter;
  bool _isRefreshing = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  // Accordion Expand/Collapse Map
  final Map<String, bool> _expandedCategories = {
    'Recording Patterns': true,
    'Training': false,
    'Strength & Conditioning': false,
    'Health': false,
    'Goals': false,
    'Milestones': false,
  };

  @override
  void initState() {
    super.initState();
    _isEmptyState = widget.initialEmpty;
    final dogs = DogsStore.instance.all;
    if (widget.initialDog == 'All Dogs' ||
        widget.initialDog == 'Koda' ||
        dogs.every((d) => d.name.toLowerCase() != widget.initialDog.toLowerCase())) {
      _selectedDog = 'All Dogs';
    } else {
      _selectedDog = widget.initialDog;
    }

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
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

  void _toggleCategory(String cat) {
    setState(() {
      _expandedCategories[cat] = !(_expandedCategories[cat] ?? false);
    });
  }

  void _triggerRefresh() {
    setState(() => _isRefreshing = true);
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    });
  }

  void _showInsightDetailModal({
    required String title,
    required String subtitle,
    required String value,
    required String category,
    required Color color,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Category Pill
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  UText(
                    category.toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              UText(
                title,
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 4),
              UText(
                subtitle,
                style: TextStyle(color: _stoneGrey, fontSize: 13, fontFamily: 'Inter'),
              ),
              const SizedBox(height: 18),

              // Metric Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    UText(
                      'CURRENT VALUE',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    UText(
                      value,
                      style: TextStyle(
                        color: color,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Animated Trend Chart
              UText(
                '6-MONTH TREND ANALYSIS',
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: Builder(
                  builder: (ctx) {
                    final now = DateTime.now();
                    final dogParam = _selectedDog == 'All Dogs' ? null : _selectedDog;
                    final evs = TimelineStore.instance.events(dog: dogParam);
                    const mShort = [
                      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
                    ];
                    final labels = <String>[];
                    final spots = <FlSpot>[];
                    for (var i = 0; i < 6; i++) {
                      final mDate = DateTime(now.year, now.month - (5 - i), 1);
                      labels.add(mShort[mDate.month - 1]);
                      final count = evs
                          .where((e) => e.at.year == mDate.year && e.at.month == mDate.month)
                          .length;
                      spots.add(FlSpot(i.toDouble(), count.toDouble()));
                    }
                    return LineChart(
                      LineChartData(
                        minY: 0,
                        gridData: const FlGridData(show: false),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 1,
                              getTitlesWidget: (val, meta) {
                                final idx = val.toInt();
                                if (idx >= 0 && idx < labels.length) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: UText(
                                      labels[idx],
                                      style: TextStyle(color: _stoneGrey, fontSize: 10),
                                    ),
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            color: color,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(
                              show: true,
                              color: color.withValues(alpha: 0.15),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: UText('Close', style: TextStyle(color: _offWhite)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String? tempFilter = _selectedCategoryFilter;
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.cardBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    UText(
                      'FILTER INSIGHT CATEGORIES',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      children: [
                        _buildFilterModalChip('All Insights', null, null, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('Recording Patterns', 'Recording Patterns', _catConsistency, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('Training', 'Training', _catTraining, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('S&C', 'S&C', _catSC, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('Health', 'Health', _catHealth, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('Goals', 'Goals', _catGoals, tempFilter, (c) => setModalState(() => tempFilter = c)),
                        _buildFilterModalChip('Milestones', 'Milestones', _catMilestone, tempFilter, (c) => setModalState(() => tempFilter = c)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forest,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _selectedCategoryFilter = tempFilter;
                            if (tempFilter != null) {
                              final catMap = {
                                'Recording Patterns': 'Recording Patterns',
                                'Training': 'Training',
                                'S&C': 'Strength & Conditioning',
                                'Health': 'Health',
                                'Goals': 'Goals',
                                'Milestones': 'Milestones',
                              };
                              if (catMap.containsKey(tempFilter)) {
                                _expandedCategories[catMap[tempFilter]!] = true;
                              }
                            }
                          });
                          Navigator.pop(ctx);
                        },
                        child: UText('Apply Filter', style: TextStyle(color: _offWhite)),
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

  Widget _buildFilterModalChip(
    String label,
    String? cat,
    Color? color,
    String? currentFilter,
    ValueChanged<String?> onSelect,
  ) {
    final bool isSelected = currentFilter == cat;
    return GestureDetector(
      onTap: () => onSelect(cat),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _forest : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? _mint : _cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (color != null) ...[
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ],
            UText(
              label,
              style: TextStyle(
                color: isSelected ? _offWhite : _stoneGrey,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: _buildAppBar(),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          DogsStore.instance,
          TrainingSessionStore.sessionsNotifier,
          SCStore.instance,
          SportStore.instance,
          HealthStore.instance,
          GoalsStore.instance,
          MediaStore.instance,
          TimelineStore.instance,
        ]),
        builder: (context, _) {
          final hasEvents = TimelineStore.instance
              .events(dog: _selectedDog == 'All Dogs' ? null : _selectedDog)
              .isNotEmpty;
          return FadeTransition(
            opacity: _fadeAnimation,
            child: (_isEmptyState || !hasEvents)
                ? _buildEmptyState()
                : _buildPopulatedState(),
          );
        },
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _obsidian,
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: UlvenikIcon(UlvenikIcons.back, color: _offWhite),
        onPressed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const TimelineScreen()),
            );
          }
        },
      ),
      title: UText(
        'Timeline Insights',
        style: TextStyle(
          color: _offWhite,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: 'Inter',
        ),
      ),
      actions: [
        Stack(
          alignment: Alignment.center,
          children: [
            IconButton(
              tooltip: AppStrings.tr('Filter Insights'),
              icon: UlvenikIcon.fromMaterial(
                _selectedCategoryFilter != null ? Icons.filter_alt : Icons.filter_alt_outlined,
                color: _selectedCategoryFilter != null ? _mint : _stoneGrey,
                size: 20,
              ),
              onPressed: _showFilterModal,
            ),
            if (_selectedCategoryFilter != null)
              Positioned(
                top: 12,
                right: 12,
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
        IconButton(
          tooltip: AppStrings.tr('Toggle Empty/Populated State'),
          icon: UlvenikIcon.fromMaterial(
            _isEmptyState ? Icons.visibility : Icons.visibility_off_outlined,
            color: _mint,
            size: 20,
          ),
          onPressed: () {
            setState(() => _isEmptyState = !_isEmptyState);
          },
        ),
        PopupMenuButton<String>(
          icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: _stoneGrey),
          color: _carbon,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.cardBorder),
          ),
          onSelected: (val) {
            if (val == 'toggle') {
              setState(() => _isEmptyState = !_isEmptyState);
            } else if (val == 'refresh') {
              _triggerRefresh();
            } else if (val == 'dog') {
              final choices = ['All Dogs', for (final d in DogsStore.instance.all) d.name];
              final curIdx = choices.indexOf(_selectedDog);
              final nextDog = choices[(curIdx + 1) % choices.length];
              setState(() {
                _selectedDog = nextDog;
              });
              _triggerRefresh();
            } else if (val == 'export') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineExportScreen()),
              );
            } else if (val == 'stats') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TimelineStatisticsScreen(initialDog: _selectedDog),
                ),
              );
            } else if (val == 'settings') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineSettingsScreen()),
              );
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'toggle',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _isEmptyState ? Icons.check_circle_outline : Icons.highlight_off,
                    color: _mint,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  UText(
                    _isEmptyState ? 'Switch to Populated' : 'Switch to Empty State',
                    style: TextStyle(color: _offWhite, fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'dog',
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.dogs, color: _mint, size: 18),
                  const SizedBox(width: 10),
                  UText('Switch Dog ($_selectedDog)',
                      style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'refresh',
              child: Row(
                children: [
                  Icon(Icons.refresh, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Refresh Insights', style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'export',
              child: Row(
                children: [
                  Icon(Icons.file_download_outlined, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Export Insights', style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
            const PopupMenuDivider(height: 1),
            PopupMenuItem(
              value: 'stats',
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Statistics', style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'settings',
              child: Row(
                children: [
                  Icon(Icons.settings_outlined, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Settings', style: TextStyle(color: _offWhite, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _carbon,
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Center(
                      child: Icon(Icons.lightbulb_outline,
                        size: 48,
                        color: _stoneGrey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  UText(
                    'Not Enough Timeline Data',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _offWhite,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 12),
                  UText(
                    'Add more records to your Timeline and insights will be generated automatically.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 14,
                      height: 1.5,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RecordSessionScreen(),
                          ),
                        );
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          UText(
                            'Add a Record',
                            style: TextStyle(
                              color: _offWhite,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                            ),
                          ),
                          SizedBox(width: 8),
                          UlvenikIcon(UlvenikIcons.details, color: _offWhite, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Bottom Action Bar for Empty State
        Container(
          decoration: BoxDecoration(
            color: _obsidian,
            border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.filter_list, color: _stoneGrey.withValues(alpha: 0.5), size: 16),
                      const SizedBox(width: 6),
                      UText(
                        'Filter',
                        style: TextStyle(
                          color: _stoneGrey.withValues(alpha: 0.5),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(width: 1, height: 20, color: AppColors.cardBorder),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.file_upload_outlined, color: _stoneGrey.withValues(alpha: 0.5), size: 16),
                      const SizedBox(width: 6),
                      UText(
                        'Export',
                        style: TextStyle(
                          color: _stoneGrey.withValues(alpha: 0.5),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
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

  Widget _buildPopulatedState() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        // 1. TOP SUMMARY BENTO CARD
        _buildTopSummaryCard(),
        const SizedBox(height: 16),

        // Active Filter indicator pill (if filtered)
        if (_selectedCategoryFilter != null) ...[
          _buildActiveFilterBar(),
          const SizedBox(height: 12),
        ],

        // 2. RECENTLY DISCOVERED Header & Cards
        _buildRecentlyDiscoveredSection(),
        const SizedBox(height: 16),

        // 3. Filter & Export Action Bar
        _buildFilterExportRow(),
        const SizedBox(height: 20),

        // 4. INSIGHT CATEGORIES
        _buildInsightCategoriesSection(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildActiveFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _mint.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.filter_alt, color: _mint, size: 16),
              const SizedBox(width: 8),
              UText(
                'Filtered by: $_selectedCategoryFilter',
                style: TextStyle(color: _offWhite, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          InkWell(
            onTap: () => setState(() => _selectedCategoryFilter = null),
            child: Row(
              children: [
                UText('Clear Filter', style: TextStyle(color: _mint, fontSize: 12, fontWeight: FontWeight.w600)),
                SizedBox(width: 4),
                Icon(Icons.close, color: _mint, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<TimelineEvent> get _liveEvents => TimelineStore.instance
      .events(dog: _selectedDog == 'All Dogs' ? null : _selectedDog);

  List<String> get _scopedDogs => _selectedDog == 'All Dogs'
      ? [for (final d in DogsStore.instance.all) d.name]
      : [_selectedDog];

  static const List<String> _monthFull = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const List<String> _monthShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _fmtShortDate(DateTime d) =>
      '${d.day} ${_monthShort[d.month - 1]} ${d.year}';

  String _periodAnalysedLabel(List<TimelineEvent> evs) {
    if (evs.isEmpty) return '0 Days';
    var earliest = evs.first.at;
    for (final e in evs) {
      if (e.at.isBefore(earliest)) earliest = e.at;
    }
    final days = math.max(1, DateTime.now().difference(earliest).inDays);
    if (days >= 365) {
      final yrs = (days / 365).floor();
      return '$yrs ${yrs == 1 ? 'Year' : 'Years'}';
    }
    if (days >= 30) {
      final mos = (days / 30).floor();
      return '$mos ${mos == 1 ? 'Month' : 'Months'}';
    }
    return '$days ${days == 1 ? 'Day' : 'Days'}';
  }

  Widget _buildTopSummaryCard() {
    final evs = _liveEvents;
    final periodLabel = _periodAnalysedLabel(evs);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 3 metrics
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      '${evs.length}',
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      'TRACKED\nEVENTS',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: UText(
                        _isRefreshing ? 'Updating...' : 'Just Now',
                        maxLines: 1,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      'LAST\nUPDATED',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      periodLabel,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      'PERIOD\nANALYSED',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Divider(color: AppColors.cardBorder, height: 1),
          const SizedBox(height: 12),

          // Bottom refresh row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: _stoneGrey, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: UText(
                        'Insights for $_selectedDog • Updates automatically',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _stoneGrey, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _triggerRefresh,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isRefreshing
                        ? SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2, color: _mint),
                          )
                        : Icon(Icons.refresh, color: _mint, size: 14),
                    const SizedBox(width: 4),
                    UText(
                      'Refresh',
                      style: TextStyle(color: _mint, fontSize: 12, fontWeight: FontWeight.w600),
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

  Widget _buildRecentlyDiscoveredSection() {
    final showGoals = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Goals';
    final showTraining = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Training';

    if (!showGoals && !showTraining) {
      return const SizedBox.shrink();
    }

    final goals = [
      for (final d in _scopedDogs)
        ...GoalsStore.instance.goalsFor(d).where((g) => !g.archived),
    ];
    final completedGoals =
        goals.where((g) => g.status == GoalStatus.completed).toList();
    final activeGoals =
        goals.where((g) => g.status == GoalStatus.active).toList();
    final featuredGoal = completedGoals.isNotEmpty
        ? completedGoals.first
        : (activeGoals.isNotEmpty ? activeGoals.first : null);

    final now = DateTime.now();
    final trainSessions = TrainingSessionStore.sessionsNotifier.value.where((s) {
      if (s.status == SessionStatus.draft) return false;
      return _selectedDog == 'All Dogs' ||
          s.dogName.toLowerCase() == _selectedDog.toLowerCase();
    }).toList();
    final monthSessions = trainSessions
        .where((s) => s.date.year == now.year && s.date.month == now.month)
        .toList();

    final locCounts = <String, int>{};
    for (final s in trainSessions) {
      final loc = s.location.trim().isNotEmpty ? s.location.trim() : 'No location';
      locCounts[loc] = (locCounts[loc] ?? 0) + 1;
    }
    var topLocation = 'No location';
    var topLocCount = 0;
    locCounts.forEach((k, v) {
      if (v > topLocCount) {
        topLocCount = v;
        topLocation = k;
      }
    });

    final newCount = (showGoals && featuredGoal != null ? 1 : 0) +
        (showTraining && trainSessions.isNotEmpty ? 1 : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            UText(
              'RECENTLY DISCOVERED',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _catGoals.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _catGoals.withValues(alpha: 0.4)),
              ),
              child: UText(
                '• $newCount Live',
                style: const TextStyle(color: _catGoals, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Card 1: Goals
        if (showGoals) ...[
          _buildHighlightCard(
            category: 'GOALS',
            categoryColor: _catGoals,
            title: completedGoals.isNotEmpty
                ? 'Goals Completed\nSo Far'
                : 'Active Goal\nFocus',
            metricVal: completedGoals.isNotEmpty
                ? '${completedGoals.length} Done'
                : '${activeGoals.length} Active',
            metricLabel: 'across workspace',
            detailText: featuredGoal != null
                ? '${featuredGoal.title} (${featuredGoal.dogName})'
                : 'Add goals to track completion insights',
            onTap: () => _showInsightDetailModal(
              title: featuredGoal?.title ?? 'Goals Overview',
              subtitle: '${completedGoals.length} completed · ${activeGoals.length} active goals',
              value: '${goals.length} Total',
              category: 'Goals',
              color: _catGoals,
            ),
          ),
          if (showTraining) const SizedBox(height: 12),
        ],

        // Card 2: Training
        if (showTraining)
          _buildHighlightCard(
            category: 'TRAINING',
            categoryColor: _catTraining,
            title: trainSessions.isNotEmpty
                ? 'Top Training\nLocation'
                : 'Training Sessions\nThis Month',
            metricVal: '${monthSessions.length} Sessions',
            metricLabel: 'this month',
            detailText: trainSessions.isNotEmpty
                ? '$topLocation · $topLocCount recorded sessions'
                : 'No training sessions logged this month',
            onTap: () => _showInsightDetailModal(
              title: 'Training Location Summary',
              subtitle: '$topLocation logged $topLocCount times (${monthSessions.length} this month)',
              value: '${trainSessions.length} Total',
              category: 'Training',
              color: _catTraining,
            ),
          ),
      ],
    );
  }

  Widget _buildHighlightCard({
    required String category,
    required Color categoryColor,
    required String title,
    required String metricVal,
    required String metricLabel,
    required String detailText,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row with category dot and NEW badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: categoryColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        UText(
                          category,
                          style: TextStyle(
                            color: categoryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: _catGoals.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const UText(
                        'NEW',
                        style: TextStyle(
                          color: _catGoals,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Title + Metric Value
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: UText(
                        title,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                          height: 1.25,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        UText(
                          metricVal,
                          style: TextStyle(
                            color: _offWhite,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                        UText(
                          metricLabel,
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

                const SizedBox(height: 14),
                Divider(color: AppColors.cardBorder, height: 1),
                const SizedBox(height: 10),

                // Footer row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: UText(
                        detailText,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _stoneGrey, fontSize: 12),
                      ),
                    ),
                    UlvenikIcon(UlvenikIcons.details, color: _stoneGrey, size: 12),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterExportRow() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.cardBorder),
          bottom: BorderSide(color: AppColors.cardBorder),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _showFilterModal,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.filter_list, color: _stoneGrey, size: 16),
                    SizedBox(width: 6),
                    UText('Filter', style: TextStyle(color: _offWhite, fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, height: 20, color: AppColors.cardBorder),
          Expanded(
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TimelineExportScreen()),
                );
              },
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.file_upload_outlined, color: _stoneGrey, size: 16),
                    SizedBox(width: 6),
                    UText('Export', style: TextStyle(color: _offWhite, fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightCategoriesSection() {
    final showPatterns =
        _selectedCategoryFilter == null || _selectedCategoryFilter == 'Recording Patterns';
    final showTraining = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Training';
    final showSC = _selectedCategoryFilter == null || _selectedCategoryFilter == 'S&C';
    final showHealth = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Health';
    final showGoals = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Goals';
    final showMilestones = _selectedCategoryFilter == null || _selectedCategoryFilter == 'Milestones';

    final evs = _liveEvents;
    final daySet = <DateTime>{
      for (final e in evs) DateTime(e.at.year, e.at.month, e.at.day),
    };
    final sortedDays = daySet.toList()..sort();
    var longestStreak = 0;
    DateTime? longestStreakEnd;
    var run = 0;
    for (var i = 0; i < sortedDays.length; i++) {
      if (i == 0 || sortedDays[i].difference(sortedDays[i - 1]).inDays != 1) {
        run = 1;
      } else {
        run += 1;
      }
      if (run >= longestStreak) {
        longestStreak = run;
        longestStreakEnd = sortedDays[i];
      }
    }
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!daySet.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var curStreak = 0;
    while (daySet.contains(cursor)) {
      curStreak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final monthCounts = <String, int>{};
    for (final e in evs) {
      final key = '${_monthFull[e.at.month - 1]} ${e.at.year}';
      monthCounts[key] = (monthCounts[key] ?? 0) + 1;
    }
    var bestMonth = '—';
    var bestMonthCount = 0;
    monthCounts.forEach((k, v) {
      if (v > bestMonthCount) {
        bestMonthCount = v;
        bestMonth = k;
      }
    });
    final avgGapDays = sortedDays.length > 1
        ? (sortedDays.last.difference(sortedDays.first).inDays /
            (sortedDays.length - 1))
        : 0.0;

    // Training calculations
    final trainSessions = TrainingSessionStore.sessionsNotifier.value.where((s) {
      if (s.status == SessionStatus.draft) return false;
      return _selectedDog == 'All Dogs' ||
          s.dogName.toLowerCase() == _selectedDog.toLowerCase();
    }).toList();
    final trainPurposeCounts = <String, int>{};
    final trainLocCounts = <String, int>{};
    final windowCounts = <String, int>{'Morning': 0, 'Afternoon': 0, 'Evening': 0};
    var trainMinsSum = 0;
    var trainTimedCount = 0;
    for (final s in trainSessions) {
      final act = s.title.trim().isNotEmpty ? s.title.trim() : s.purpose;
      trainPurposeCounts[act] = (trainPurposeCounts[act] ?? 0) + 1;
      final loc = s.location.trim().isNotEmpty ? s.location.trim() : 'No location';
      trainLocCounts[loc] = (trainLocCounts[loc] ?? 0) + 1;
      final w = s.startTime.hour < 12
          ? 'Morning'
          : (s.startTime.hour < 18 ? 'Afternoon' : 'Evening');
      windowCounts[w] = (windowCounts[w] ?? 0) + 1;
      if (s.durationMinutes != null && s.durationMinutes! > 0) {
        trainMinsSum += s.durationMinutes!;
        trainTimedCount += 1;
      }
    }
    String topKey(Map<String, int> m, String fallback) {
      var best = fallback;
      var c = 0;
      m.forEach((k, v) {
        if (v > c) {
          c = v;
          best = k;
        }
      });
      return best;
    }
    final topTrainAct = topKey(trainPurposeCounts, 'None yet');
    final topTrainActCount = trainPurposeCounts[topTrainAct] ?? 0;
    final topTrainLoc = topKey(trainLocCounts, 'None yet');
    final topTrainLocCount = trainLocCounts[topTrainLoc] ?? 0;
    final topWindow = topKey(windowCounts, 'Morning');
    final topWindowCount = windowCounts[topWindow] ?? 0;
    final avgTrainMins =
        trainTimedCount > 0 ? (trainMinsSum / trainTimedCount).round() : 0;

    // S&C calculations
    final scSessions = [
      for (final d in _scopedDogs) ...SCStore.instance.sessions(d),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final scActCounts = <String, int>{};
    var scMins = 0;
    for (final sc in scSessions) {
      final n = sc.name.trim().isNotEmpty ? sc.name.trim() : 'S&C Session';
      scActCounts[n] = (scActCounts[n] ?? 0) + 1;
      scMins += sc.durationMinutes ?? 0;
    }
    final topScAct = topKey(scActCounts, 'None yet');
    final topScCount = scActCounts[topScAct] ?? 0;
    final scSpanWeeks = scSessions.length > 1
        ? math.max(1.0, scSessions.last.at.difference(scSessions.first.at).inDays / 7.0)
        : 1.0;
    final avgWeeklyScHours = (scMins / 60.0 / scSpanWeeks).toStringAsFixed(1);
    final scAvgGap = scSessions.length > 1
        ? (scSessions.last.at.difference(scSessions.first.at).inDays /
                (scSessions.length - 1))
            .toStringAsFixed(1)
        : '0.0';

    // Health calculations
    final healthEvents = evs.where((e) => e.category == 'Health').toList();
    final weights = [
      for (final d in _scopedDogs) ...HealthStore.instance.weights(d),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final latestWeight = weights.isNotEmpty ? weights.first : null;
    final pendingReminders = _scopedDogs.fold<int>(
      0,
      (sum, d) =>
          sum +
          HealthStore.instance.reminders(d).where((r) => !r.completed).length,
    );
    final healthTypeCounts = <String, int>{};
    for (final h in healthEvents) {
      healthTypeCounts[h.typeLabel] = (healthTypeCounts[h.typeLabel] ?? 0) + 1;
    }
    final topHealthCat = topKey(healthTypeCounts, 'None yet');
    final topHealthCatCount = healthTypeCounts[topHealthCat] ?? 0;

    // Goals calculations
    final goals = [
      for (final d in _scopedDogs)
        ...GoalsStore.instance.goalsFor(d).where((g) => !g.archived),
    ];
    final completedGoals =
        goals.where((g) => g.status == GoalStatus.completed).toList();
    final activeGoals =
        goals.where((g) => g.status == GoalStatus.active).toList();
    final measurableGoals = goals.where((g) => g.progress != null).toList();
    final avgGoalPct = measurableGoals.isNotEmpty
        ? (measurableGoals.fold<double>(0, (s, g) => s + g.progress!) /
                measurableGoals.length *
                100)
            .round()
        : 0;

    // Milestones & bounds
    final milestones = evs.where((e) => e.category == 'Milestones').toList();
    final sortedEvs = List.of(evs)..sort((a, b) => a.at.compareTo(b.at));
    final earliestEv = sortedEvs.isNotEmpty ? sortedEvs.first : null;
    final latestEv = sortedEvs.isNotEmpty ? sortedEvs.last : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          'INSIGHT CATEGORIES',
          style: TextStyle(
            color: _stoneGrey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 12),

        // 1. Recording Patterns (4 insights)
        if (showPatterns) ...[
          _buildCategoryAccordion(
            title: 'Recording Patterns',
            icon: Icons.local_fire_department_outlined,
            color: _catConsistency,
            insightCount: 4,
            isExpanded: _selectedCategoryFilter == 'Recording Patterns' ||
                (_expandedCategories['Recording Patterns'] ?? false),
            onHeaderTap: () => _toggleCategory('Recording Patterns'),
            items: [
              _buildInsightItem(
                icon: Icons.local_fire_department_outlined,
                title: 'Current Streak',
                subtitle: '$curStreak consecutive recording days',
                value: '$curStreak Days',
                color: _catConsistency,
              ),
              _buildInsightItem(
                icon: Icons.emoji_events_outlined,
                title: 'Longest Streak',
                subtitle: longestStreakEnd != null
                    ? 'Peak ended ${_fmtShortDate(longestStreakEnd)}'
                    : 'No streak recorded yet',
                value: '$longestStreak Days',
                color: _catConsistency,
              ),
              _buildInsightItem(
                icon: Icons.calendar_today_outlined,
                title: 'Most Consistent Month',
                subtitle: '$bestMonthCount entries recorded',
                value: bestMonth,
                color: _catConsistency,
              ),
              _buildInsightItem(
                icon: Icons.access_time,
                title: 'Average Days Between Entries',
                subtitle: 'Across recorded Timeline history',
                value: '${avgGapDays.toStringAsFixed(1)} Days',
                color: _catConsistency,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 2. Training (5 insights)
        if (showTraining) ...[
          _buildCategoryAccordion(
            title: 'Training',
            icon: Icons.explore_outlined,
            color: _catTraining,
            insightCount: 5,
            isExpanded: _selectedCategoryFilter == 'Training' || (_expandedCategories['Training'] ?? false),
            onHeaderTap: () => _toggleCategory('Training'),
            items: [
              _buildInsightItem(
                icon: Icons.fitness_center_outlined,
                title: 'Most Recorded Activity',
                subtitle: topTrainAct,
                value: '$topTrainActCount Sessions',
                color: _catTraining,
              ),
              _buildInsightItem(
                icon: Icons.timer_outlined,
                title: 'Average Session Duration',
                subtitle: 'Calculated across recorded training sessions',
                value: '$avgTrainMins Mins',
                color: _catTraining,
              ),
              _buildInsightItem(
                icon: Icons.wb_sunny_outlined,
                title: 'Most Common Training Window',
                subtitle: topWindow,
                value: '$topWindowCount Sessions',
                color: _catTraining,
              ),
              _buildInsightItem(
                icon: Icons.location_on_outlined,
                title: 'Most Visited Training Location',
                subtitle: topTrainLoc,
                value: '$topTrainLocCount Sessions',
                color: _catTraining,
              ),
              _buildInsightItem(
                icon: Icons.event_note_outlined,
                title: 'Total Training Sessions',
                subtitle: 'Recorded in Timeline history',
                value: '${trainSessions.length} Sessions',
                color: _catTraining,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 3. Strength & Conditioning (3 insights)
        if (showSC) ...[
          _buildCategoryAccordion(
            title: 'Strength & Conditioning',
            icon: Icons.bolt_outlined,
            color: _catSC,
            insightCount: 3,
            isExpanded: _selectedCategoryFilter == 'S&C' || (_expandedCategories['Strength & Conditioning'] ?? false),
            onHeaderTap: () => _toggleCategory('Strength & Conditioning'),
            items: [
              _buildInsightItem(
                icon: Icons.speed_outlined,
                title: 'Average Weekly S&C Duration',
                subtitle: 'Calculated across recorded S&C sessions',
                value: '$avgWeeklyScHours Hours',
                color: _catSC,
              ),
              _buildInsightItem(
                icon: Icons.fitness_center_outlined,
                title: 'Most Recorded S&C Activity',
                subtitle: topScAct,
                value: '$topScCount Sessions',
                color: _catSC,
              ),
              _buildInsightItem(
                icon: Icons.calendar_today_outlined,
                title: 'Average Days Between S&C Sessions',
                subtitle: 'Across recorded S&C history',
                value: '$scAvgGap Days',
                color: _catSC,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 4. Health (4 insights)
        if (showHealth) ...[
          _buildCategoryAccordion(
            title: 'Health',
            icon: Icons.monitor_heart_outlined,
            color: _catHealth,
            insightCount: 4,
            isExpanded: _selectedCategoryFilter == 'Health' || (_expandedCategories['Health'] ?? false),
            onHeaderTap: () => _toggleCategory('Health'),
            items: [
              _buildInsightItem(
                icon: Icons.folder_outlined,
                title: 'Total Health Records',
                subtitle: 'Logged across all Health categories',
                value: '${healthEvents.length} Records',
                color: _catHealth,
              ),
              _buildInsightItem(
                icon: Icons.category_outlined,
                title: 'Most Recorded Category',
                subtitle: topHealthCat,
                value: '$topHealthCatCount Records',
                color: _catHealth,
              ),
              _buildInsightItem(
                icon: Icons.scale_outlined,
                title: 'Latest Recorded Weight',
                subtitle: latestWeight != null
                    ? 'Logged on ${_fmtShortDate(latestWeight.date)}'
                    : 'No weight logged yet',
                value: latestWeight != null
                    ? '${latestWeight.value} ${latestWeight.unit}'
                    : '—',
                color: _catHealth,
              ),
              _buildInsightItem(
                icon: Icons.event_repeat_outlined,
                title: 'Open Health Reminders',
                subtitle: 'Pending tasks across workspace',
                value: '$pendingReminders Pending',
                color: _catHealth,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 5. Goals (4 insights)
        if (showGoals) ...[
          _buildCategoryAccordion(
            title: 'Goals',
            icon: Icons.flag_outlined,
            color: _catGoals,
            insightCount: 4,
            isExpanded: _selectedCategoryFilter == 'Goals' || (_expandedCategories['Goals'] ?? false),
            onHeaderTap: () => _toggleCategory('Goals'),
            items: [
              _buildInsightItem(
                icon: Icons.task_alt,
                title: 'Goals Completed',
                subtitle: 'Completed goals recorded in workspace',
                value: '${completedGoals.length} Total',
                color: _catGoals,
              ),
              _buildInsightItem(
                icon: Icons.flag_outlined,
                title: 'Active Goals',
                subtitle: 'Currently tracked targets',
                value: '${activeGoals.length} Active',
                color: _catGoals,
              ),
              _buildInsightItem(
                icon: Icons.timelapse_outlined,
                title: 'Latest Target',
                subtitle: goals.isNotEmpty ? goals.first.title : 'No goals created',
                value: goals.isNotEmpty ? goals.first.category : '—',
                color: _catGoals,
              ),
              _buildInsightItem(
                icon: Icons.bolt_outlined,
                title: 'Average Goal Progress',
                subtitle: 'Across measurable goals',
                value: '$avgGoalPct%',
                color: _catGoals,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 6. Milestones (4 insights)
        if (showMilestones) ...[
          _buildCategoryAccordion(
            title: 'Milestones',
            icon: Icons.emoji_events_outlined,
            color: _catMilestone,
            insightCount: 4,
            isExpanded: _selectedCategoryFilter == 'Milestones' || (_expandedCategories['Milestones'] ?? false),
            onHeaderTap: () => _toggleCategory('Milestones'),
            items: [
              _buildInsightItem(
                icon: Icons.workspace_premium_outlined,
                title: 'Total Milestones Recorded',
                subtitle: 'Milestones logged in Timeline',
                value: '${milestones.length} Total',
                color: _catMilestone,
              ),
              _buildInsightItem(
                icon: Icons.outlined_flag,
                title: 'First Timeline Record',
                subtitle: 'Initial record logged for $_selectedDog',
                value: earliestEv != null ? _fmtShortDate(earliestEv.at) : '—',
                color: _catMilestone,
              ),
              _buildInsightItem(
                icon: Icons.event_available_outlined,
                title: 'Latest Timeline Record',
                subtitle: latestEv != null ? latestEv.title : 'No records yet',
                value: latestEv != null ? _fmtShortDate(latestEv.at) : '—',
                color: _catMilestone,
              ),
              _buildInsightItem(
                icon: Icons.numbers_outlined,
                title: 'Total Timeline Entries',
                subtitle: 'Aggregated across modules',
                value: '${evs.length} Entries',
                color: _catMilestone,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryAccordion({
    required String title,
    required IconData icon,
    required Color color,
    required int insightCount,
    required bool isExpanded,
    required VoidCallback onHeaderTap,
    required List<Widget> items,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpanded ? color.withValues(alpha: 0.3) : _cardBorder,
        ),
      ),
      child: Column(
        children: [
          // Header Row
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onHeaderTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  UlvenikIcon.fromMaterial(icon, color: _offWhite, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: UText(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: UText(
                      '$insightCount insights',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 11,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeInOutCubic,
                    child: Icon(Icons.keyboard_arrow_down,
                      color: _stoneGrey,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Animated CrossFade for Content Body
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                Divider(color: AppColors.cardBorder, height: 1),
                ...items,
              ],
            ),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 260),
            sizeCurve: Curves.easeInOutCubic,
            firstCurve: Curves.easeInOutCubic,
            secondCurve: Curves.easeInOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _buildInsightItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required Color color,
  }) {
    return InkWell(
      onTap: () => _showInsightDetailModal(
        title: title,
        subtitle: subtitle,
        value: value,
        category: 'Metric Detail',
        color: color,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            UlvenikIcon.fromMaterial(icon, color: _stoneGrey, size: 16),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UText(
                    title,
                    style: TextStyle(
                      color: _offWhite,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 2),
                  UText(
                    subtitle,
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 11,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                UText(
                  value,
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(width: 4),
                UlvenikIcon(UlvenikIcons.details, color: _stoneGrey, size: 16),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(
          top: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_outlined, 'Home', false, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const HomepageScreen()),
                );
              }),
              _buildNavItem(Icons.pets_outlined, 'Dogs', false, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const MyDogsScreen()),
                );
              }),
              _buildNavItem(Icons.fitness_center_outlined, 'Training', false, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const TrainingScreen()),
                );
              }),
              _buildNavItem(Icons.event_note, 'Timeline', true, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const TimelineScreen()),
                );
              }),
              _buildNavItem(Icons.more_horiz_outlined, 'More', false, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const TimelineDashboardScreen()),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          UlvenikIcon.fromMaterial(
            icon,
            color: isSelected ? _mint : _stoneGrey,
            size: 22,
          ),
          const SizedBox(height: 4),
          UText(
            label,
            style: TextStyle(
              color: isSelected ? _mint : _stoneGrey,
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }
}
