import '../services/plan.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/media_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../data/timeline_store.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import 'timeline_calendar_screen.dart';
import 'record_session_screen.dart';
import 'timeline_export_screen.dart';
import 'timeline_favourites_screen.dart';
import 'timeline_archive_screen.dart';
import 'timeline_settings_screen.dart';
import 'timeline_insights_screen.dart';
import 'training_screen.dart';
import '../l10n/app_strings.dart';

/// Timeline Statistics Screen
/// Figma Frames:
/// - Line 182: Timeline Statistics - Empty State (Node 780:6077)
/// - Line 183: Timeline Statistics - Populated State (Node 780:6164)
class TimelineStatisticsScreen extends StatefulWidget {
  final bool initialEmpty;
  final String initialDog;
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;

  const TimelineStatisticsScreen({
    super.key,
    this.initialEmpty = false,
    this.initialDog = 'All Dogs',
    bool? hasSportPack,
  }) : _hasSportPack = hasSportPack;

  @override
  State<TimelineStatisticsScreen> createState() =>
      _TimelineStatisticsScreenState();
}

class _TimelineStatisticsScreenState extends State<TimelineStatisticsScreen>
    with TickerProviderStateMixin {
  // Theme Palette (Exact Ulvenik Obsidian & Carbon luxury design tokens)
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _carbonBorder => AppColors.cardBorder;
  static Color get _cardBadgeBg => AppColors.cardsCarbon;
  static Color get _mint => AppColors.accentMint;
  static const Color _forestGreen = Color(0xFF2F5D50);
  static Color get _whiteText => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;

  // Category Colors
  static const Color _catTraining = Color(0xFF5D8FAF); // Alpine Blue
  static const Color _catHealth = Color(0xFF8D504A); // Muted Red / Coral
  static const Color _catComp = Color(0xFF2F5D50); // Forest Mint
  static const Color _catSC = Color(0xFFC28A47); // Amber / Conditioning
  static const Color _catGoals = Color(0xFFB8920A); // Gold / Goals
  static const Color _catMedia = Color(0xFF7A5BAF); // Violet / Media

  late bool _isEmpty;
  late String _currentDog;
  late bool _hasSportPack;
  late String _selectedTimeframe;

  // Animation Controllers
  late AnimationController _chartAnimController;
  late Animation<double> _chartAnim;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  // Interactive Chart States
  int _activeMonthIndex = DateTime.now().month - 1;
  int _activePieSlice = -1;

  // Empty State Week Navigator
  DateTime _emptyStateWeekStart = DateTime.now().subtract(
    Duration(days: DateTime.now().weekday - 1),
  );

  final List<String> _timeframes = [
    'All Time',
    'This Year',
    'Last Year',
    'This Month',
    'Custom',
  ];

  @override
  void initState() {
    super.initState();
    _isEmpty = widget.initialEmpty;
    final dogs = DogsStore.instance.all;
    if (widget.initialDog == 'All Dogs' ||
        widget.initialDog == 'Koda' ||
        dogs.every((d) => d.name.toLowerCase() != widget.initialDog.toLowerCase())) {
      _currentDog = 'All Dogs';
    } else {
      _currentDog = widget.initialDog;
    }
    _hasSportPack = widget.hasSportPack;
    _selectedTimeframe = 'This Year';

    // Chart entrance animation
    _chartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _chartAnim = CurvedAnimation(
      parent: _chartAnimController,
      curve: Curves.easeOutCubic,
    );
    _chartAnimController.forward();

    // Subtle breathing pulse for empty state wireframe skeletons
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  List<TimelineEvent> get _dogEvents {
    final dogParam = _currentDog == 'All Dogs' ? null : _currentDog;
    return TimelineStore.instance.events(dog: dogParam);
  }

  List<TimelineEvent> get _filteredEvents {
    final now = DateTime.now();
    final all = _dogEvents;
    return switch (_selectedTimeframe) {
      'This Month' => all
          .where((e) => e.at.year == now.year && e.at.month == now.month)
          .toList(),
      'This Year' => all.where((e) => e.at.year == now.year).toList(),
      'Last Year' => all.where((e) => e.at.year == now.year - 1).toList(),
      _ => all,
    };
  }

  String _dogSubtitle() {
    final dogs = DogsStore.instance.all;
    if (_currentDog == 'All Dogs') {
      return dogs.isEmpty
          ? 'No dogs added yet'
          : '${dogs.length} synced dog ${dogs.length == 1 ? 'profile' : 'profiles'}';
    }
    final d = dogs
        .where((x) => x.name.toLowerCase() == _currentDog.toLowerCase())
        .firstOrNull;
    if (d == null) return 'Synced Profile';
    return '${d.breed} · ${d.age} · ${d.isClient ? 'Client Dog' : 'My Dog'}';
  }

  ({int current, int longest}) _computeStreaks(List<TimelineEvent> events) {
    final daySet = <DateTime>{
      for (final e in events) DateTime(e.at.year, e.at.month, e.at.day),
    };
    if (daySet.isEmpty) return (current: 0, longest: 0);
    final sorted = daySet.toList()..sort();
    var longest = 0;
    var run = 0;
    for (var i = 0; i < sorted.length; i++) {
      if (i == 0 || sorted[i].difference(sorted[i - 1]).inDays != 1) {
        run = 1;
      } else {
        run += 1;
      }
      if (run > longest) longest = run;
    }
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!daySet.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var cur = 0;
    while (daySet.contains(cursor)) {
      cur += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return (current: cur, longest: longest);
  }

  @override
  void dispose() {
    _chartAnimController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onTimeframeSelected(String tf) {
    if (_selectedTimeframe == tf) return;
    setState(() {
      _selectedTimeframe = tf;
      if (tf == 'This Month') {
        _activeMonthIndex = DateTime.now().month - 1;
      }
    });
    _chartAnimController.reset();
    _chartAnimController.forward();
  }

  void _toggleState() {
    setState(() {
      _isEmpty = !_isEmpty;
    });
    if (!_isEmpty) {
      _chartAnimController.reset();
      _chartAnimController.forward();
    }
  }

  void _showDogSelectorModal() {
    final dogs = DogsStore.instance.all;
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  UText(
                    'Select Canine Profile',
                    style: TextStyle(
                      color: _whiteText,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: _stoneGrey, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildDogOptionTile(
                ctx: ctx,
                dogName: 'All Dogs',
                subtitle: '${dogs.length} synced profiles',
                isSelected: _currentDog == 'All Dogs',
              ),
              ...dogs.map(
                (d) => _buildDogOptionTile(
                  ctx: ctx,
                  dogName: d.name,
                  subtitle: '${d.breed} · ${d.age} · ${d.isClient ? 'Client Dog' : 'My Dog'}',
                  isSelected: d.name == _currentDog,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDogOptionTile({
    required BuildContext ctx,
    required String dogName,
    required String subtitle,
    required bool isSelected,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? _forestGreen.withValues(alpha: 0.25) : _obsidian,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? _mint : _carbonBorder,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isSelected ? _forestGreen : _carbon,
          child: UlvenikIcon(
            UlvenikIcons.dogs,
            color: isSelected ? _mint : _stoneGrey,
            size: 20,
          ),
        ),
        title: UText(
          dogName,
          style: TextStyle(
            color: isSelected ? _whiteText : _stoneGrey,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: UText(
          subtitle,
          style: TextStyle(color: _stoneGrey, fontSize: 12),
        ),
        trailing: isSelected
            ? UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20)
            : null,
        onTap: () {
          setState(() {
            _currentDog = dogName;
            _isEmpty = false;
          });
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showLearnTimelineModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _forestGreen.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 24),
                  ),
                  const SizedBox(width: 14),
                  UText(
                    'About Timeline Statistics',
                    style: TextStyle(
                      color: _whiteText,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              UText(
                'Ulvenik automatically compiles training logs, veterinary health visits, strength & conditioning sets, and competition performances into quantitative telemetry.',
                style: TextStyle(color: _stoneGrey, fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 14),
              _buildBulletItem('Weekly Volume & Streak Tracking', Icons.local_fire_department),
              _buildBulletItem('Categorical Load Balancing', Icons.donut_large),
              _buildBulletItem('Curved Spline Trend Telemetry', Icons.show_chart),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: _whiteText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const UText('Got it', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBulletItem(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          UlvenikIcon.fromMaterial(icon, color: _mint, size: 18),
          const SizedBox(width: 10),
          UText(title, style: TextStyle(color: _whiteText, fontSize: 13)),
        ],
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
          final showEmpty = _isEmpty || _dogEvents.isEmpty;
          return showEmpty ? _buildEmptyState() : _buildPopulatedState();
        },
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // -------------------------------------------------------------
  // APP BAR (Exact Figma Frame Header)
  // -------------------------------------------------------------
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _obsidian,
      elevation: 0,
      leading: IconButton(
        icon: UlvenikIcon(UlvenikIcons.back, color: _whiteText, size: 22),
        onPressed: () => Navigator.pop(context),
      ),
      title: UText(
        'Timeline Statistics',
        style: TextStyle(
          color: _mint,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      centerTitle: true,
      actions: [
        PopupMenuButton<String>(
          icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: _whiteText, size: 22),
          color: _carbon,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: _carbonBorder),
          ),
          onSelected: (val) {
            if (val == 'toggle_state') {
              _toggleState();
            } else if (val == 'switch_dog') {
              _showDogSelectorModal();
            } else if (val == 'learn') {
              _showLearnTimelineModal();
            } else if (val == 'favourites') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineFavouritesScreen()),
              );
            } else if (val == 'archive') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineArchiveScreen()),
              );
            } else if (val == 'settings') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineSettingsScreen()),
              );
            } else if (val == 'insights') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TimelineInsightsScreen(initialDog: _currentDog),
                ),
              );
            } else if (val == 'export') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineExportScreen()),
              );
            } else if (val == 'calendar') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineCalendarScreen()),
              );
            } else if (val == 'record') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RecordSessionScreen()),
              );
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'toggle_state',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _isEmpty ? Icons.bar_chart : Icons.hourglass_empty,
                    color: _mint,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  UText(
                    _isEmpty ? 'Show Populated State' : 'Show Empty State',
                    style: TextStyle(color: _whiteText, fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'favourites',
              child: Row(
                children: [
                  Icon(Icons.favorite, color: Color(0xFFB8920A), size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Favourites', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'archive',
              child: Row(
                children: [
                  Icon(Icons.archive_outlined, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Archive', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'settings',
              child: Row(
                children: [
                  Icon(Icons.settings_outlined, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Settings', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'insights',
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Insights', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'export',
              child: Row(
                children: [
                  Icon(Icons.file_download_outlined, color: _mint, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Export', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'switch_dog',
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.dogs, color: _stoneGrey, size: 18),
                  SizedBox(width: 10),
                  UText('Switch Dog Profile', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'calendar',
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.calendar, color: _stoneGrey, size: 18),
                  SizedBox(width: 10),
                  UText('Open Timeline Calendar', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'learn',
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: _stoneGrey, size: 18),
                  SizedBox(width: 10),
                  UText('About Timeline', style: TextStyle(color: _whiteText, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          color: _carbonBorder.withValues(alpha: 0.5),
          height: 1,
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // POPULATED STATE (Line 183 - Figma Node 780:6164)
  // -------------------------------------------------------------
  Widget _buildPopulatedState() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),

          // Dog Profile Context Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UText(
                        _currentDog,
                        style: TextStyle(
                          color: _whiteText,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      UText(
                        _dogSubtitle(),
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _showDogSelectorModal,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _carbon,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _carbonBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.swap_horiz, color: _mint, size: 16),
                        SizedBox(width: 4),
                        UText(
                          'Switch',
                          style: TextStyle(
                            color: _mint,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Date Selector (Scrolling Pills)
          _buildTimeframePills(),

          const SizedBox(height: 20),

          // Overview Bento Row (Horizontal Scrolling Metric Cards)
          _buildOverviewMetricCards(),

          const SizedBox(height: 20),

          // Activity Over Time Card (Spline Area Chart with Tooltip)
          _buildActivityChartCard(),

          const SizedBox(height: 20),

          // Category Breakdown Card (Interactive Donut & Legend)
          _buildCategoryBreakdownCard(),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // TIMEFRAME PILLS (All Time | This Year | Last Year | This Month | Custom)
  // -------------------------------------------------------------
  Widget _buildTimeframePills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: _timeframes.map((tf) {
          final isSelected = tf == _selectedTimeframe;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => _onTimeframeSelected(tf),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? _forestGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isSelected ? _forestGreen : _carbonBorder,
                    width: 1,
                  ),
                ),
                child: UText(
                  tf,
                  style: TextStyle(
                    color: isSelected ? Colors.white : _stoneGrey,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------
  // OVERVIEW ROW: BENTO METRIC CARDS
  // -------------------------------------------------------------
  Widget _buildOverviewMetricCards() {
    final all = _dogEvents;
    final filtered = _filteredEvents;
    final now = DateTime.now();
    final weekStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final thisWeekCount =
        all.where((e) => !e.at.isBefore(weekStart)).length;
    final streaks = _computeStreaks(all);

    final thisMonthCount =
        all.where((e) => e.at.year == now.year && e.at.month == now.month).length;
    final prevMonthDate = DateTime(now.year, now.month - 1, 1);
    final prevMonthCount = all
        .where((e) =>
            e.at.year == prevMonthDate.year && e.at.month == prevMonthDate.month)
        .length;
    final thisYearCount = all.where((e) => e.at.year == now.year).length;
    final lastYearCount = all.where((e) => e.at.year == now.year - 1).length;

    String deltaStr(int cur, int prev, String suffix) {
      if (cur == 0 && prev == 0) return '0% $suffix';
      if (prev <= 0) return '+100% $suffix';
      final pct = (((cur - prev) / prev) * 100).round();
      return '${pct >= 0 ? '+' : ''}$pct% $suffix';
    }

    final totalEvents = '${filtered.length}';
    final streak = '${streaks.current}';
    final thirdMetric =
        _selectedTimeframe == 'This Month' ? '$thisMonthCount' : '$thisYearCount';
    final thirdLabel =
        _selectedTimeframe == 'This Month' ? 'THIS MONTH' : 'THIS YEAR';
    final thirdBadge = _selectedTimeframe == 'This Month'
        ? deltaStr(thisMonthCount, prevMonthCount, 'vs last mo')
        : deltaStr(thisYearCount, lastYearCount, 'vs last year');

    var totalMins = 0;
    var timedSessions = 0;
    for (final e in filtered) {
      if (e.minutes != null && e.minutes! > 0) {
        totalMins += e.minutes!;
        timedSessions += 1;
      }
    }
    final durMetric = totalMins >= 60
        ? '${totalMins ~/ 60}h'
        : '${totalMins}m';
    final avgMins = timedSessions > 0 ? (totalMins / timedSessions).round() : 0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card 1: TOTAL EVENTS
            _buildBentoCard(
              icon: Icons.calendar_month_outlined,
              iconColor: _mint,
              metric: totalEvents,
              label: 'TOTAL EVENTS',
              badgeText: '+$thisWeekCount this week',
              badgeTextColor: _mint,
            ),
            const SizedBox(width: 12),

            // Card 2: DAY STREAK
            _buildBentoCard(
              icon: Icons.local_fire_department_outlined,
              iconColor: _catHealth,
              metric: streak,
              label: 'DAY STREAK',
              badgeText: 'Longest: ${streaks.longest} days',
              badgeTextColor: _stoneGrey,
            ),
            const SizedBox(width: 12),

            // Card 3: THIS YEAR / THIS MONTH
            _buildBentoCard(
              icon: Icons.calendar_today_outlined,
              iconColor: _mint,
              metric: thirdMetric,
              label: thirdLabel,
              badgeText: thirdBadge,
              badgeTextColor: _mint,
            ),
            const SizedBox(width: 12),

            // Card 4: TOTAL DURATION
            _buildBentoCard(
              icon: Icons.timer_outlined,
              iconColor: _catTraining,
              metric: durMetric,
              label: 'TOTAL DURATION',
              badgeText: 'Avg ${avgMins}m / session',
              badgeTextColor: _stoneGrey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBentoCard({
    required IconData icon,
    required Color iconColor,
    required String metric,
    required String label,
    required String badgeText,
    required Color badgeTextColor,
  }) {
    return Container(
      width: 142,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _carbonBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              UlvenikIcon.fromMaterial(icon, color: iconColor, size: 20),
              const SizedBox(height: 12),
              UText(
                metric,
                style: TextStyle(
                  color: _whiteText,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              UText(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _cardBadgeBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: UText(
              badgeText,
              style: TextStyle(
                color: badgeTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // ACTIVITY OVER TIME CARD (Interactive Animated Spline Area Chart)
  // -------------------------------------------------------------
  Widget _buildActivityChartCard() {
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final targetYear = _selectedTimeframe == 'Last Year'
        ? DateTime.now().year - 1
        : DateTime.now().year;
    final counts = List<int>.filled(12, 0);
    for (final e in _dogEvents) {
      if (_selectedTimeframe == 'All Time' || e.at.year == targetYear) {
        counts[(e.at.month - 1).clamp(0, 11)] += 1;
      }
    }
    final monthlyPoints = List<Map<String, dynamic>>.generate(12, (i) {
      return {'month': monthNames[i], 'x': i.toDouble(), 'events': counts[i]};
    });
    final peakCount = counts.fold<int>(0, (m, c) => math.max(m, c));
    final maxY = math.max(5.0, (peakCount * 1.25).ceilToDouble());

    final activePoint = monthlyPoints[_activeMonthIndex.clamp(0, 11)];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _carbonBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  'ACTIVITY OVER TIME',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _obsidian,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _carbonBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _mint,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    UText(
                      '${activePoint['events']} Events (${activePoint['month']})',
                      style: TextStyle(
                        color: _whiteText,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Chart Box with dark inner surface
          Container(
            height: 190,
            padding: const EdgeInsets.only(top: 18, right: 12, left: 6, bottom: 4),
            decoration: BoxDecoration(
              color: _obsidian,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _carbonBorder.withValues(alpha: 0.8)),
            ),
            child: AnimatedBuilder(
              animation: _chartAnim,
              builder: (ctx, child) {
                return Stack(
                  children: [
                    LineChart(
                      LineChartData(
                        minX: 0,
                        maxX: 11,
                        minY: 0,
                        maxY: maxY,
                        gridData: const FlGridData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 22,
                              interval: 1,
                              getTitlesWidget: (val, meta) {
                                final index = val.toInt();
                                // Match Figma exact displayed ticks: Jan, Apr, Jul, Oct, Dec
                                if (index == 0) {
                                  return _buildXAxisLabel('Jan');
                                } else if (index == 3) {
                                  return _buildXAxisLabel('Apr');
                                } else if (index == 6) {
                                  return _buildXAxisLabel('Jul');
                                } else if (index == 9) {
                                  return _buildXAxisLabel('Oct');
                                } else if (index == 11) {
                                  return _buildXAxisLabel('Dec');
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          enabled: true,
                          handleBuiltInTouches: true,
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (_) => _carbon,
                            tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            tooltipBorder: BorderSide(color: _carbonBorder),
                            getTooltipItems: (touchedSpots) {
                              return touchedSpots.map((spot) {
                                final mIdx = spot.x.toInt().clamp(0, 11);
                                final monthName = monthlyPoints[mIdx]['month'];
                                return LineTooltipItem(
                                  '$monthName $targetYear\n',
                                  TextStyle(
                                    color: _stoneGrey,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: AppStrings.tr('${spot.y.toInt()} Events'),
                                      style: TextStyle(
                                        color: _whiteText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                );
                              }).toList();
                            },
                          ),
                          touchCallback: (event, response) {
                            if (response != null &&
                                response.lineBarSpots != null &&
                                response.lineBarSpots!.isNotEmpty) {
                              final spot = response.lineBarSpots!.first;
                              final newIdx = spot.x.toInt().clamp(0, 11);
                              if (newIdx != _activeMonthIndex) {
                                setState(() {
                                  _activeMonthIndex = newIdx;
                                });
                              }
                            }
                          },
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            isCurved: true,
                            curveSmoothness: 0.38,
                            color: _mint,
                            barWidth: 2.8,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: true,
                              checkToShowDot: (spot, barData) {
                                // Highlight the active month node with glowing circle
                                return spot.x.toInt() == _activeMonthIndex;
                              },
                              getDotPainter: (spot, percent, barData, index) {
                                return FlDotCirclePainter(
                                  radius: 5,
                                  color: _mint,
                                  strokeWidth: 2.5,
                                  strokeColor: _forestGreen,
                                );
                              },
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  _mint.withValues(alpha: 0.28 * _chartAnim.value),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                            spots: monthlyPoints.map((pt) {
                              final x = pt['x'] as double;
                              final events = pt['events'] as int;
                              // Scale y with entrance animation
                              return FlSpot(x, events.toDouble() * _chartAnim.value);
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildXAxisLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: UText(
        text,
        style: TextStyle(
          color: _stoneGrey,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // CATEGORY BREAKDOWN CARD (Figma Donut Chart + Legend)
  // -------------------------------------------------------------
  Widget _buildCategoryBreakdownCard() {
    final filtered = _filteredEvents;
    int countCat(String cat) =>
        filtered.where((e) => e.category == cat).length;

    final dogsList = _currentDog == 'All Dogs'
        ? DogsStore.instance.all.map((d) => d.name).toList()
        : [_currentDog];
    final mediaCount = dogsList.fold<int>(
      0,
      (sum, d) => sum + MediaStore.instance.items(d).length,
    );

    final trainingCount = countCat('Training');
    final scCount = countCat('S&C');
    final healthCount = countCat('Health');
    final goalsCount = countCat('Goals') + countCat('Milestones');
    final sportCount = countCat('Sport');
    final showComp = _hasSportPack || sportCount > 0;

    final total = trainingCount +
        scCount +
        healthCount +
        goalsCount +
        mediaCount +
        (showComp ? sportCount : 0);

    String pctStr(int c) =>
        total > 0 ? '${((c / total) * 100).round()}%' : '0%';

    final items = <Map<String, dynamic>>[
      {
        'label': 'Training',
        'value': trainingCount.toDouble(),
        'pct': pctStr(trainingCount),
        'color': _catTraining,
      },
      {
        'label': 'S&C',
        'value': scCount.toDouble(),
        'pct': pctStr(scCount),
        'color': _catSC,
      },
      {
        'label': 'Health',
        'value': healthCount.toDouble(),
        'pct': pctStr(healthCount),
        'color': _catHealth,
      },
      {
        'label': 'Goals',
        'value': goalsCount.toDouble(),
        'pct': pctStr(goalsCount),
        'color': _catGoals,
      },
      {
        'label': 'Media',
        'value': mediaCount.toDouble(),
        'pct': pctStr(mediaCount),
        'color': _catMedia,
      },
      if (showComp)
        {
          'label': 'Competition',
          'value': sportCount.toDouble(),
          'pct': pctStr(sportCount),
          'color': _catComp,
        },
    ];

    final nonZero = items.where((x) => (x['value'] as double) > 0).toList();
    final pieSections = nonZero.isEmpty
        ? [
            PieChartSectionData(
              color: _carbonBorder,
              value: 1.0,
              showTitle: false,
              radius: 17,
            ),
          ]
        : List.generate(items.length, (i) {
            final val = items[i]['value'] as double;
            return PieChartSectionData(
              color: items[i]['color'] as Color,
              value: val > 0 ? val : 0.0,
              showTitle: false,
              radius: _activePieSlice == i ? 22 : 17,
            );
          }).where((s) => s.value > 0).toList();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _carbonBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'CATEGORY BREAKDOWN',
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Donut Chart with Center Text
              SizedBox(
                width: 140,
                height: 140,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        centerSpaceRadius: 40,
                        sectionsSpace: 3,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            if (response != null &&
                                response.touchedSection != null) {
                              setState(() {
                                _activePieSlice =
                                    response.touchedSection!.touchedSectionIndex;
                              });
                            } else {
                              setState(() {
                                _activePieSlice = -1;
                              });
                            }
                          },
                        ),
                        sections: pieSections,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        UText(
                          '$total',
                          style: TextStyle(
                            color: _whiteText,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        UText(
                          'Events',
                          style: TextStyle(
                            color: _stoneGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 24),

              // Legend Column (Recorded Timeline Categories)
              Expanded(
                child: Column(
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _buildLegendRow(
                        items[i]['label'] as String,
                        items[i]['pct'] as String,
                        items[i]['color'] as Color,
                        i,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendRow(String label, String percent, Color dotColor, int index) {
    final isSelected = _activePieSlice == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _activePieSlice = isSelected ? -1 : index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: isSelected ? _obsidian : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: UText(
                label,
                style: TextStyle(
                  color: isSelected ? _mint : _whiteText,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            UText(
              percent,
              style: TextStyle(
                color: isSelected ? _whiteText : _stoneGrey,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // EMPTY STATE (Line 182 - Figma Node 780:6077)
  // -------------------------------------------------------------
  Widget _buildEmptyState() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        children: [
          // Week Navigator: < This Week Oct 12 - Oct 18 >
          _buildEmptyStateWeekNavigator(),

          const SizedBox(height: 28),

          // Empty Box Content
          Center(
            child: Column(
              children: [
                // 3-bar mint analytics icon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _forestGreen.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: UlvenikIcon(UlvenikIcons.progress,
                    color: _mint,
                    size: 46,
                  ),
                ),
                const SizedBox(height: 18),
                UText(
                  'No Statistics Yet',
                  style: TextStyle(
                    color: _whiteText,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: UText(
                    'Timeline statistics will appear once you start recording events for $_currentDog.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // CTA Button: Add a Record ->
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forestGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RecordSessionScreen()),
                      );
                    },
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        UlvenikIcon(UlvenikIcons.add, color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        UText(
                          'Add a Record',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6),
                        UlvenikIcon(UlvenikIcons.details, color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Wireframe Skeletons (Exact Figma 4 Cards Layout)
          _buildWireframeSkeletons(),
        ],
      ),
    );
  }

  Widget _buildEmptyStateWeekNavigator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: _stoneGrey, size: 24),
          onPressed: () {
            setState(() {
              _emptyStateWeekStart =
                  _emptyStateWeekStart.subtract(const Duration(days: 7));
            });
          },
        ),
        Column(
          children: [
            UText(
              'This Week',
              style: TextStyle(
                color: _whiteText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            UText(
              '${_formatDate(_emptyStateWeekStart)} - ${_formatDate(_emptyStateWeekStart.add(const Duration(days: 6)))}',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 12,
              ),
            ),
          ],
        ),
        IconButton(
          icon: UlvenikIcon(UlvenikIcons.details, color: _stoneGrey, size: 24),
          onPressed: () {
            setState(() {
              _emptyStateWeekStart =
                  _emptyStateWeekStart.add(const Duration(days: 7));
            });
          },
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[dt.month - 1]} ${dt.day}';
  }

  Widget _buildWireframeSkeletons() {
    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (ctx, child) {
        final opacity = _pulseAnim.value;
        return Column(
          children: [
            // Top Large Skeleton (Activity Chart Shape)
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _carbon.withValues(alpha: opacity),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _carbonBorder.withValues(alpha: 0.6)),
              ),
            ),
            const SizedBox(height: 12),

            // Middle Two Half Skeletons Side-by-side
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 130,
                    decoration: BoxDecoration(
                      color: _carbon.withValues(alpha: opacity),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _carbonBorder.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 130,
                    decoration: BoxDecoration(
                      color: _carbon.withValues(alpha: opacity),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _carbonBorder.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Bottom Full Skeleton Card
            Container(
              height: 110,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _carbon.withValues(alpha: opacity),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _carbonBorder.withValues(alpha: 0.6)),
              ),
            ),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------
  // BOTTOM NAVIGATION BAR (Ulvenik Standard Bottom Nav)
  // -------------------------------------------------------------
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        border: Border(top: BorderSide(color: _carbonBorder.withValues(alpha: 0.8))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(Icons.home_outlined, 'Home', false, () {
              Navigator.popUntil(context, (r) => r.isFirst);
            }),
            _buildNavItem(Icons.pets_outlined, 'Dogs', false, () {
              _showDogSelectorModal();
            }),
            _buildNavItem(Icons.fitness_center_outlined, 'Training', false, () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RecordSessionScreen()),
              );
            }),
            _buildNavItem(Icons.event_note, 'Timeline', true, () {
              // Active tab
            }),
            _buildNavItem(Icons.more_horiz_outlined, 'More', false, () {
              _showLearnTimelineModal();
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isActive, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          UlvenikIcon.fromMaterial(
            icon,
            color: isActive ? _mint : _stoneGrey,
            size: 22,
          ),
          const SizedBox(height: 3),
          UText(
            label,
            style: TextStyle(
              color: isActive ? _mint : _stoneGrey,
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
