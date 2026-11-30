import 'package:flutter/material.dart';
import '../widgets/app_image.dart';
import '../widgets/ulvenik_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/app_colors.dart';


class DogSettingProfile {
  final String name;
  final String breed;
  final String age;
  final String avatarUrl;
  final double currentWeightKg;
  final double targetWeightKg;

  const DogSettingProfile({
    required this.name,
    required this.breed,
    required this.age,
    required this.avatarUrl,
    required this.currentWeightKg,
    required this.targetWeightKg,
  });
}

class HealthSettingsScreen extends StatefulWidget {
  const HealthSettingsScreen({super.key});

  @override
  State<HealthSettingsScreen> createState() => _HealthSettingsScreenState();
}

class _HealthSettingsScreenState extends State<HealthSettingsScreen>
    with SingleTickerProviderStateMixin {
  static const _mint = Color(0xFF95D3BB);
  static const _forest = Color(0xFF2F5D50);
  static Color get _sage => AppColors.secondarySage;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _obsidian => AppColors.backgroundObsidian;

  late AnimationController _anim;

  // Track modified state for the Save button
  bool _hasUnsavedChanges = false;

  // Selected Dog Profile
  int _dogIndex = 0;
  final List<DogSettingProfile> _dogs = const [
    DogSettingProfile(
      name: 'Odin',
      breed: 'Malinois',
      age: '4 yrs',
      avatarUrl:
          'assets/images/photo_viewer_1.jpg',
      currentWeightKg: 29.8,
      targetWeightKg: 30.5,
    ),
    DogSettingProfile(
      name: 'Rex',
      breed: 'German Shepherd',
      age: '4 yrs',
      avatarUrl:
          'assets/images/photo_viewer_2.jpg',
      currentWeightKg: 28.4,
      targetWeightKg: 29.0,
    ),
    DogSettingProfile(
      name: 'Luna',
      breed: 'Border Collie',
      age: '2 yrs',
      avatarUrl:
          'assets/images/photo_viewer_1.jpg',
      currentWeightKg: 19.2,
      targetWeightKg: 20.0,
    ),
    DogSettingProfile(
      name: 'Fenris',
      breed: 'Working Malinois',
      age: '3 yrs',
      avatarUrl:
          'assets/images/photo_viewer_2.jpg',
      currentWeightKg: 31.0,
      targetWeightKg: 31.5,
    ),
  ];
  DogSettingProfile get _dog => _dogs[_dogIndex];

  // Settings State
  String _weightUnit = 'kg'; // 'kg' or 'lbs'
  late double _targetWeight; // in current weight unit
  late double _targetTolerance; // in current weight unit (e.g. +/- 1.5 kg)
  int _selectedChartPointIndex = -1;

  // Reminders & Notifications Preferences
  bool _healthNotifications = true;
  TimeOfDay _defaultReminderTime = const TimeOfDay(hour: 9, minute: 0);
  String _medLeadTime = '15 minutes before';
  String _vaxWarningLead = '30 days before';
  bool _quietHoursEnabled = true;
  bool _soundAlerts = true;

  @override
  void initState() {
    super.initState();
    _targetWeight = _dog.targetWeightKg;
    _targetTolerance = 1.5;
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _markChanged() {
    if (!_hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  // Weight conversions
  double _kgToLbs(double kg) => kg * 2.20462;
  double _lbsToKg(double lbs) => lbs / 2.20462;

  void _setWeightUnit(String unit) {
    if (_weightUnit == unit) return;
    setState(() {
      if (unit == 'lbs') {
        _targetWeight = _kgToLbs(_targetWeight);
        _targetTolerance = _kgToLbs(_targetTolerance);
      } else {
        _targetWeight = _lbsToKg(_targetWeight);
        _targetTolerance = _lbsToKg(_targetTolerance);
      }
      _weightUnit = unit;
      _markChanged();
      _anim.forward(from: 0);
    });
  }

  Future<void> _selectDefaultReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _defaultReminderTime,
    );
    if (picked != null) {
      setState(() => _defaultReminderTime = picked);
      _markChanged();
    }
  }

  void _saveSettings() {
    setState(() => _hasUnsavedChanges = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _forest,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Settings saved successfully for ${_dog.name}',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDogSelectorSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Configure Health Settings For',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ..._dogs.asMap().entries.map((entry) {
                final idx = entry.key;
                final dog = entry.value;
                final isSelected = _dogIndex == idx;
                return InkWell(
                  onTap: () {
                    setState(() {
                      _dogIndex = idx;
                      _targetWeight = _weightUnit == 'lbs'
                          ? _kgToLbs(dog.targetWeightKg)
                          : dog.targetWeightKg;
                      _hasUnsavedChanges = false;
                      _anim.forward(from: 0);
                    });
                    Navigator.pop(ctx);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected ? _forest.withValues(alpha: 0.25) : _obsidian,
                      border: Border.all(
                        color: isSelected ? _mint : AppColors.cardBorder,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFF272B29),
                          backgroundImage: appImageProvider(dog.avatarUrl),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dog.name,
                                style: TextStyle(
                                  color: isSelected ? _mint : AppColors.primaryTextOffWhite,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${dog.breed} · ${dog.age}',
                                style: TextStyle(
                                  color: AppColors.secondaryTextStoneGrey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected) const UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showWeightUnitSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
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
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Select Weight Unit',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              _buildUnitOption(
                title: 'Kilograms (kg)',
                subtitle: 'Standard metric measurement (Default)',
                isSelected: _weightUnit == 'kg',
                onTap: () {
                  Navigator.pop(ctx);
                  _setWeightUnit('kg');
                },
              ),
              const SizedBox(height: 8),
              _buildUnitOption(
                title: 'Pounds (lbs)',
                subtitle: 'Imperial measurement unit (1 kg ≈ 2.20 lbs)',
                isSelected: _weightUnit == 'lbs',
                onTap: () {
                  Navigator.pop(ctx);
                  _setWeightUnit('lbs');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUnitOption({
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? _forest.withValues(alpha: 0.25) : _obsidian,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _mint : AppColors.cardBorder,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? _mint : AppColors.primaryTextOffWhite,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.secondaryTextStoneGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected) const UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: _buildBottomNav(),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dog Selector Card
              _buildDogSelectorCard(),
              const SizedBox(height: 24),

              // WEIGHT SECTION
              _buildSectionTitle('WEIGHT'),
              const SizedBox(height: 8),
              _buildMeasurementUnitsCard(),
              const SizedBox(height: 24),

              // TARGET WEIGHT & CORRIDOR ANIMATED GRAPH
              _buildSectionTitle('TARGET WEIGHT & HEALTHY CORRIDOR'),
              const SizedBox(height: 8),
              _buildAnimatedTargetWeightCard(),
              const SizedBox(height: 24),

              // REMINDER & NOTIFICATION PREFERENCES
              _buildSectionTitle('HEALTH REMINDERS & ALERTS'),
              const SizedBox(height: 8),
              _buildReminderPreferencesCard(),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: _carbon,
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: UlvenikIcon(UlvenikIcons.back, color: _sage),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: Text(
        'Health Settings',
        style: TextStyle(
          color: AppColors.primaryTextOffWhite,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(
            child: TextButton(
              onPressed: _hasUnsavedChanges ? _saveSettings : null,
              style: TextButton.styleFrom(
                foregroundColor: _hasUnsavedChanges ? _mint : AppColors.secondaryTextStoneGrey,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                backgroundColor: _hasUnsavedChanges
                    ? _forest.withValues(alpha: 0.3)
                    : Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                'Save',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _hasUnsavedChanges
                      ? _mint
                      : AppColors.secondaryTextStoneGrey.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          color: AppColors.cardBorder,
          height: 1,
        ),
      ),
    );
  }

  Widget _buildDogSelectorCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          InkWell(
            onTap: _showDogSelectorSheet,
            borderRadius: BorderRadius.circular(10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _forest, width: 2),
                        image: DecorationImage(
                          image: appImageProvider(_dog.avatarUrl),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dog.name,
                          style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_dog.breed} · ${_dog.age}',
                          style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Icon(Icons.expand_more, color: _sage),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.cardBorder),
              ),
            ),
            child: Text(
              'Settings apply to this dog only',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.secondaryTextStoneGrey,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildMeasurementUnitsCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: _showWeightUnitSheet,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.monitor_weight_outlined, color: _sage, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Weight Unit',
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _weightUnit == 'kg' ? 'Kilograms (kg)' : 'Pounds (lbs)',
                      style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              UlvenikIcon(UlvenikIcons.details, color: _sage, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ANIMATED & INTERACTIVE TARGET WEIGHT GRAPH
  // ==========================================

  Widget _buildAnimatedTargetWeightCard() {
    final unit = _weightUnit;
    final currentWeight = unit == 'lbs' ? _kgToLbs(_dog.currentWeightKg) : _dog.currentWeightKg;
    final minSafe = _targetWeight - _targetTolerance;
    final maxSafe = _targetWeight + _targetTolerance;

    // Simulated 6-month projected weight curve
    final List<FlSpot> spots = [
      FlSpot(0, currentWeight - (unit == 'lbs' ? 2.2 : 1.0)),
      FlSpot(1, currentWeight - (unit == 'lbs' ? 1.3 : 0.6)),
      FlSpot(2, currentWeight - (unit == 'lbs' ? 0.4 : 0.2)),
      FlSpot(3, currentWeight),
      FlSpot(4, _targetWeight - (unit == 'lbs' ? 0.4 : 0.2)),
      FlSpot(5, _targetWeight),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IDEAL BODY CONDITION CORRIDOR',
                      style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            'Target: ${_targetWeight.toStringAsFixed(1)} $unit',
                            style: TextStyle(
                              color: AppColors.primaryTextOffWhite,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _forest.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '±${_targetTolerance.toStringAsFixed(1)}$unit',
                              style: const TextStyle(color: _mint, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Quick Stepper
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.remove_circle_outline, color: _sage, size: 22),
                    onPressed: () {
                      setState(() {
                        _targetWeight -= (unit == 'lbs' ? 0.5 : 0.2);
                        _markChanged();
                      });
                    },
                  ),
                  IconButton(
                    icon: const UlvenikIcon(UlvenikIcons.add, color: _mint, size: 22),
                    onPressed: () {
                      setState(() {
                        _targetWeight += (unit == 'lbs' ? 0.5 : 0.2);
                        _markChanged();
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Animated fl_chart LineChart with touch scrubber
          SizedBox(
            height: 140,
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, child) {
                final progress = _anim.value;
                return LineChart(
                  LineChartData(
                    minY: minSafe - (unit == 'lbs' ? 3.0 : 1.5),
                    maxY: maxSafe + (unit == 'lbs' ? 3.0 : 1.5),
                    lineTouchData: LineTouchData(
                      enabled: true,
                      handleBuiltInTouches: true,
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => const Color(0xFF272B29),
                        tooltipBorder: BorderSide(color: AppColors.cardBorder),
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final month = ['Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'][spot.spotIndex];
                            return LineTooltipItem(
                              '$month\n',
                              const TextStyle(color: _mint, fontWeight: FontWeight.bold, fontSize: 12),
                              children: [
                                TextSpan(
                                  text: '${spot.y.toStringAsFixed(1)} $unit',
                                  style: TextStyle(
                                    color: AppColors.primaryTextOffWhite,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            );
                          }).toList();
                        },
                      ),
                      touchCallback: (event, response) {
                        if (response?.lineBarSpots != null &&
                            response!.lineBarSpots!.isNotEmpty &&
                            event is FlTapUpEvent) {
                          setState(() {
                            _selectedChartPointIndex = response.lineBarSpots!.first.spotIndex;
                          });
                        }
                      },
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: unit == 'lbs' ? 2 : 1,
                      getDrawingHorizontalLine: (val) {
                        if ((val - _targetWeight).abs() < 0.2) {
                          return FlLine(color: _mint.withValues(alpha: 0.4), strokeWidth: 1, dashArray: [4, 4]);
                        }
                        return FlLine(color: Colors.white.withValues(alpha: 0.04), strokeWidth: 1);
                      },
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          interval: unit == 'lbs' ? 4 : 2,
                          getTitlesWidget: (val, meta) => Text(
                            '${val.toInt()}$unit',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 10),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          getTitlesWidget: (val, meta) {
                            final idx = val.toInt();
                            const months = ['Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'];
                            if (idx < 0 || idx >= months.length) return const SizedBox();
                            final isSel = idx == _selectedChartPointIndex;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                months[idx],
                                style: TextStyle(
                                  color: isSel ? _mint : AppColors.secondaryTextStoneGrey,
                                  fontSize: 11,
                                  fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots.map((s) => FlSpot(s.x, s.y * progress)).toList(),
                        isCurved: true,
                        curveSmoothness: 0.35,
                        color: _forest,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              _mint.withValues(alpha: 0.2),
                              _forest.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (spot, pct, barData, i) {
                            final isTarget = i == spots.length - 1;
                            return FlDotCirclePainter(
                              radius: isTarget ? 5 : 3.5,
                              color: isTarget ? _mint : _carbon,
                              strokeColor: isTarget ? AppColors.primaryTextOffWhite : _forest,
                              strokeWidth: 2,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Min Safe: ${minSafe.toStringAsFixed(1)}$unit',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Max Healthy: ${maxSafe.toStringAsFixed(1)}$unit',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReminderPreferencesCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          // Health Notifications Toggle
          SwitchListTile(
            activeThumbColor: _mint,
            activeTrackColor: _forest,
            inactiveTrackColor: const Color(0xFF272B29),
            secondary: UlvenikIcon(UlvenikIcons.notifications, color: _sage, size: 22),
            title: Text(
              'Health Notifications',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              'Turn health reminders and notifications on or off',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12),
            ),
            value: _healthNotifications,
            onChanged: (val) {
              setState(() => _healthNotifications = val);
              _markChanged();
            },
          ),
          Divider(height: 1, color: AppColors.cardBorder),

          // Default Reminder Time
          InkWell(
            onTap: _selectDefaultReminderTime,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.trainingTime, color: _sage, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Default Reminder Time',
                          style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Preferred default time for Health reminders',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _defaultReminderTime.format(context),
                    style: const TextStyle(color: _mint, fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(width: 6),
                  UlvenikIcon(UlvenikIcons.details, color: _sage, size: 20),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.cardBorder),

          // Medication Lead Time
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.alarm_on_outlined, color: _sage, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Medication Advance Alert',
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _medLeadTime,
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                DropdownButton<String>(
                  value: _medLeadTime,
                  underline: const SizedBox(),
                  dropdownColor: _carbon,
                  style: const TextStyle(color: _mint, fontWeight: FontWeight.w600, fontSize: 13),
                  items: const [
                    DropdownMenuItem(value: 'At dose time', child: Text('At dose time')),
                    DropdownMenuItem(value: '15 minutes before', child: Text('15 min before')),
                    DropdownMenuItem(value: '30 minutes before', child: Text('30 min before')),
                    DropdownMenuItem(value: '1 hour before', child: Text('1 hour before')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _medLeadTime = val);
                      _markChanged();
                    }
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.cardBorder),

          // Vaccine Warning Lead
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                UlvenikIcon(UlvenikIcons.health, color: _sage, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vaccine Expiry Warning',
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _vaxWarningLead,
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                DropdownButton<String>(
                  value: _vaxWarningLead,
                  underline: const SizedBox(),
                  dropdownColor: _carbon,
                  style: const TextStyle(color: _mint, fontWeight: FontWeight.w600, fontSize: 13),
                  items: const [
                    DropdownMenuItem(value: '7 days before', child: Text('7 days before')),
                    DropdownMenuItem(value: '14 days before', child: Text('14 days before')),
                    DropdownMenuItem(value: '30 days before', child: Text('30 days before')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _vaxWarningLead = val);
                      _markChanged();
                    }
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.cardBorder),

          // Quiet Hours Switch
          SwitchListTile(
            activeThumbColor: _mint,
            activeTrackColor: _forest,
            inactiveTrackColor: const Color(0xFF272B29),
            secondary: Icon(Icons.nightlight_round_outlined, color: _sage, size: 22),
            title: Text(
              'Quiet Hours (10 PM - 7 AM)',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              'Mute non-urgent health alarms at night',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12),
            ),
            value: _quietHoursEnabled,
            onChanged: (val) {
              setState(() => _quietHoursEnabled = val);
              _markChanged();
            },
          ),
          Divider(height: 1, color: AppColors.cardBorder),

          // Sound Alert Toggle
          SwitchListTile(
            activeThumbColor: _mint,
            activeTrackColor: _forest,
            inactiveTrackColor: const Color(0xFF272B29),
            secondary: Icon(Icons.volume_up_outlined, color: _sage, size: 22),
            title: Text(
              'Audible Health Chimes',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              'Play custom Nordic chime for dosage alarms',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12),
            ),
            value: _soundAlerts,
            onChanged: (val) {
              setState(() => _soundAlerts = val);
              _markChanged();
            },
          ),
        ],
      ),
    );
  }



  // Bottom Navigation Bar (Matches HTML & Screenshot)
  Widget _buildBottomNav() {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: _carbon,
        border: Border(
          top: BorderSide(color: AppColors.cardBorder),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(Icons.home_outlined, 'Home', false),
          _buildNavItem(Icons.pets, 'Dogs', true),
          _buildNavItem(Icons.fitness_center_outlined, 'Training', false),
          _buildNavItem(Icons.event_note_outlined, 'Timeline', false),
          _buildNavItem(Icons.more_horiz_outlined, 'More', false),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isSelected) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          UlvenikIcon.fromMaterial(
            icon,
            color: isSelected ? _mint : AppColors.secondaryTextStoneGrey,
            size: 22,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? _mint : AppColors.secondaryTextStoneGrey,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
