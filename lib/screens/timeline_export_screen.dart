import 'package:flutter/material.dart';
import '../widgets/app_image.dart';
import '../data/app_settings.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import 'timeline_statistics_screen.dart';
import 'timeline_favourites_screen.dart';
import 'timeline_archive_screen.dart';
import 'record_session_screen.dart';
import '../l10n/app_strings.dart';

/// Timeline Export Screen
/// Figma Frames:
/// - Line 184: Timeline Export - Empty State (Node 781:6334)
/// - Line 185: Timeline Export - Populated State (Node 781:6362)
class TimelineExportScreen extends StatefulWidget {
  final bool initialEmpty;
  final String initialDog;

  const TimelineExportScreen({
    super.key,
    this.initialEmpty = false,
    this.initialDog = 'Koda',
  });

  @override
  State<TimelineExportScreen> createState() => _TimelineExportScreenState();
}

class _TimelineExportScreenState extends State<TimelineExportScreen>
    with SingleTickerProviderStateMixin {
  // Exact Ulvenik Obsidian & Carbon luxury palette
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _carbonBorder => AppColors.cardBorder;
  static Color get _mint => AppColors.accentMint;
  static const Color _forestGreen = Color(0xFF2F5D50);
  static Color get _whiteText => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;

  late bool _isEmpty;
  late String _currentDog;

  // Form State
  String _exportType = 'date_range'; // 'date_range' | 'specific_events'
  String _selectedDatePreset = 'This Year'; // 'Last 30 Days' | 'This Year' | 'All Time' | 'Custom'
  String _selectedFormat = 'pdf'; // 'pdf' | 'csv'

  late DateTime _startDate;
  late DateTime _endDate;
  late int _dayCount;

  // Specific events selection state
  final Map<String, bool> _selectedEventCategories = {
    'Training Sessions': true,
    'Health & Vet Records': true,
    'Strength & Conditioning': true,
    'Competitions & Trials': true,
    'Milestones & Media': false,
  };

  // Dog Metadata
  final Map<String, Map<String, String>> _dogsMeta = {
    'Koda': {
      'breed': 'Border Collie',
      'age': '3 Years',
      'avatar':
          'assets/images/photo_viewer_1.jpg',
    },
    'Atlas': {
      'breed': 'German Shepherd',
      'age': '4 Years',
      'avatar':
          'assets/images/photo_viewer_2.jpg',
    },
    'Nova': {
      'breed': 'Belgian Malinois',
      'age': '2 Years',
      'avatar':
          'assets/images/calendar_dog_thumb.jpg',
    },
  };

  @override
  void initState() {
    super.initState();
    _isEmpty = widget.initialEmpty;
    _currentDog = widget.initialDog;
    _updateDateRangeByPreset(_selectedDatePreset);
  }

  void _updateDateRangeByPreset(String preset) {
    setState(() {
      _selectedDatePreset = preset;
      final now = DateTime.now();
      final currentYear = now.year;
      if (preset == 'Last 30 Days') {
        _startDate = now.subtract(const Duration(days: 30));
        _endDate = now;
        _dayCount = 30;
      } else if (preset == 'This Year') {
        _startDate = DateTime(currentYear, 1, 1);
        _endDate = DateTime(currentYear, 12, 31);
        _dayCount = _endDate.difference(_startDate).inDays + 1;
      } else if (preset == 'All Time') {
        _startDate = DateTime(currentYear - 2, 1, 1);
        _endDate = now;
        _dayCount = _endDate.difference(_startDate).inDays + 1;
      }
    });
  }

  Future<void> _pickCustomDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime(2027),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        final base = AppSettings.instance.isDark ? ThemeData.dark() : ThemeData.light();
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: _forestGreen,
              onPrimary: AppColors.onForestGreen,
              surface: _carbon,
              onSurface: _whiteText,
            ),
            dialogTheme: DialogThemeData(backgroundColor: _carbon),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDatePreset = 'Custom';
        _startDate = picked.start;
        _endDate = picked.end;
        _dayCount = picked.duration.inDays + 1;
      });
    }
  }

  void _toggleState() {
    setState(() {
      _isEmpty = !_isEmpty;
    });
  }

  void _showDogSelectorModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  UText(
                    'Select Dog for Export',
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
              ..._dogsMeta.entries.map((entry) {
                final dog = entry.key;
                final meta = entry.value;
                final isSelected = dog == _currentDog;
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
                      radius: 18,
                      backgroundImage: appImageProvider(meta['avatar']!),
                    ),
                    title: UText(
                      dog,
                      style: TextStyle(
                        color: isSelected ? _whiteText : _stoneGrey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: UText(
                      '${meta['breed']} · ${meta['age']}',
                      style: TextStyle(color: _stoneGrey, fontSize: 12),
                    ),
                    trailing: isSelected
                        ? UlvenikIcon(UlvenikIcons.completed, color: _mint, size: 20)
                        : null,
                    onTap: () {
                      setState(() {
                        _currentDog = dog;
                        // Atlas demonstrates empty state; Koda populated
                        if (dog == 'Atlas') {
                          _isEmpty = true;
                        } else {
                          _isEmpty = false;
                        }
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _startExportProcess() {
    // Show animated exporting bottom sheet with simulated compilation
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return _ExportProgressModal(
          dogName: _currentDog,
          exportType: _exportType,
          format: _selectedFormat,
          dateRangeStr: _formatDateRange(_startDate, _endDate),
          dayCount: _dayCount,
        );
      },
    );
  }


  String _formatDateRange(DateTime start, DateTime end) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[start.month - 1]} ${start.day}, ${start.year} - ${months[end.month - 1]} ${end.day}, ${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: _buildAppBar(),
      body: _isEmpty ? _buildEmptyState() : _buildPopulatedState(),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // -------------------------------------------------------------
  // TOP APP BAR (Figma Header)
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
        'Timeline Export',
        style: TextStyle(
          color: _whiteText,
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
            } else if (val == 'statistics') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TimelineStatisticsScreen()),
              );
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'toggle_state',
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    _isEmpty ? Icons.file_download_outlined : Icons.hourglass_empty,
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
              value: 'statistics',
              child: Row(
                children: [
                  UlvenikIcon(UlvenikIcons.progress, color: _stoneGrey, size: 18),
                  SizedBox(width: 10),
                  UText('Timeline Statistics', style: TextStyle(color: _whiteText, fontSize: 13)),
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
  // POPULATED STATE (Figma Node 781:6362)
  // -------------------------------------------------------------
  Widget _buildPopulatedState() {
    final meta = _dogsMeta[_currentDog] ?? _dogsMeta['Koda']!;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Canine Profile Row
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundImage: appImageProvider(meta['avatar']!),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText(
                            _currentDog,
                            style: TextStyle(
                              color: _whiteText,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          UText(
                            '${meta['breed']} · ${meta['age']}',
                            style: TextStyle(
                              color: _stoneGrey,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _showDogSelectorModal,
                      style: TextButton.styleFrom(
                        foregroundColor: _mint,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                      child: const UText('Change', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Section 1: EXPORT TYPE
                _buildSectionHeader('EXPORT TYPE'),
                const SizedBox(height: 8),
                _buildExportTypeCard(),

                const SizedBox(height: 24),

                // Section 2: DATE RANGE or SPECIFIC EVENTS
                if (_exportType == 'date_range') ...[
                  _buildSectionHeader('DATE RANGE'),
                  const SizedBox(height: 8),
                  _buildDateRangeCard(),
                ] else ...[
                  _buildSectionHeader('EVENT CATEGORIES'),
                  const SizedBox(height: 8),
                  _buildSpecificEventsCard(),
                ],

                const SizedBox(height: 24),

                // Section 3: FORMAT
                _buildSectionHeader('FORMAT'),
                const SizedBox(height: 8),
                _buildFormatCard(),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),

        // Bottom Sticky Action Bar (Cancel + Generate Export)
        _buildBottomActionBar(isEnabled: true),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return UText(
      title,
      style: TextStyle(
        color: _stoneGrey,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    );
  }

  // -------------------------------------------------------------
  // SECTION 1: EXPORT TYPE CARD (Date Range vs Specific Events)
  // -------------------------------------------------------------
  Widget _buildExportTypeCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _carbonBorder),
      ),
      child: Column(
        children: [
          _buildRadioOptionRow(
            icon: Icons.calendar_month_outlined,
            title: 'Date Range',
            isSelected: _exportType == 'date_range',
            onTap: () {
              setState(() => _exportType = 'date_range');
            },
          ),
          Divider(height: 1, thickness: 1, color: _carbonBorder),
          _buildRadioOptionRow(
            icon: Icons.checklist_rtl_outlined,
            title: 'Specific Events',
            isSelected: _exportType == 'specific_events',
            onTap: () {
              setState(() => _exportType = 'specific_events');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRadioOptionRow({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            UlvenikIcon.fromMaterial(icon, color: isSelected ? _mint : _stoneGrey, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: UText(
                title,
                style: TextStyle(
                  color: _whiteText,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            _buildRadioIndicator(isSelected),
          ],
        ),
      ),
    );
  }

  Widget _buildRadioIndicator(bool isSelected) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? _forestGreen : Colors.transparent,
        border: Border.all(
          color: isSelected ? _mint : AppColors.surfaceElevated,
          width: 1.5,
        ),
      ),
      child: isSelected
          ? Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _mint,
                ),
              ),
            )
          : null,
    );
  }

  // -------------------------------------------------------------
  // SECTION 2: DATE RANGE CARD (Pills + Date Box)
  // -------------------------------------------------------------
  Widget _buildDateRangeCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _carbonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Pills Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildDatePill('Last 30 Days'),
                const SizedBox(width: 8),
                _buildDatePill('This Year'),
                const SizedBox(width: 8),
                _buildDatePill('All Time'),
                const SizedBox(width: 8),
                _buildDatePill('Custom', isCustomPicker: true),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Date Display Box
          GestureDetector(
            onTap: _pickCustomDateRange,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: _obsidian,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _carbonBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: UText(
                      _formatDateRange(_startDate, _endDate),
                      style: TextStyle(
                        color: _whiteText,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  UText(
                    '$_dayCount Days',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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

  Widget _buildDatePill(String title, {bool isCustomPicker = false}) {
    final isSelected = _selectedDatePreset == title;
    return GestureDetector(
      onTap: () {
        if (isCustomPicker) {
          _pickCustomDateRange();
        } else {
          _updateDateRangeByPreset(title);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? _forestGreen : _carbonBorder,
            width: 1,
          ),
        ),
        child: UText(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : _stoneGrey,
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // SPECIFIC EVENTS MULTI-SELECT CARD
  // -------------------------------------------------------------
  Widget _buildSpecificEventsCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _carbonBorder),
      ),
      child: Column(
        children: _selectedEventCategories.entries.map((entry) {
          final label = entry.key;
          final isChecked = entry.value;
          return CheckboxListTile(
            activeColor: _mint,
            checkColor: _obsidian,
            title: UText(
              label,
              style: TextStyle(color: _whiteText, fontSize: 14),
            ),
            value: isChecked,
            onChanged: (val) {
              setState(() {
                _selectedEventCategories[label] = val ?? false;
              });
            },
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------
  // SECTION 3: FORMAT CARD (PDF Document + CSV Option)
  // -------------------------------------------------------------
  Widget _buildFormatCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _carbonBorder),
      ),
      child: Column(
        children: [
          // PDF Document Option
          InkWell(
            onTap: () => setState(() => _selectedFormat = 'pdf'),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _obsidian,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _carbonBorder),
                    ),
                    child: Icon(Icons.picture_as_pdf_outlined, color: _mint, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          'PDF Document',
                          style: TextStyle(
                            color: _whiteText,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                        UText(
                          'Best for printing & sharing',
                          style: TextStyle(
                            color: _stoneGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildRadioIndicator(_selectedFormat == 'pdf'),
                ],
              ),
            ),
          ),

          Divider(height: 1, thickness: 1, color: _carbonBorder),

          // CSV Spreadsheet Option
          InkWell(
            onTap: () => setState(() => _selectedFormat = 'csv'),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _obsidian,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _carbonBorder),
                    ),
                    child: Icon(Icons.table_chart_outlined, color: _stoneGrey, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          'CSV Spreadsheet',
                          style: TextStyle(
                            color: _whiteText,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                        UText(
                          'Raw telemetry data for Excel / Sheets',
                          style: TextStyle(
                            color: _stoneGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildRadioIndicator(_selectedFormat == 'csv'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // EMPTY STATE (Figma Node 781:6334)
  // -------------------------------------------------------------
  Widget _buildEmptyState() {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Large Document Outline Icon
                UlvenikIcon(UlvenikIcons.training,
                  size: 58,
                  color: _stoneGrey.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 20),
                UText(
                  'No Timeline Data',
                  style: TextStyle(
                    color: _whiteText,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                UText(
                  'There aren\'t any Timeline events recorded for $_currentDog yet. Start logging your journey to generate reports.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),

                // Add a Record -> Button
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
                        UText(
                          'Add a Record',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6),
                        UlvenikIcon(UlvenikIcons.details, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Disabled Bottom Action Bar
        _buildBottomActionBar(isEnabled: false),
      ],
    );
  }

  // -------------------------------------------------------------
  // STICKY BOTTOM ACTION BAR (Cancel + Generate Export Button)
  // -------------------------------------------------------------
  Widget _buildBottomActionBar({required bool isEnabled}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(top: BorderSide(color: _carbonBorder.withValues(alpha: 0.8))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Cancel Button
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: _whiteText,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              child: const UText(
                'Cancel',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            // Generate Export Button
            ElevatedButton(
              onPressed: isEnabled ? _startExportProcess : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: isEnabled ? _forestGreen : AppColors.surfaceElevated,
                foregroundColor: isEnabled ? AppColors.onForestGreen : _stoneGrey,
                disabledBackgroundColor: AppColors.surfaceElevated,
                disabledForegroundColor: _stoneGrey,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UText(
                    'Generate Export',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isEnabled ? AppColors.onForestGreen : _stoneGrey,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.file_download_outlined,
                    size: 18,
                    color: isEnabled ? AppColors.onForestGreen : _stoneGrey,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // UNIFIED 5-TAB BOTTOM NAVIGATION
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
              // Active
            }),
            _buildNavItem(Icons.more_horiz_outlined, 'More', false, () {
              _showDogSelectorModal();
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

/// Simulated Export Progress Bottom Sheet
class _ExportProgressModal extends StatefulWidget {
  final String dogName;
  final String exportType;
  final String format;
  final String dateRangeStr;
  final int dayCount;

  const _ExportProgressModal({
    required this.dogName,
    required this.exportType,
    required this.format,
    required this.dateRangeStr,
    required this.dayCount,
  });

  @override
  State<_ExportProgressModal> createState() => _ExportProgressModalState();
}

class _ExportProgressModalState extends State<_ExportProgressModal> {
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbonBorder => AppColors.cardBorder;
  static Color get _mint => AppColors.accentMint;
  static const Color _forestGreen = Color(0xFF2F5D50);
  static Color get _whiteText => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;

  double _progress = 0.0;
  bool _isComplete = false;
  String _statusText = 'Compiling telemetry data...';

  @override
  void initState() {
    super.initState();
    _startSimulatedExport();
  }

  void _startSimulatedExport() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() {
      _progress = 0.35;
      _statusText = 'Formatting ${widget.format.toUpperCase()} layout & typography...';
    });

    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() {
      _progress = 0.75;
      _statusText = 'Rendering activity graphs & category charts...';
    });

    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    setState(() {
      _progress = 1.0;
      _isComplete = true;
      _statusText = 'Export Ready';
    });
  }

  @override
  Widget build(BuildContext context) {
    final fileName = 'Ulvenik_${widget.dogName}_Report.${widget.format}';

    return SafeArea(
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
                    color: _forestGreen.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: UlvenikIcon.fromMaterial(
                    _isComplete ? Icons.check_circle_outline : Icons.file_download,
                    color: _mint,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      _isComplete ? 'Export Complete' : 'Generating Export',
                      style: TextStyle(
                        color: _whiteText,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    UText(
                      _statusText,
                      style: TextStyle(color: _stoneGrey, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _progress,
                backgroundColor: _obsidian,
                valueColor: AlwaysStoppedAnimation<Color>(_mint),
                minHeight: 8,
              ),
            ),

            const SizedBox(height: 20),

            // File Details Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _obsidian,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _carbonBorder),
              ),
              child: Row(
                children: [
                  UlvenikIcon.fromMaterial(
                    widget.format == 'pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.table_chart_outlined,
                    color: _mint,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          fileName,
                          style: TextStyle(
                            color: _whiteText,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        UText(
                          '${widget.dateRangeStr} · ${widget.dayCount} Days',
                          style: TextStyle(color: _stoneGrey, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  if (_isComplete)
                    UText(
                      '2.4 MB',
                      style: TextStyle(color: _stoneGrey, fontSize: 12),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons
            if (_isComplete)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _whiteText,
                        side: BorderSide(color: _carbonBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const UText('Dismiss'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forestGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.share, size: 18),
                      label: const UText('Share File', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: UText('Cancel Export', style: TextStyle(color: _stoneGrey)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
