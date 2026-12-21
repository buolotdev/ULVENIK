import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import 'session_details_screen.dart';
import 'trainer_dashboard_screen.dart';
import 'trainer_record_session_screen.dart';
import '../data/trainer_session_store.dart';
import '../l10n/app_strings.dart';

class SessionRecordItem {
  final String id;
  final String dateText;
  final String timeText;
  final String category;
  final String title;
  final List<String> dogs;
  final String location;
  final String durationText;
  final bool hasHomework;
  final String monthGroup;

  const SessionRecordItem({
    required this.id,
    required this.dateText,
    required this.timeText,
    required this.category,
    required this.title,
    required this.dogs,
    required this.location,
    required this.durationText,
    this.hasHomework = false,
    required this.monthGroup,
  });
}

class SessionRecordsScreen extends StatefulWidget {
  final String? clientId;

  const SessionRecordsScreen({
    super.key,
    this.clientId,
  });

  @override
  State<SessionRecordsScreen> createState() => _SessionRecordsScreenState();
}

class _SessionRecordsScreenState extends State<SessionRecordsScreen> {
  static Color get _bg => AppColors.backgroundObsidian; // #121212
  static Color get _cardBg => AppColors.cardsCarbon; // #1C1C1C
  static Color get _forest => AppColors.primaryForestGreen; // #2F5D50
  static const Color _greenAccent = Color(0xFF479A7B);
  static Color get _mintBright => AppColors.accentMint;
  static Color get _sage => AppColors.secondarySage; // #7A8F7A
  static Color get _textPrimary => AppColors.primaryTextOffWhite; // #F5F6F2
  static Color get _textSecondary => AppColors.secondaryTextStoneGrey; // #A7B0AB
  static Color get _border => AppColors.cardBorder;

  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  String _selectedCategory = 'ALL';

  List<SessionRecordItem> get _filteredRecords {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _records.where((r) {
      if (_selectedCategory != 'ALL' && r.category != _selectedCategory) return false;
      if (q.isNotEmpty) {
        return r.title.toLowerCase().contains(q) ||
            r.location.toLowerCase().contains(q) ||
            r.dogs.any((d) => d.toLowerCase().contains(q));
      }
      return true;
    }).toList();
  }

  void _openFilterSheet() {
    const categories = ['ALL', 'ONE-TO-ONE', 'GROUP', 'ASSESSMENT'];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText('Filter Session Records',
                  style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              for (final cat in categories)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: UText(
                    cat == 'ALL' ? 'All Categories' : cat,
                    style: TextStyle(color: _textPrimary, fontSize: 14.5),
                  ),
                  trailing: _selectedCategory == cat
                      ? Icon(Icons.check, color: _forest, size: 20)
                      : null,
                  onTap: () {
                    setState(() => _selectedCategory = cat);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const _monthNames = [
    'JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE',
    'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER',
  ];

  List<SessionRecordItem> get _records {
    final recs = TrainerSessionStore.forClient(widget.clientId);
    return recs
        .map((r) => SessionRecordItem(
              id: r.id,
              dateText: '${r.date.day} ${_monthNames[r.date.month - 1].substring(0, 3)}',
              timeText:
                  '${r.date.hour.toString().padLeft(2, '0')}:${r.date.minute.toString().padLeft(2, '0')}',
              category: r.category.toUpperCase(),
              title: r.activityName,
              dogs: [r.dogName],
              location: r.clientName,
              durationText: '${r.durationMinutes} min',
              hasHomework: r.homework,
              monthGroup: '${_monthNames[r.date.month - 1]} ${r.date.year}',
            ))
        .toList();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openRecordSession() {
    final (client, dog) = TrainerPackStore.findClientAndDog(clientId: widget.clientId);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TrainerRecordSessionScreen(
          clientId: client.id,
          clientName: client.fullName,
          dogId: dog.id,
          dogName: dog.name,
        ),
      ),
    );
  }

  void _openSessionDetail(SessionRecordItem record) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SessionDetailsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      bottomNavigationBar: const UlvenikBottomNav(activeTab: UlvenikNavTab.more),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _forest,
        foregroundColor: _textPrimary,
        elevation: 4,
        shape: const CircleBorder(),
        onPressed: _openRecordSession,
        child: const UlvenikIcon(UlvenikIcons.add, size: 26),
      ),
      body: SafeArea(
        child: ValueListenableBuilder<List<TrainerClient>>(
          valueListenable: TrainerPackStore.clientsNotifier,
          builder: (context, _, _) {
            final client = TrainerPackStore.findClient(widget.clientId);
            final clientName = client.fullName.isNotEmpty ? client.fullName : 'Trainer client';
            return ValueListenableBuilder<List<TrainerSessionRecord>>(
              valueListenable: TrainerSessionStore.recordsNotifier,
              builder: (context, _, _) {
                final records = _filteredRecords;
                final groups = records.map((r) => r.monthGroup).toSet().toList();
                final bannerSubtitle = '$clientName · ${records.length} ${records.length == 1 ? 'Session' : 'Sessions'} Total';

                return Column(
                  children: [
                    _buildTopBar(),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                        children: [
                          _buildHeaderBanner(client, bannerSubtitle),
                          const SizedBox(height: 16),
                          if (records.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: UText(
                                  'No session records yet.',
                                  style: TextStyle(color: _textSecondary, fontSize: 14),
                                ),
                              ),
                            ),
                          for (final group in groups) ...[
                            UText(
                              group,
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...records.where((r) => r.monthGroup == group).map((r) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _buildSessionCard(r),
                                )),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _bg,
        border: Border(bottom: BorderSide(color: _border, width: 1)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: AppStrings.tr('Back'),
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: UlvenikIcon(UlvenikIcons.back,
              color: _textSecondary,
              size: 26,
            ),
          ),
          Expanded(
            child: _isSearching
                ? TextField(
                    controller: _searchCtrl,
                    autofocus: true,
                    style: TextStyle(color: _textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('Search session records...'),
                      hintStyle: TextStyle(color: _textSecondary, fontSize: 13),
                      border: InputBorder.none,
                    ),
                  )
                : UText(
                    'Session Records',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      fontFamily: 'Inter',
                    ),
                  ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Search'),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _isSearching = !_isSearching),
            icon: UlvenikIcon.fromMaterial(
              _isSearching ? Icons.close_rounded : Icons.search_rounded,
              color: _textSecondary,
              size: 22,
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Filter'),
            visualDensity: VisualDensity.compact,
            onPressed: _openFilterSheet,
            icon: Icon(Icons.tune_rounded,
              color: _selectedCategory == 'ALL' ? _textSecondary : _mintBright,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner(TrainerClient client, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: _border),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.person_outline_rounded,
              color: _textSecondary,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: UText(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                fontFamily: 'Inter',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCard(SessionRecordItem r) {
    return InkWell(
      onTap: () => _openSessionDetail(r),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date & Time block on left
            SizedBox(
              width: 58,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UText(
                    r.dateText,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 3),
                  UText(
                    r.timeText,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Middle session info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _border),
                    ),
                    child: UText(
                      r.category,
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  UText(
                    r.title,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...r.dogs.map(
                        (d) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _border),
                          ),
                          child: UText(
                            d,
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 11,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined, color: _sage, size: 12),
                          const SizedBox(width: 3),
                          Flexible(
                            child: UText(
                              r.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 11.5,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      UText(
                        r.durationText,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                          fontFamily: 'Inter',
                        ),
                      ),
                      if (r.hasHomework)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _forest.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _forest.withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.assignment_turned_in_outlined,
                                  color: _greenAccent, size: 12),
                              SizedBox(width: 4),
                              UText(
                                'Homework Assigned',
                                style: TextStyle(
                                  color: _mintBright,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            UlvenikIcon(UlvenikIcons.details,
              color: _textSecondary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

