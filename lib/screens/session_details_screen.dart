import '../theme/app_colors.dart';
import 'package:flutter/material.dart';
import '../widgets/session_rating.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/custom_snackbar.dart';
import 'activity_details_screen.dart';
import 'record_session_screen.dart';
import 'activity_statistics_screen.dart';
import 'activity_insights_screen.dart';
import 'equipment_screen.dart';
import 'session_templates_screen.dart';
import 'export_screen.dart';
import 'sc_archive_screen.dart';

/// Screen representing "Session Details - Populated State" (Line 147 in Handover Doc).
/// Follows Figma design strictly: clean header, hero summary card, session information,
/// recorded metrics grid, notes, equipment, media gallery lightbox, and personal best banner.
class SessionDetailsScreen extends StatefulWidget {
  final String sessionTitle;
  final String dateSubtitle;
  final String shortDate;
  final String startTime;
  final String endTime;
  final String durationText;
  final int initialRating;
  final String distance;
  final String sets;
  final String restTime;
  final String intensity;
  final String repetitions;
  final String notes;
  final List<Map<String, String>>? customMetrics;
  final List<Map<String, dynamic>>? attachedMedia;

  const SessionDetailsScreen({
    super.key,
    this.sessionTitle = 'Swimming Fitness',
    this.dateSubtitle = 'Tuesday, 19 August 2026',
    this.shortDate = '19 Aug 2026',
    this.startTime = '07:15 AM',
    this.endTime = '08:40 AM',
    this.durationText = '1h 25m',
    this.initialRating = 0, // 0 = not rated, 1-4 see SessionRating
    this.distance = '1.8 km',
    this.sets = '6',
    this.restTime = '45 sec',
    this.intensity = 'High',
    this.repetitions = '12',
    this.notes =
        'Strong performance today. Maintained good form throughout the main sets. Slight fatigue visible during the final repetition, consider increasing rest time slightly next session if repeating this protocol.',
    this.customMetrics,
    this.attachedMedia,
  });

  @override
  State<SessionDetailsScreen> createState() => _SessionDetailsScreenState();
}

class _SessionDetailsScreenState extends State<SessionDetailsScreen> {
  // Theme Color Palette
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _mint => AppColors.accentMint;
  static const _forest = Color(0xFF2F5D50);
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _errorRed => AppColors.destructiveText;

  static BorderSide get _hairlineSide => BorderSide(color: AppColors.cardBorder);
  static Border get _hairlineBorder => Border.all(color: AppColors.cardBorder);

  // State Variables
  late int _rating;
  late String _currentNotes;
  late List<Map<String, String>> _customMetrics;

  // Media items from Figma/Stitch
  final List<_SessionMediaItem> _mediaItems = [
    const _SessionMediaItem(
      url: 'assets/images/photo_viewer_1.jpg',
      caption: 'Nordic lake endurance swim with floatation vest',
      isVideo: false,
    ),
    const _SessionMediaItem(
      url: 'assets/images/video_viewer_thumb.jpg',
      caption: 'Sprint interval water entry video clip',
      isVideo: true,
    ),
    const _SessionMediaItem(
      url: 'assets/images/photo_viewer_2.jpg',
      caption: 'Misty shoreline retrieval baseline check',
      isVideo: false,
    ),
    const _SessionMediaItem(
      url:
          'assets/images/photo_viewer_1.jpg',
      caption: 'Heavy duty tactical swim line harness inspection',
      isVideo: false,
    ),
    const _SessionMediaItem(
      url:
          'assets/images/photo_viewer_2.jpg',
      caption: 'Post-session recovery on wet rocks',
      isVideo: false,
    ),
    const _SessionMediaItem(
      url:
          'assets/images/calendar_dog_thumb.jpg',
      caption: 'Overhead trajectory and straight-line swim wake',
      isVideo: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _rating = widget.initialRating;
    _currentNotes = widget.notes;
    _customMetrics = widget.customMetrics != null
        ? List<Map<String, String>>.from(widget.customMetrics!)
        : [
            {'name': 'Distance', 'value': '1.8', 'unit': 'km'},
            {'name': 'Sets', 'value': '6', 'unit': 'sets'},
            {'name': 'Rest Time', 'value': '45', 'unit': 'sec'},
            {'name': 'Intensity', 'value': widget.intensity, 'unit': ''},
          ];

    if (widget.attachedMedia != null && widget.attachedMedia!.isNotEmpty) {
      for (final m in widget.attachedMedia!) {
        final isVid = m['isVideo'] == true;
        _mediaItems.insert(
          0,
          _SessionMediaItem(
            url: m['url'] ??
                'assets/images/calendar_hero_banner.jpg',
            caption: m['caption'] ??
                (isVid ? 'User recorded video clip' : 'User captured session photo'),
            isVideo: isVid,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  // ===========================================================================
  // INTERACTIVE ACTION HANDLERS
  // ===========================================================================

  void _handleShareSession() {
    ScaffoldMessenger.of(context).clearSnackBars();
    AppSnackbar.show(
      context,
      message: 'Session summary link copied to clipboard',
      type: SnackbarType.success,
    );
  }

  void _handleDuplicateTemplate() {
    ScaffoldMessenger.of(context).clearSnackBars();
    AppSnackbar.show(
      context,
      message: 'Created new workout template from ${widget.sessionTitle}',
      type: SnackbarType.info,
    );
  }

  void _handleExportData() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ExportScreen(),
      ),
    );
  }

  void _confirmDeleteSession() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: _hairlineSide,
        ),
        title: Text(
          'Delete Session?',
          style: TextStyle(
            color: _offWhite,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this recorded training session? This will remove all associated metrics and personal records.',
          style: TextStyle(color: _stoneGrey, fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _errorRed,
              foregroundColor: _offWhite,
            ),
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Pop session details screen
              ScaffoldMessenger.of(context).clearSnackBars();
              AppSnackbar.show(
                context,
                message: 'Training session deleted',
                type: SnackbarType.info,
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _openEditSession() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecordSessionScreen(
          initialActivityName: widget.sessionTitle,
          initialCategory: 'Strength & Conditioning',
          initialIcon: Icons.pool,
          startWithActivity: true,
        ),
      ),
    );
  }

  void _showMetricBreakdown(String title, String val, String subtitle) {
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
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _forest.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '+14% vs avg',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              val,
              style: TextStyle(
                color: _offWhite,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(color: _stoneGrey, fontSize: 13),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _mint,
                      side: BorderSide(color: _mint.withValues(alpha: 0.4)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _editSingleMetric(title, val);
                    },
                    child: const Text('Adjust Value'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forest,
                      foregroundColor: _offWhite,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _editSingleMetric(String metricName, String currentValue) {
    final ctrl = TextEditingController(text: currentValue);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: _hairlineSide,
        ),
        title: Text(
          'Edit $metricName',
          style: TextStyle(color: _offWhite, fontSize: 17),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: _offWhite, fontSize: 16),
          decoration: InputDecoration(
            filled: true,
            fillColor: _obsidian,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: _hairlineSide,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: _offWhite,
            ),
            onPressed: () {
              setState(() {
                final txt = ctrl.text.trim();
                if (txt.isNotEmpty) {
                  for (final m in _customMetrics) {
                    if ((m['name'] ?? '').toUpperCase() == metricName) {
                      m['value'] = txt;
                    }
                  }
                }
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).clearSnackBars();
              AppSnackbar.show(
                context,
                message: '$metricName updated to ${ctrl.text.trim()}',
                type: SnackbarType.success,
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showEquipmentSpecs(String name, String desc) {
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
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _forest.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.construction, color: _mint, size: 20),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'High-Performance Conditioning Gear',
                      style: TextStyle(color: _stoneGrey, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              desc,
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forest,
                  foregroundColor: _offWhite,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMediaLightbox(int initialIndex) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        pageBuilder: (context, anim, secAnim) => _MediaLightboxViewer(
          items: _mediaItems,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _showAllMediaGallery() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _obsidian,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SESSION MEDIA (9 ITEMS)',
                    style: TextStyle(
                      color: _offWhite,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: _stoneGrey),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  controller: scrollCtrl,
                  itemCount: _mediaItems.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (context, index) {
                    final item = _mediaItems[index];
                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        _openMediaLightbox(index);
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            item.url.startsWith('assets/')
                                ? Image.asset(
                                    item.url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      color: _carbon,
                                      child: Icon(Icons.photo, color: _stoneGrey),
                                    ),
                                  )
                                : Image.network(
                                    item.url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      color: _carbon,
                                      child: Icon(Icons.photo, color: _stoneGrey),
                                    ),
                                  ),
                            if (item.isVideo)
                              Container(
                                color: Colors.black38,
                                child: Center(
                                  child: UlvenikIcon(UlvenikIcons.play,
                                    color: _mint,
                                    size: 28,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // BUILD METHOD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      // Strictly follows Figma: seamless dark header, no bottom hairline border
      appBar: AppBar(
        backgroundColor: _obsidian,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: _offWhite, size: 24),
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: 'Back',
        ),
        title: Text(
          'TRAINING SESSION',
          style: TextStyle(
            color: _offWhite,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: _stoneGrey, size: 22),
            color: _carbon,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: _hairlineSide,
            ),
            onSelected: (val) {
              if (val == 'edit') _openEditSession();
              if (val == 'stats') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ActivityStatisticsScreen(
                      activityName: widget.sessionTitle,
                    ),
                  ),
                );
              }
              if (val == 'insights') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ActivityInsightsScreen(
                      activityName: widget.sessionTitle,
                    ),
                  ),
                );
              }
              if (val == 'equipment') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const EquipmentScreen(),
                  ),
                );
              }
              if (val == 'templates') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SessionTemplatesScreen(),
                  ),
                );
              }
              if (val == 'share') _handleShareSession();
              if (val == 'duplicate') _handleDuplicateTemplate();
              if (val == 'export') _handleExportData();
              if (val == 'archive') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SCArchiveScreen(),
                  ),
                );
              }
              if (val == 'delete') _confirmDeleteSession();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'templates',
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.training, color: _mint, size: 18),
                    SizedBox(width: 10),
                    Text('Session Templates', style: TextStyle(color: _offWhite, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'equipment',
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.exercises, color: _mint, size: 18),
                    SizedBox(width: 10),
                    Text('Equipment Gear', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'insights',
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 18),
                    SizedBox(width: 10),
                    Text('Activity Insights', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'stats',
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.progress, color: _mint, size: 18),
                    SizedBox(width: 10),
                    Text('Activity Statistics', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    UlvenikIcon(UlvenikIcons.edit, color: _mint, size: 18),
                    SizedBox(width: 10),
                    Text('Edit Session', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'share',
                child: Row(
                  children: [
                    Icon(Icons.share, color: _offWhite, size: 18),
                    SizedBox(width: 10),
                    Text('Share Session', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.file_download, color: _offWhite, size: 18),
                    SizedBox(width: 10),
                    Text('Export as PDF', style: TextStyle(color: _offWhite)),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: _errorRed, size: 18),
                    const SizedBox(width: 10),
                    Text('Delete Session', style: TextStyle(color: _errorRed)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 60),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Hero Summary Card
            _buildHeroSummaryCard(),
            const SizedBox(height: 24),

            // 2. Session Information Card
            _buildSessionInformationCard(),
            const SizedBox(height: 24),

            // 3. Recorded Metrics Grid
            _buildRecordedMetricsGrid(),
            const SizedBox(height: 24),

            // 4. Notes Section
            _buildNotesCard(),
            const SizedBox(height: 24),

            // 5. Equipment Used
            _buildEquipmentCard(),
            const SizedBox(height: 24),

            // 6. Media Grid (3x2 preview)
            _buildMediaGridSection(),
            const SizedBox(height: 32),

            // 7. Bottom Action CTAs
            _buildBottomActions(),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 1: HERO SUMMARY CARD
  // ===========================================================================

  Widget _buildHeroSummaryCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(20),
        border: _hairlineBorder,
      ),
      child: Column(
        children: [
          // Session Title
          Text(
            widget.sessionTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _offWhite,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),

          // Date Subtitle
          Text(
            widget.dateSubtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 18),

          // Stopwatch + Big Duration
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              UlvenikIcon(UlvenikIcons.trainingTime, color: _mint, size: 28),
              const SizedBox(width: 8),
              Text(
                widget.durationText,
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Optional handler rating (shown only when set)
          if (_rating > 0)
            SessionRatingBadge(
              rating: SessionRating.fromScore(_rating),
              onTap: () => showSessionRatingSheet(
                context,
                current: SessionRating.fromScore(_rating),
                onChanged: (r) => setState(() => _rating = r?.score ?? 0),
              ),
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SECTION 2: SESSION INFORMATION CARD
  // ===========================================================================

  Widget _buildSessionInformationCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: _hairlineBorder,
      ),
      child: Column(
        children: [
          _buildInfoRow('DATE', widget.shortDate),
          _buildDivider(),
          _buildInfoRow('START TIME', widget.startTime),
          _buildDivider(),
          _buildInfoRow('END TIME', widget.endTime),
          _buildDivider(),
          _buildInfoRow('DURATION', widget.durationText),
          _buildDivider(),
          // Tappable Activity row navigating to Activity Details
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ActivityDetailsScreen(),
                ),
              );
            },
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ACTIVITY',
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.05,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.sessionTitle,
                        style: TextStyle(
                          color: _offWhite,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _stoneGrey,
                        size: 18,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.05,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: _offWhite,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      color: AppColors.cardBorder,
      height: 1,
    );
  }

  // ===========================================================================
  // SECTION 3: RECORDED METRICS GRID
  // ===========================================================================

  Widget _buildRecordedMetricsGrid() {
    if (_customMetrics.isEmpty) {
      return const SizedBox.shrink();
    }

    // Pair metrics into rows of 2
    final List<List<Map<String, String>>> rows = [];
    for (int i = 0; i < _customMetrics.length; i += 2) {
      if (i + 1 < _customMetrics.length) {
        rows.add([_customMetrics[i], _customMetrics[i + 1]]);
      } else {
        rows.add([_customMetrics[i]]);
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: _hairlineBorder,
      ),
      child: Column(
        children: [
          for (int r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    label: (rows[r][0]['name'] ?? 'METRIC').toUpperCase(),
                    value: '${rows[r][0]['value']} ${rows[r][0]['unit']}'.trim(),
                    onTap: () => _showMetricBreakdown(
                      (rows[r][0]['name'] ?? 'METRIC').toUpperCase(),
                      '${rows[r][0]['value']} ${rows[r][0]['unit']}'.trim(),
                      'Recorded ${rows[r][0]['name']} during this session.',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                if (rows[r].length > 1)
                  Expanded(
                    child: _buildMetricTile(
                      label: (rows[r][1]['name'] ?? 'METRIC').toUpperCase(),
                      value: '${rows[r][1]['value']} ${rows[r][1]['unit']}'.trim(),
                      onTap: () => _showMetricBreakdown(
                        (rows[r][1]['name'] ?? 'METRIC').toUpperCase(),
                        '${rows[r][1]['value']} ${rows[r][1]['unit']}'.trim(),
                        'Recorded ${rows[r][1]['name']} during this session.',
                      ),
                    ),
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.05,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                color: _offWhite,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 4: NOTES CARD
  // ===========================================================================

  Widget _buildNotesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NOTES',
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.05,
                ),
              ),
              InkWell(
                onTap: _showEditNotesDialog,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _currentNotes,
            style: TextStyle(
              color: _stoneGrey,
              fontSize: 14,
              fontStyle: FontStyle.italic,
              height: 1.48,
            ),
          ),
        ],
      ),
    );
  }

  void _showEditNotesDialog() {
    final ctrl = TextEditingController(text: _currentNotes);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: _hairlineSide,
        ),
        title: Text(
          'Edit Session Notes',
          style: TextStyle(color: _offWhite, fontSize: 17),
        ),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          style: TextStyle(color: _offWhite, fontSize: 14),
          decoration: InputDecoration(
            filled: true,
            fillColor: _obsidian,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: _hairlineSide,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: _offWhite,
            ),
            onPressed: () {
              setState(() => _currentNotes = ctrl.text.trim());
              Navigator.pop(ctx);
              AppSnackbar.show(
                context,
                message: 'Session notes updated',
                type: SnackbarType.success,
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SECTION 5: EQUIPMENT USED CARD
  // ===========================================================================

  Widget _buildEquipmentCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'EQUIPMENT',
                  style: TextStyle(
                    color: _stoneGrey,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.05,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EquipmentScreen(),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Text(
                        'View All',
                        style: TextStyle(
                          color: _mint,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 4),
                      UlvenikIcon(UlvenikIcons.details, color: _mint, size: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _buildDivider(),
          _buildEquipmentItem(
            name: 'Flotation Vest',
            onTap: () => _showEquipmentSpecs(
              'Flotation Vest',
              'Non-restrictive ergonomic canine life jacket with dual rescue handle and high-buoyancy foam for heavy swim conditioning.',
            ),
          ),
          _buildDivider(),
          _buildEquipmentItem(
            name: 'Swim Leash',
            onTap: () => _showEquipmentSpecs(
              'Swim Leash',
              'Biothane 10-meter floating tracking line with stainless marine swivel snap for controlled open water towing drills.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEquipmentItem({
    required String name,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.construction,
                  color: _stoneGrey,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  name,
                  style: TextStyle(
                    color: _offWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            UlvenikIcon(UlvenikIcons.details,
              color: _stoneGrey,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 6: MEDIA GRID (3x2)
  // ===========================================================================

  Widget _buildMediaGridSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'MEDIA',
              style: TextStyle(
                color: _stoneGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.05,
              ),
            ),
            InkWell(
              onTap: _showAllMediaGallery,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'View All (9)',
                  style: TextStyle(
                    color: _mint,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 6,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (context, index) {
            final item = _mediaItems[index];
            return GestureDetector(
              onTap: () => _openMediaLightbox(index),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: _hairlineBorder,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    item.url.startsWith('assets/')
                        ? Image.asset(
                            item.url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              color: _carbon,
                              child: Icon(Icons.photo, color: _stoneGrey),
                            ),
                          )
                        : Image.network(
                            item.url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              color: _carbon,
                              child: Icon(Icons.photo, color: _stoneGrey),
                            ),
                          ),
                    if (item.isVideo)
                      Container(
                        color: Colors.black26,
                        child: Center(
                          child: UlvenikIcon(UlvenikIcons.play,
                            color: _mint,
                            size: 32,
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
    );
  }



  // ===========================================================================
  // SECTION 8: BOTTOM ACTION CTAS
  // ===========================================================================

  Widget _buildBottomActions() {
    return Column(
      children: [
        // Primary: Edit Session
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: _offWhite,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _openEditSession,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                UlvenikIcon(UlvenikIcons.edit, size: 18),
                SizedBox(width: 8),
                Text(
                  'Edit Session',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Secondary: Delete Session
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: _errorRed,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          ),
          onPressed: _confirmDeleteSession,
          child: Text(
            'Delete Session',
            style: TextStyle(
              color: _errorRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Local Data Model for Media ───────────────────────────────────────────────

class _SessionMediaItem {
  final String url;
  final String caption;
  final bool isVideo;

  const _SessionMediaItem({
    required this.url,
    required this.caption,
    required this.isVideo,
  });
}

// ─── Fullscreen Lightbox Viewer ───────────────────────────────────────────────

class _MediaLightboxViewer extends StatefulWidget {
  final List<_SessionMediaItem> items;
  final int initialIndex;

  const _MediaLightboxViewer({
    required this.items,
    required this.initialIndex,
  });

  @override
  State<_MediaLightboxViewer> createState() => _MediaLightboxViewerState();
}

class _MediaLightboxViewerState extends State<_MediaLightboxViewer> {
  late PageController _pageController;
  late int _currentIndex;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.items[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.94),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '${_currentIndex + 1} of ${widget.items.length}',
          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.items.length,
              onPageChanged: (idx) {
                setState(() {
                  _currentIndex = idx;
                  _isPlaying = false;
                });
              },
              itemBuilder: (context, index) {
                final item = widget.items[index];
                return Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 3.5,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        item.url.startsWith('assets/')
                            ? Image.asset(item.url, fit: BoxFit.contain)
                            : Image.network(
                                item.url,
                                fit: BoxFit.contain,
                                loadingBuilder: (ctx, child, progress) {
                                  if (progress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.accentMint,
                                    ),
                                  );
                                },
                              ),
                        if (item.isVideo)
                          GestureDetector(
                            onTap: () {
                              setState(() => _isPlaying = !_isPlaying);
                            },
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: UlvenikIcon.fromMaterial(
                                _isPlaying
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_fill,
                                color: AppColors.accentMint,
                                size: 52,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: Text(
              currentItem.caption,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
