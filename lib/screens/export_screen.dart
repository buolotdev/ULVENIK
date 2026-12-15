import 'package:flutter/material.dart';
import '../data/app_settings.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import 'package:fl_chart/fl_chart.dart';
import 'sc_settings_screen.dart';
import '../l10n/app_strings.dart';

/// Item representing a previously generated export file in Export History.
class ExportHistoryItem {
  final String id;
  final String fileName;
  final String dateLabel;
  final String format; // 'PDF', 'CSV', 'JSON'
  final String fileSize;
  final int sessionCount;
  final String dogName;

  const ExportHistoryItem({
    required this.id,
    required this.fileName,
    required this.dateLabel,
    required this.format,
    required this.fileSize,
    required this.sessionCount,
    this.dogName = 'Murphy',
  });
}

/// Preview data point for the interactive animated training volume chart.
class ExportChartPoint {
  final String label;
  final double sessionCount;
  final double loadPoints;
  final String detail;

  const ExportChartPoint({
    required this.label,
    required this.sessionCount,
    required this.loadPoints,
    required this.detail,
  });
}

class ExportScreen extends StatefulWidget {
  final bool initialEmpty;
  final String dogName;

  const ExportScreen({
    super.key,
    this.initialEmpty = false,
    this.dogName = 'Murphy',
  });

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen>
    with SingleTickerProviderStateMixin {
  // ─── Theme Colors (Faithful to Figma & Ulvenik Design Tokens) ───────────────
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _surface => AppColors.surfaceElevated;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _surfaceHigh => AppColors.surfaceElevated;
  static const _forest = Color(0xFF2F5D50);
  static Color get _mint => AppColors.accentMint;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _errorRed => AppColors.destructiveText;

  static final _hairlineBorder =
      Border.all(color: AppColors.cardBorder);

  // ─── Dual Screen State: Empty State vs Configured State ────────────────────
  late bool _isEmptyState;
  late String _currentDog;
  // ─── STATE 1: Configured Populated State Variables (Screenshot 1) ──────────
  String _scopeType = 'range'; // 'all' or 'range'
  String _selectedDateRange = 'Last 30 Days';
  DateTimeRange? _customRange;

  final List<String> _dateRangePresets = const [
    'Last 7 Days',
    'Last 30 Days',
    'Last 90 Days',
    'This Year',
    'All Time',
    'Custom',
  ];

  late Map<String, bool> _includeDataConfigured;
  String _exportFormatConfigured = 'PDF';
  late TextEditingController _fileNameConfiguredController;
  bool _isCustomFileName = false;
  late List<ExportHistoryItem> _history;

  // ─── STATE 2: Empty History State Variables (Screenshot 2) ─────────────────
  late Map<String, bool> _includeDataEmpty;
  String? _exportFormatEmpty;
  late TextEditingController _fileNameEmptyController;

  // Chart Animation & Interactive Tooltip State
  late AnimationController _chartAnimController;
  late Animation<double> _chartProgress;
  int _touchedBarIndex = -1;

  @override
  void initState() {
    super.initState();
    _isEmptyState = widget.initialEmpty;
    _currentDog = widget.dogName;
    // Configured state defaults: actual S&C information available on the platform
    _includeDataConfigured = {
      'Session Details': true,
      'Custom Metrics': true,
      'Notes': true,
      'Statistics': true,
      'Goals': true,
      'Equipment': true,
      'Tags': true,
      'Photos': true,
      'Videos': true,
      'Activity Insights': false,
      'Location': false,
      'Weather': false,
    };

    _fileNameConfiguredController = TextEditingController(
      text: '${_currentDog}_Strength_Conditioning_July_2027.pdf',
    );

    _history = [
      ExportHistoryItem(
        id: 'exp-1',
        fileName: '${_currentDog}_Strength_Conditioning_July_2027.pdf',
        dateLabel: '15 Jul 2027 · PDF',
        format: 'PDF',
        fileSize: '2.4 MB',
        sessionCount: 28,
        dogName: _currentDog,
      ),
      ExportHistoryItem(
        id: 'exp-2',
        fileName: '${_currentDog}_SC_June_2027_Training.csv',
        dateLabel: '2 Jun 2027 · CSV',
        format: 'CSV',
        fileSize: '640 KB',
        sessionCount: 24,
        dogName: _currentDog,
      ),
      ExportHistoryItem(
        id: 'exp-3',
        fileName: '${_currentDog}_Spring_Endurance_Telemetry.json',
        dateLabel: '18 May 2027 · JSON',
        format: 'JSON',
        fileSize: '1.1 MB',
        sessionCount: 19,
        dogName: _currentDog,
      ),
    ];

    // Empty state defaults: actual S&C information available on the platform
    _includeDataEmpty = {
      'Session Details': false,
      'Custom Metrics': false,
      'Notes': false,
      'Statistics': false,
      'Goals': false,
      'Equipment': false,
      'Tags': false,
      'Photos': false,
      'Videos': false,
      'Activity Insights': false,
      'Location': false,
      'Weather': false,
    };

    _fileNameEmptyController = TextEditingController();

    _chartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _chartProgress = CurvedAnimation(
      parent: _chartAnimController,
      curve: Curves.easeOutCubic,
    );
    _chartAnimController.forward();
  }

  @override
  void dispose() {
    _chartAnimController.dispose();
    _fileNameConfiguredController.dispose();
    _fileNameEmptyController.dispose();
    super.dispose();
  }

  // ─── Helper: Update File Name dynamically unless manually edited ───────────
  void _updateDefaultFileName() {
    if (_isCustomFileName) return;
    final ext = (_isEmptyState
            ? (_exportFormatEmpty ?? 'PDF')
            : _exportFormatConfigured)
        .toLowerCase()
        .replaceAll(' summary', '');
    final rangeStr = _selectedDateRange.replaceAll(' ', '_');
    final dogStr = _currentDog;
    setState(() {
      _fileNameConfiguredController.text =
          '${dogStr}_Strength_Conditioning_${rangeStr}_2027.$ext';
      if (_isEmptyState) {
        _fileNameEmptyController.text =
            '${dogStr}_Strength_Conditioning_${rangeStr}_2027.$ext';
      }
    });
  }

  // ─── Chart Data Based on Selected Date Range ───────────────────────────────
  List<ExportChartPoint> get _chartPoints {
    switch (_selectedDateRange) {
      case 'Last 7 Days':
        return const [
          ExportChartPoint(label: 'Mon', sessionCount: 2, loadPoints: 120, detail: '2 Sessions · 50 min'),
          ExportChartPoint(label: 'Tue', sessionCount: 1, loadPoints: 90, detail: '1 Session · 30 min'),
          ExportChartPoint(label: 'Wed', sessionCount: 3, loadPoints: 180, detail: '3 Sessions · 75 min'),
          ExportChartPoint(label: 'Thu', sessionCount: 1, loadPoints: 60, detail: '1 Session · 20 min'),
          ExportChartPoint(label: 'Fri', sessionCount: 2, loadPoints: 150, detail: '2 Sessions · 60 min'),
          ExportChartPoint(label: 'Sat', sessionCount: 3, loadPoints: 210, detail: '3 Sessions · 90 min'),
          ExportChartPoint(label: 'Sun', sessionCount: 1, loadPoints: 40, detail: '1 Recovery Walk'),
        ];
      case 'Last 90 Days':
        return const [
          ExportChartPoint(label: 'May W1', sessionCount: 7, loadPoints: 520, detail: '7 Sessions'),
          ExportChartPoint(label: 'May W3', sessionCount: 9, loadPoints: 680, detail: '9 Sessions'),
          ExportChartPoint(label: 'Jun W1', sessionCount: 6, loadPoints: 490, detail: '6 Sessions'),
          ExportChartPoint(label: 'Jun W3', sessionCount: 8, loadPoints: 610, detail: '8 Sessions'),
          ExportChartPoint(label: 'Jul W1', sessionCount: 10, loadPoints: 740, detail: '10 Sessions'),
          ExportChartPoint(label: 'Jul W3', sessionCount: 8, loadPoints: 630, detail: '8 Sessions'),
        ];
      case 'This Year':
      case 'All Time':
        return const [
          ExportChartPoint(label: 'Jan', sessionCount: 18, loadPoints: 1400, detail: '18 Sessions'),
          ExportChartPoint(label: 'Feb', sessionCount: 22, loadPoints: 1720, detail: '22 Sessions'),
          ExportChartPoint(label: 'Mar', sessionCount: 25, loadPoints: 1950, detail: '25 Sessions'),
          ExportChartPoint(label: 'Apr', sessionCount: 20, loadPoints: 1560, detail: '20 Sessions'),
          ExportChartPoint(label: 'May', sessionCount: 26, loadPoints: 2040, detail: '26 Sessions'),
          ExportChartPoint(label: 'Jun', sessionCount: 24, loadPoints: 1880, detail: '24 Sessions'),
          ExportChartPoint(label: 'Jul', sessionCount: 28, loadPoints: 2190, detail: '28 Sessions'),
        ];
      case 'Last 30 Days':
      default:
        return const [
          ExportChartPoint(label: 'W1', sessionCount: 6, loadPoints: 480, detail: '6 Sessions · Treadmill & Hills'),
          ExportChartPoint(label: 'W2', sessionCount: 8, loadPoints: 640, detail: '8 Sessions · Agility & Carries'),
          ExportChartPoint(label: 'W3', sessionCount: 5, loadPoints: 390, detail: '5 Sessions · Swimming Intervals'),
          ExportChartPoint(label: 'W4', sessionCount: 9, loadPoints: 720, detail: '9 Sessions · Peak Conditioning'),
        ];
    }
  }

  int get _totalSessionsToExport {
    int sum = 0;
    for (final p in _chartPoints) {
      sum += p.sessionCount.toInt();
    }
    return sum > 0 ? sum : 28;
  }

  // ─── Actions ───────────────────────────────────────────────────────────────

  void _toggleAllIncludeDataConfigured(bool selectAll) {
    setState(() {
      for (final key in _includeDataConfigured.keys) {
        _includeDataConfigured[key] = selectAll;
      }
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      builder: (context, child) {
        final base = AppSettings.instance.isDark ? ThemeData.dark() : ThemeData.light();
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: _forest,
              onPrimary: AppColors.onForestGreen,
              surface: _carbon,
              onSurface: _offWhite,
              secondary: _mint,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: _carbon,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      if (!mounted) return;
      setState(() {
        _customRange = picked;
        _selectedDateRange = 'Custom';
        _chartAnimController.reset();
        _chartAnimController.forward();
      });
      _updateDefaultFileName();
    }
  }

  void _triggerExportGeneration() {
    final activeData = _isEmptyState ? _includeDataEmpty : _includeDataConfigured;
    final selectedCount = activeData.values.where((v) => v).length;

    if (selectedCount == 0 && _isEmptyState) {
      return;
    }

    final format = _isEmptyState
        ? (_exportFormatEmpty ?? 'PDF')
        : _exportFormatConfigured;

    final rawName = _isEmptyState
        ? _fileNameEmptyController.text.trim()
        : _fileNameConfiguredController.text.trim();

    final filename = rawName.isEmpty
        ? '${_currentDog}_Strength_Conditioning_Export.${format.toLowerCase().replaceAll(" summary", "")}'
        : rawName;

    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _ExportProgressModal(
        fileName: filename,
        format: format,
        sessionCount: _totalSessionsToExport,
        onFinished: () {
          Navigator.pop(ctx);
          final newItem = ExportHistoryItem(
            id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
            fileName: filename,
            dateLabel: 'Just now · $format',
            format: format.contains('PDF') ? 'PDF' : (format.contains('CSV') ? 'CSV' : 'JSON'),
            fileSize: '1.8 MB',
            sessionCount: _totalSessionsToExport,
            dogName: _currentDog,
          );

          setState(() {
            _history.insert(0, newItem);
            _isEmptyState = false; // Transition to populated configured state with new item visible!
          });
        },
      ),
    );
  }

  void _handleReDownload(ExportHistoryItem item) {}

  void _showItemOptions(ExportHistoryItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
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
            const SizedBox(height: 18),
            UText(
              item.fileName,
              style: TextStyle(
                color: _offWhite,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            UText(
              '${item.dateLabel} · ${item.fileSize} · ${item.sessionCount} Sessions',
              style: TextStyle(color: _stoneGrey, fontSize: 12),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(Icons.share_outlined, color: _mint),
              title: UText('Share File', style: TextStyle(color: _offWhite)),
              contentPadding: EdgeInsets.zero,
              onTap: () {
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(Icons.download_outlined, color: _offWhite),
              title: UText('Save to Local Storage', style: TextStyle(color: _offWhite)),
              contentPadding: EdgeInsets.zero,
              onTap: () {
                Navigator.pop(ctx);
                _handleReDownload(item);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: _errorRed),
              title: UText('Delete from History', style: TextStyle(color: _errorRed)),
              contentPadding: EdgeInsets.zero,
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _history.removeWhere((h) => h.id == item.id);
                  if (_history.isEmpty) _isEmptyState = true;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // ─── Build Method ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: _mint),
          tooltip: AppStrings.tr('Back'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: GestureDetector(
          onDoubleTap: () {
            setState(() => _isEmptyState = !_isEmptyState);
          },
          child: UText(
            'Export',
            style: TextStyle(
              color: _offWhite,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        centerTitle: false,
        actions: [
          // Quick Toggle Complete Empty State vs Configured State Button
          IconButton(
            tooltip: _isEmptyState
                ? 'Switch to Configured State'
                : 'Switch to Empty State',
            icon: UlvenikIcon.fromMaterial(
              _isEmptyState ? Icons.inventory_2_outlined : Icons.inventory_2,
              color: _mint,
              size: 22,
            ),
            onPressed: () {
              setState(() => _isEmptyState = !_isEmptyState);
            },
          ),
          PopupMenuButton<String>(
            icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: _stoneGrey),
            tooltip: AppStrings.tr('Options'),
            color: _carbon,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (val) {
              if (val == 'toggle') {
                setState(() => _isEmptyState = !_isEmptyState);
              } else if (val == 'reset') {
                setState(() {
                  _selectedDateRange = 'Last 30 Days';
                  _exportFormatConfigured = 'PDF';
                  _isCustomFileName = false;
                  for (final k in _includeDataConfigured.keys) {
                    _includeDataConfigured[k] = true;
                  }
                  _scopeType = 'range';
                  for (final k in _includeDataEmpty.keys) {
                    _includeDataEmpty[k] = false;
                  }
                  _exportFormatEmpty = null;
                  _fileNameEmptyController.clear();
                  _updateDefaultFileName();
                });
              } else if (val == 'clear') {
                setState(() {
                  _history.clear();
                  _isEmptyState = true;
                });
              } else if (val == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SCSettingsScreen(),
                  ),
                );
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'toggle',
                child: Row(
                  children: [
                    UlvenikIcon.fromMaterial(
                      _isEmptyState ? Icons.visibility : Icons.visibility_off,
                      color: _mint,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    UText(
                      _isEmptyState
                          ? 'View Configured State'
                          : 'View Empty State',
                      style: TextStyle(color: _offWhite, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.refresh, color: _offWhite, size: 18),
                    SizedBox(width: 10),
                    UText('Reset Configuration', style: TextStyle(color: _offWhite, fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_outlined, color: _errorRed, size: 18),
                    SizedBox(width: 10),
                    UText('Clear Export History', style: TextStyle(color: _errorRed, fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, color: _mint, size: 18),
                    SizedBox(width: 10),
                    UText('S & C Settings', style: TextStyle(color: _mint, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      // Clean separation of states: Complete Empty State view vs Complete Configured State view
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        physics: const BouncingScrollPhysics(),
        child: _isEmptyState
            ? _buildEmptyStateView()
            : _buildConfiguredStateView(),
      ),
    );
  }

  // ===========================================================================
  // STATE 1: COMPLETE CONFIGURED STATE VIEW (Screenshot 1 / Figma Frame 2)
  // ===========================================================================

  Widget _buildConfiguredStateView() {
    final areAllSelected = _includeDataConfigured.values.every((v) => v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── Section 1: EXPORT SCOPE ─────────────────────────────────────────
        _buildSectionHeader('EXPORT SCOPE'),
        const SizedBox(height: 12),
        _buildExportScopeCardConfigured(),
        const SizedBox(height: 24),

        // ─── Section 2: DATE RANGE ───────────────────────────────────────────
        _buildSectionHeader('DATE RANGE'),
        const SizedBox(height: 12),
        _buildDateRangeSelector(),
        const SizedBox(height: 24),

        // ─── Section 3: INCLUDE DATA ─────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionHeader('INCLUDE DATA'),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              ),
              onPressed: () => _toggleAllIncludeDataConfigured(!areAllSelected),
              child: UText(
                areAllSelected ? 'Deselect All' : 'Select All',
                style: TextStyle(
                  color: _mint,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildIncludeDataGridConfigured(),
        const SizedBox(height: 24),

        // ─── Section 4: DATA PREVIEW (INTERACTIVE GRAPH) ─────────────────────
        _buildInteractiveChartPreview(),
        const SizedBox(height: 24),

        // ─── Section 5: EXPORT FORMAT ────────────────────────────────────────
        _buildSectionHeader('EXPORT FORMAT'),
        const SizedBox(height: 12),
        _buildFormatSelectorConfigured(),
        const SizedBox(height: 24),

        // ─── Section 6: FILE NAME ────────────────────────────────────────────
        _buildSectionHeader('FILE NAME'),
        const SizedBox(height: 12),
        _buildFileNameInputConfigured(),
        const SizedBox(height: 6),
        UText(
          'Tap to rename before exporting',
          style: TextStyle(color: _stoneGrey, fontSize: 12),
        ),
        const SizedBox(height: 20),

        // ─── Section 7: GENERATE BUTTON ──────────────────────────────────────
        _buildGenerateButtonConfigured(),
        const SizedBox(height: 28),

        // ─── Section 8: EXPORT HISTORY ───────────────────────────────────────
        _buildSectionHeader('EXPORT HISTORY'),
        const SizedBox(height: 12),
        _buildPopulatedHistoryList(),
      ],
    );
  }

  // ─── CONFIGURED SUB-WIDGETS ────────────────────────────────────────────────

  Widget _buildExportScopeCardConfigured() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(10),
        border: _hairlineBorder,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Option 1: All Time Data
          InkWell(
            onTap: () {
              setState(() {
                _scopeType = 'all';
                _selectedDateRange = 'All Time';
                _chartAnimController.reset();
                _chartAnimController.forward();
              });
              _updateDefaultFileName();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _scopeType == 'all'
                    ? _forest.withValues(alpha: 0.12)
                    : Colors.transparent,
                border: Border(
                  bottom: BorderSide(color: AppColors.cardBorder, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  UText(
                    'All Time Data',
                    style: TextStyle(
                      color: _scopeType == 'all' ? _mint : _offWhite,
                      fontSize: 13,
                      fontWeight:
                          _scopeType == 'all' ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  _scopeType == 'all'
                      ? UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20)
                      : Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.cardBorder, width: 1.5),
                          ),
                        ),
                ],
              ),
            ),
          ),

          // Option 2: Selected Date Range
          InkWell(
            onTap: () {
              setState(() {
                _scopeType = 'range';
                if (_selectedDateRange == 'All Time') {
                  _selectedDateRange = 'Last 30 Days';
                }
                _chartAnimController.reset();
                _chartAnimController.forward();
              });
              _updateDefaultFileName();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: _scopeType == 'range'
                  ? _forest.withValues(alpha: 0.12)
                  : Colors.transparent,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  UText(
                    'Selected Date Range',
                    style: TextStyle(
                      color: _scopeType == 'range' ? _mint : _offWhite,
                      fontSize: 13,
                      fontWeight:
                          _scopeType == 'range' ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  _scopeType == 'range'
                      ? UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20)
                      : Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.cardBorder, width: 1.5),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRangeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: _dateRangePresets.map((preset) {
        final isSelected = _selectedDateRange == preset;
        final isCustom = preset == 'Custom';

        return InkWell(
          onTap: () {
            if (isCustom) {
              _pickCustomDateRange();
            } else {
              setState(() {
                _selectedDateRange = preset;
                _chartAnimController.reset();
                _chartAnimController.forward();
              });
              _updateDefaultFileName();
            }
          },
          borderRadius: BorderRadius.circular(9999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? _forest : _carbon,
              borderRadius: BorderRadius.circular(9999),
              border: isSelected
                  ? Border.all(color: _mint, width: 1)
                  : _hairlineBorder,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UText(
                  preset,
                  style: TextStyle(
                    color: isSelected ? _offWhite : _offWhite.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (isCustom) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.open_in_new,
                    size: 14,
                    color: isSelected ? _offWhite : _stoneGrey,
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildIncludeDataGridConfigured() {
    final keys = _includeDataConfigured.keys.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: keys.map((key) {
            final isChecked = _includeDataConfigured[key] ?? false;

            return InkWell(
              onTap: () {
                setState(() {
                  _includeDataConfigured[key] = !isChecked;
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: colWidth,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: _carbon,
                  borderRadius: BorderRadius.circular(8),
                  border: isChecked
                      ? Border.all(color: _forest, width: 1)
                      : _hairlineBorder,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: isChecked ? _forest : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: isChecked
                            ? Border.all(color: _mint, width: 1)
                            : Border.all(color: AppColors.cardBorder, width: 1),
                      ),
                      child: isChecked
                          ? Icon(Icons.check, size: 14, color: _offWhite)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: UText(
                        key,
                        style: TextStyle(
                          color: isChecked ? _offWhite : _stoneGrey,
                          fontSize: 12,
                          fontWeight:
                              isChecked ? FontWeight.w600 : FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildInteractiveChartPreview() {
    final points = _chartPoints;
    final maxPoints = points.map((p) => p.sessionCount).reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: UText(
                        'EXPORT DATA PREVIEW',
                        style: TextStyle(
                          color: _stoneGrey,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.05,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _forest.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: _mint.withValues(alpha: 0.3)),
                ),
                child: UText(
                  '$_totalSessionsToExport Sessions',
                  style: TextStyle(
                    color: _mint,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          UText(
            'Interactive telemetry over $_selectedDateRange. Tap any bar to view details.',
            style: TextStyle(color: _stoneGrey, fontSize: 12),
          ),
          const SizedBox(height: 16),

          // Bar Chart with FL Chart
          SizedBox(
            height: 140,
            child: AnimatedBuilder(
              animation: _chartProgress,
              builder: (context, _) {
                return BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: (maxPoints * 1.25).clamp(5, 50),
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => _surfaceHigh,
                        tooltipBorder: BorderSide(color: AppColors.cardBorder),
                        tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final point = points[group.x.toInt()];
                          return BarTooltipItem(
                            '${point.label}: ${point.sessionCount.toInt()} Sessions\n${point.detail}',
                            TextStyle(
                              color: _mint,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                      touchCallback: (event, response) {
                        if (response != null && response.spot != null) {
                          setState(() {
                            _touchedBarIndex = response.spot!.touchedBarGroupIndex;
                          });
                        }
                      },
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, meta) {
                            final idx = val.toInt();
                            if (idx >= 0 && idx < points.length) {
                              final isSelected = _touchedBarIndex == idx;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: UText(
                                  points[idx].label,
                                  style: TextStyle(
                                    color: isSelected ? _mint : _stoneGrey,
                                    fontSize: 11,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    barGroups: points.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final point = entry.value;
                      final isSelected = _touchedBarIndex == idx;

                      return BarChartGroupData(
                        x: idx,
                        barRods: [
                          BarChartRodData(
                            toY: point.sessionCount * _chartProgress.value,
                            color: isSelected ? _mint : _forest,
                            width: 18,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: (maxPoints * 1.25).clamp(5, 50),
                              color: AppColors.surfaceElevated,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  'Estimated payload size: ~${_exportFormatConfigured == "PDF" ? "2.4 MB" : (_exportFormatConfigured == "CSV" ? "540 KB" : "1.2 MB")}',
                  style: TextStyle(color: _stoneGrey, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 12, color: _mint),
                  const SizedBox(width: 4),
                  UText(
                    'AES-256 Encrypted',
                    style: TextStyle(color: _mint, fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormatSelectorConfigured() {
    final formats = [
      {
        'format': 'PDF',
        'title': 'PDF',
        'desc': 'Professional document, ideal for coaches and vets',
      },
      {
        'format': 'CSV',
        'title': 'CSV',
        'desc': 'Raw data format for spreadsheet analysis',
      },
      {
        'format': 'JSON',
        'title': 'JSON',
        'desc': 'Structured data for developers and APIs',
      },
    ];

    return Column(
      children: formats.map((item) {
        final fmt = item['format'] as String;
        final isSelected = _exportFormatConfigured == fmt;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () {
              setState(() {
                _exportFormatConfigured = fmt;
              });
              _updateDefaultFileName();
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isSelected
                    ? _forest.withValues(alpha: 0.12)
                    : _carbon,
                borderRadius: BorderRadius.circular(10),
                border: isSelected
                    ? Border.all(color: _forest, width: 1.5)
                    : _hairlineBorder,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? _forest : Colors.transparent,
                        border: isSelected
                            ? Border.all(color: _mint, width: 1.5)
                            : Border.all(color: AppColors.cardBorder, width: 1.5),
                      ),
                      child: isSelected
                          ? Center(
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _mint,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          item['title'] as String,
                          style: TextStyle(
                            color: _offWhite,
                            fontSize: 14,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        UText(
                          item['desc'] as String,
                          style: TextStyle(
                            color: _stoneGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFileNameInputConfigured() {
    return Container(
      decoration: BoxDecoration(
        color: _obsidian,
        borderRadius: BorderRadius.circular(10),
        border: _hairlineBorder,
      ),
      child: TextField(
        controller: _fileNameConfiguredController,
        style: TextStyle(
          color: _offWhite,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        onChanged: (val) {
          _isCustomFileName = true;
        },
        decoration: InputDecoration(
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintText: AppStrings.tr('Enter a file name...'),
          hintStyle: TextStyle(color: _stoneGrey.withValues(alpha: 0.5)),
          suffixIcon: IconButton(
            icon: UlvenikIcon(UlvenikIcons.edit, color: _stoneGrey, size: 20),
            tooltip: AppStrings.tr('Rename'),
            onPressed: () {
              FocusScope.of(context).requestFocus(FocusNode());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildGenerateButtonConfigured() {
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
        onPressed: _triggerExportGeneration,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.ios_share, size: 20, color: _offWhite),
            SizedBox(width: 8),
            UText(
              'Generate Export',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
            SizedBox(width: 8),
            UlvenikIcon(UlvenikIcons.details, size: 20, color: _offWhite),
          ],
        ),
      ),
    );
  }

  Widget _buildPopulatedHistoryList() {
    return Column(
      children: _history.map((item) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(10),
            border: _hairlineBorder,
          ),
          child: Row(
            children: [
              // Icon Badge
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _forest.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _mint.withValues(alpha: 0.2)),
                ),
                child: Center(
                  child: UlvenikIcon.fromMaterial(
                    item.format == 'PDF'
                        ? Icons.picture_as_pdf
                        : (item.format == 'CSV' ? Icons.table_chart : Icons.data_object),
                    color: _mint,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // File Metadata
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      item.fileName,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    UText(
                      '${item.dateLabel} · ${item.fileSize}',
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              // Action: Re-download / Options
              IconButton(
                icon: Icon(Icons.refresh, color: _stoneGrey),
                tooltip: AppStrings.tr('Re-export'),
                onPressed: () => _handleReDownload(item),
              ),
              IconButton(
                icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: _stoneGrey, size: 18),
                tooltip: AppStrings.tr('More actions'),
                onPressed: () => _showItemOptions(item),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ===========================================================================
  // STATE 2: COMPLETE EMPTY STATE VIEW (Screenshot 2 / Figma Frame 1)
  // ===========================================================================

  Widget _buildEmptyStateView() {
    final areAllSelected = _includeDataEmpty.values.every((v) => v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── Section 1: EXPORT SCOPE (Dog Selection & Date Range) ────────────
        _buildSectionHeader('EXPORT SCOPE'),
        const SizedBox(height: 12),
        _buildExportScopeCardConfigured(),
        const SizedBox(height: 16),
        _buildDateRangeSelector(),
        const SizedBox(height: 24),

        // ─── Section 2: INCLUDE DATA (12 Checkboxes) ─────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionHeader('INCLUDE DATA'),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              ),
              onPressed: () {
                setState(() {
                  for (final key in _includeDataEmpty.keys) {
                    _includeDataEmpty[key] = !areAllSelected;
                  }
                });
              },
              child: UText(
                areAllSelected ? 'Deselect All' : 'Select All',
                style: TextStyle(
                  color: _mint,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: _carbon,
            borderRadius: BorderRadius.circular(10),
            border: _hairlineBorder,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: _includeDataEmpty.keys.toList().asMap().entries.map((entry) {
              final idx = entry.key;
              final key = entry.value;
              final isChecked = _includeDataEmpty[key] ?? false;
              final isLast = idx == _includeDataEmpty.length - 1;

              return InkWell(
                onTap: () {
                  setState(() {
                    _includeDataEmpty[key] = !isChecked;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isChecked
                        ? _forest.withValues(alpha: 0.12)
                        : Colors.transparent,
                    border: isLast
                        ? null
                        : Border(
                            bottom: BorderSide(color: AppColors.cardBorder, width: 1),
                          ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: isChecked ? _forest : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                          border: isChecked
                              ? Border.all(color: _mint, width: 1)
                              : Border.all(color: AppColors.cardBorder, width: 1),
                        ),
                        child: isChecked
                            ? Icon(Icons.check, size: 14, color: _offWhite)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: UText(
                          key,
                          style: TextStyle(
                            color: isChecked
                                ? _offWhite
                                : _offWhite.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontWeight: isChecked ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),

        // ─── Section 3: EXPORT FORMAT (PDF, CSV, JSON) ───────────────────────
        _buildSectionHeader('EXPORT FORMAT'),
        const SizedBox(height: 12),
        Column(
          children: ['PDF', 'CSV', 'JSON'].map((fmt) {
            final isSelected = (_exportFormatEmpty ?? 'PDF') == fmt;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _exportFormatEmpty = fmt;
                  });
                  _updateDefaultFileName();
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _forest.withValues(alpha: 0.12)
                        : _carbon,
                    borderRadius: BorderRadius.circular(10),
                    border: isSelected
                        ? Border.all(color: _mint, width: 1.5)
                        : _hairlineBorder,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected ? _forest : Colors.transparent,
                          border: isSelected
                              ? Border.all(color: _mint, width: 1.5)
                              : Border.all(color: AppColors.cardBorder, width: 1.5),
                        ),
                        child: isSelected
                            ? Center(
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _mint,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      UText(
                        fmt,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 14,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),

        // ─── Section 4: FILE NAME ────────────────────────────────────────────
        _buildSectionHeader('FILE NAME'),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: _hairlineBorder,
          ),
          child: TextField(
            controller: _fileNameEmptyController,
            style: TextStyle(
              color: _offWhite,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              hintText: AppStrings.tr('Enter a file name...'),
              hintStyle: TextStyle(
                color: _stoneGrey.withValues(alpha: 0.6),
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // ─── Section 5: GENERATE BUTTON ──────────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _includeDataEmpty.values.any((v) => v)
                  ? _forest
                  : AppColors.surfaceElevated,
              foregroundColor: _includeDataEmpty.values.any((v) => v) ? AppColors.onForestGreen : _stoneGrey,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _triggerExportGeneration,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.file_download_outlined,
                  size: 18,
                  color: _includeDataEmpty.values.any((v) => v)
                      ? _offWhite
                      : _mint.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 8),
                UText(
                  'Generate Export',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _includeDataEmpty.values.any((v) => v)
                        ? _offWhite
                        : _mint.withValues(alpha: 0.6),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),

        // ─── Section 6: EXPORT HISTORY ───────────────────────────────────────
        _buildSectionHeader('EXPORT HISTORY'),
        const SizedBox(height: 12),
        _history.isEmpty
            ? _buildNoExportsYetCard()
            : _buildPopulatedHistoryList(),
      ],
    );
  }

  Widget _buildNoExportsYetCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: _hairlineBorder,
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(
                color: _forest.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Center(
              child: Icon(Icons.inventory_2_outlined,
                color: _mint,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 18),
          UText(
            'No Exports Yet',
            style: TextStyle(
              color: _offWhite,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          UText(
            'You haven\'t generated any exports yet.\nSelect options above to create your first data file.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ─── SECTION HEADER HELPER ─────────────────────────────────────────────────

  Widget _buildSectionHeader(String title) {
    return UText(
      title,
      style: TextStyle(
        color: _stoneGrey,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.05,
      ),
    );
  }
}

// ─── REALISTIC EXPORT PROGRESS MODAL ─────────────────────────────────────────

class _ExportProgressModal extends StatefulWidget {
  final String fileName;
  final String format;
  final int sessionCount;
  final VoidCallback onFinished;

  const _ExportProgressModal({
    required this.fileName,
    required this.format,
    required this.sessionCount,
    required this.onFinished,
  });

  @override
  State<_ExportProgressModal> createState() => _ExportProgressModalState();
}

class _ExportProgressModalState extends State<_ExportProgressModal> {
  double _progress = 0.15;
  String _currentStep = 'Collecting training logs & telemetry...';

  @override
  void initState() {
    super.initState();
    _startSimulation();
  }

  void _startSimulation() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() {
      _progress = 0.45;
      _currentStep = 'Formatting ${widget.format} layout & charts...';
    });

    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() {
      _progress = 0.80;
      _currentStep = 'Encrypting package with AES-256...';
    });

    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() {
      _progress = 1.0;
      _currentStep = 'Export package generated!';
    });

    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      widget.onFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.cardBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(
              color: AppColors.accentMint,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 20),
          UText(
            'Exporting ${widget.format} Bundle',
            style: TextStyle(
              color: AppColors.primaryTextOffWhite,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          UText(
            widget.fileName,
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: LinearProgressIndicator(
              value: _progress,
              backgroundColor: AppColors.surfaceElevated,
              color: AppColors.primaryForestGreen,
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 12),
          UText(
            _currentStep,
            style: TextStyle(
              color: AppColors.accentMint,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
