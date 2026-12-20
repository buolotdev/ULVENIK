import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import 'sc_settings_screen.dart';
import '../l10n/app_strings.dart';

enum ArchiveCategory { activity, template }

class ArchivedItem {
  final String id;
  final String title;
  final ArchiveCategory category;
  final String archivedAgo;
  final String lastUsedAgo;
  final int linkedSessions;
  final IconData icon;

  const ArchivedItem({
    required this.id,
    required this.title,
    required this.category,
    required this.archivedAgo,
    required this.lastUsedAgo,
    required this.linkedSessions,
    required this.icon,
  });
}

class SCArchiveScreen extends StatefulWidget {
  final bool initialEmpty;

  const SCArchiveScreen({super.key, this.initialEmpty = false});

  @override
  State<SCArchiveScreen> createState() => _SCArchiveScreenState();
}

class _SCArchiveScreenState extends State<SCArchiveScreen>
    with SingleTickerProviderStateMixin {
  // ─── Theme Tokens (Faithful to Figma & Ulvenik Design Tokens) ───────────────
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static const _forest = Color(0xFF2F5D50);
  static Color get _mint => AppColors.accentMint;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _muted => AppColors.secondaryTextStoneGrey;
  static Color get _errorRed => AppColors.destructiveText;

  static final _hairlineBorder =
      Border.all(color: AppColors.cardBorder);

  // ─── Screen State ──────────────────────────────────────────────────────────
  late bool _isEmptyState;

  // Search
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Accordion Expand/Collapse State
  bool _activitiesExpanded = true;
  bool _templatesExpanded = false; // Collapsed by default as in Figma Screenshot 1

  // Chart Animation
  late AnimationController _chartAnimController;
  late Animation<double> _chartProgress;
  int _touchedChartIndex = -1;

  // Archive Items Data
  late List<ArchivedItem> _items;

  @override
  void initState() {
    super.initState();
    _isEmptyState = widget.initialEmpty;
    _resetDemoData();

    _chartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _chartProgress = CurvedAnimation(
      parent: _chartAnimController,
      curve: Curves.easeOutCubic,
    );
    _chartAnimController.forward();

    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  void _resetDemoData() {
    _items = [
      // Activities
      const ArchivedItem(
        id: 'act-1',
        title: 'Treadmill Intervals',
        category: ArchiveCategory.activity,
        archivedAgo: 'Archived 12 days ago',
        lastUsedAgo: 'Last used 3 weeks ago',
        linkedSessions: 14,
        icon: Icons.directions_run,
      ),
      const ArchivedItem(
        id: 'act-2',
        title: 'Underwater Treadmill',
        category: ArchiveCategory.activity,
        archivedAgo: 'Archived 5 days ago',
        lastUsedAgo: 'Last used 1 month ago',
        linkedSessions: 6,
        icon: Icons.water,
      ),
      // Session Templates
      const ArchivedItem(
        id: 'tmpl-1',
        title: 'Agility Ladder Warm-Up',
        category: ArchiveCategory.template,
        archivedAgo: 'Archived 2 weeks ago',
        lastUsedAgo: 'Last used 1 month ago',
        linkedSessions: 11,
        icon: Icons.view_headline,
      ),
      const ArchivedItem(
        id: 'tmpl-2',
        title: 'Hill Sprints Explosive Block',
        category: ArchiveCategory.template,
        archivedAgo: 'Archived 1 month ago',
        lastUsedAgo: 'Last used 2 months ago',
        linkedSessions: 8,
        icon: Icons.trending_up,
      ),
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    _chartAnimController.dispose();
    super.dispose();
  }

  // ─── Filtered Lists ────────────────────────────────────────────────────────
  List<ArchivedItem> _getItemsForCategory(ArchiveCategory category) {
    return _items.where((item) {
      if (item.category != category) return false;
      if (_searchQuery.isEmpty) return true;
      return item.title.toLowerCase().contains(_searchQuery) ||
          item.archivedAgo.toLowerCase().contains(_searchQuery) ||
          item.lastUsedAgo.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  // ─── Interactive Actions: Restore & Permanent Delete ───────────────────────

  void _confirmRestore(ArchivedItem item) {
    final sectionName = item.category == ArchiveCategory.activity
        ? 'Activities'
        : 'Session Templates';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.unarchive_outlined, color: _mint, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: UText(
                'Restore Item?',
                style: TextStyle(
                  color: _offWhite,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: UText(
          'Are you sure you want to restore "${item.title}"?\n\nThe item will be returned to its relevant active section in $sectionName.',
          style: TextStyle(color: _stoneGrey, fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: UText('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: _offWhite,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _items.removeWhere((i) => i.id == item.id);
                if (_items.isEmpty) {
                  _isEmptyState = true;
                }
              });
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: UText('"${item.title}" restored to active $sectionName.'),
                  backgroundColor: _forest,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: const UText('Restore', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _confirmDeletePermanently(ArchivedItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: _errorRed, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: UText(
                'Delete Permanently?',
                style: TextStyle(color: _offWhite, fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: UText(
          'Are you sure you want to permanently delete "${item.title}"?\n\nThis will remove historical links to ${item.linkedSessions} sessions and cannot be undone.',
          style: TextStyle(color: _stoneGrey, fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: UText('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF690005),
              foregroundColor: _errorRed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _items.removeWhere((i) => i.id == item.id);
                if (_items.isEmpty) {
                  _isEmptyState = true;
                }
              });
            },
            child: const UText('Delete Permanently', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _restoreAll() {
    if (_items.isEmpty) return;
    setState(() {
      _items.clear();
      _isEmptyState = true;
    });
  }

  void _emptyArchive() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _carbon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: UText(
          'Empty Entire Archive?',
          style: TextStyle(color: _offWhite, fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: UText(
          'This will permanently delete all archived activities and session templates.',
          style: TextStyle(color: _stoneGrey, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: UText('Cancel', style: TextStyle(color: _stoneGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF690005),
              foregroundColor: _errorRed,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _items.clear();
                _isEmptyState = true;
              });
            },
            child: const UText('Empty Archive', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // ─── Build Method ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: AppBar(
        backgroundColor: _obsidian,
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
            'Archive',
            style: TextStyle(
              color: _mint,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),
        centerTitle: false,
        actions: [
          // Quick Toggle Complete Empty State vs Populated State Button
          IconButton(
            tooltip: _isEmptyState
                ? 'Switch to Populated Archive'
                : 'Switch to Empty Archive',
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
              } else if (val == 'restore_all') {
                _restoreAll();
              } else if (val == 'empty_all') {
                _emptyArchive();
              } else if (val == 'reset') {
                setState(() {
                  _resetDemoData();
                  _isEmptyState = false;
                  _activitiesExpanded = true;
                  _templatesExpanded = false;
                  _searchController.clear();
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
                      _isEmptyState ? 'View Populated State' : 'View Empty State',
                      style: TextStyle(color: _offWhite, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (!_isEmptyState && _items.isNotEmpty) ...[
                PopupMenuItem(
                  value: 'restore_all',
                  child: Row(
                    children: [
                      Icon(Icons.unarchive_outlined, color: _mint, size: 18),
                      SizedBox(width: 10),
                      UText('Restore All Items', style: TextStyle(color: _offWhite, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'empty_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, color: _errorRed, size: 18),
                      SizedBox(width: 10),
                      UText('Empty Entire Archive', style: TextStyle(color: _errorRed, fontSize: 13)),
                    ],
                  ),
                ),
              ],
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.restart_alt, color: _offWhite, size: 18),
                    SizedBox(width: 10),
                    UText('Reset Demo Data', style: TextStyle(color: _offWhite, fontSize: 13)),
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
      // Clean separation of full-screen states
      body: _isEmptyState
          ? _buildEmptyStateView()
          : _buildPopulatedStateView(),
    );
  }

  // ===========================================================================
  // STATE 1: COMPLETE POPULATED STATE VIEW (Screenshot 1 / Figma Frame 2)
  // ===========================================================================

  Widget _buildPopulatedStateView() {
    final activityItems = _getItemsForCategory(ArchiveCategory.activity);
    final templateItems = _getItemsForCategory(ArchiveCategory.template);

    final totalVisible = activityItems.length + templateItems.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Search Bar ────────────────────────────────────────────────────
          _buildSearchBar(),
          const SizedBox(height: 20),

          // ─── Optional Animated Analytics Card ──────────────────────────────
          _buildInteractiveArchiveChart(),
          const SizedBox(height: 24),

          // If search yielded no results across all sections
          if (_searchQuery.isNotEmpty && totalVisible == 0) ...[
            _buildNoSearchResults(),
          ] else ...[
            // ─── Section 1: Activities ───────────────────────────────────────
            _buildCategorySection(
              title: 'Activities',
              items: activityItems,
              isExpanded: _activitiesExpanded,
              onToggle: () {
                setState(() => _activitiesExpanded = !_activitiesExpanded);
              },
            ),
            const SizedBox(height: 20),



            // ─── Section 3: Session Templates ────────────────────────────────
            _buildCategorySection(
              title: 'Session Templates',
              items: templateItems,
              badgeSuffix: 'items',
              isExpanded: _templatesExpanded,
              onToggle: () {
                setState(() => _templatesExpanded = !_templatesExpanded);
              },
            ),
          ],
        ],
      ),
    );
  }

  // ─── SEARCH BAR ────────────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(12),
        border: _hairlineBorder,
      ),
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: _offWhite, fontSize: 14),
        decoration: InputDecoration(
          border: InputBorder.none,
          prefixIcon: UlvenikIcon(UlvenikIcons.search, color: _stoneGrey, size: 20),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close, color: _stoneGrey, size: 18),
                  onPressed: () {
                    _searchController.clear();
                  },
                )
              : null,
          hintText: AppStrings.tr('Search archived items...'),
          hintStyle: TextStyle(color: _stoneGrey, fontSize: 14),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  // ─── ANIMATED ARCHIVE CHART ────────────────────────────────────────────────

  Widget _buildInteractiveArchiveChart() {
    final actCount = _getItemsForCategory(ArchiveCategory.activity).length;
    final tmplCount = _getItemsForCategory(ArchiveCategory.template).length;
    final totalCount = actCount + tmplCount;

    if (totalCount == 0) return const SizedBox.shrink();

    final dataList = [
      {'label': 'Activities', 'count': actCount, 'color': _mint},
      {'label': 'Templates', 'count': tmplCount, 'color': _forest},
    ];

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
                    Icon(Icons.inventory_2_outlined, color: _mint, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: UText(
                        'ARCHIVE RETENTION IMPACT',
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
              UText(
                '$totalCount items preserved',
                style: TextStyle(color: _mint, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          UText(
            'Historical logs and telemetry remain linked to session graphs.',
            style: TextStyle(color: _stoneGrey, fontSize: 12),
          ),
          const SizedBox(height: 14),

          // Horizontal Animated Breakdown Bar
          AnimatedBuilder(
            animation: _chartProgress,
            builder: (context, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(9999),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: dataList.map((d) {
                      final count = d['count'] as int;
                      final flex = ((count / totalCount) * 100 * _chartProgress.value).toInt();
                      if (flex <= 0) return const SizedBox.shrink();

                      return Expanded(
                        flex: flex,
                        child: Container(color: d['color'] as Color),
                      );
                    }).toList(),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Interactive legend pills
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: dataList.asMap().entries.map((entry) {
              final idx = entry.key;
              final d = entry.value;
              final isSelected = _touchedChartIndex == idx;

              return InkWell(
                onTap: () {
                  setState(() {
                    _touchedChartIndex = isSelected ? -1 : idx;
                  });
                },
                borderRadius: BorderRadius.circular(9999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected ? _forest.withValues(alpha: 0.2) : Colors.transparent,
                    borderRadius: BorderRadius.circular(9999),
                    border: isSelected ? Border.all(color: _mint, width: 1) : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: d['color'] as Color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      UText(
                        '${d['label']} (${d['count']})',
                        style: TextStyle(
                          color: isSelected ? _mint : _offWhite,
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ─── ACCORDION SECTION ─────────────────────────────────────────────────────

  Widget _buildCategorySection({
    required String title,
    required List<ArchivedItem> items,
    required bool isExpanded,
    required VoidCallback onToggle,
    String? badgeSuffix,
  }) {
    final countLabel = badgeSuffix != null ? '${items.length} $badgeSuffix' : '${items.length}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row with Badge & Animated Chevron
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: UText(
                          title,
                          style: TextStyle(
                            color: _offWhite,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: _carbon,
                          borderRadius: BorderRadius.circular(9999),
                          border: _hairlineBorder,
                        ),
                        child: UText(
                          countLabel,
                          style: TextStyle(
                            color: _stoneGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.05,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: isExpanded ? 0 : -0.25,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(Icons.expand_more,
                    color: _muted,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),

        // Animated expansion container
        AnimatedCrossFade(
          firstChild: Column(
            children: items.map((item) => _buildArchiveCard(item)).toList(),
          ),
          secondChild: const SizedBox.shrink(),
          crossFadeState: isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          duration: const Duration(milliseconds: 250),
        ),
      ],
    );
  }

  // ─── CARD WIDGET (Matching Figma Frame 2 exactly) ──────────────────────────

  Widget _buildArchiveCard(ArchivedItem item) {
    final catHeader = switch (item.category) {
      ArchiveCategory.activity => 'ACTIVITY',
      ArchiveCategory.template => 'SESSION TEMPLATE',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(10),
        border: _hairlineBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Circular Avatar + Metadata + Archive Box Icon
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar with circle border & mint icon
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _forest.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Center(
                  child: UlvenikIcon.fromMaterial(item.icon, color: _mint, size: 20),
                ),
              ),
              const SizedBox(width: 12),

              // Title & Timestamps
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      catHeader,
                      style: TextStyle(
                        color: _stoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.08,
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      item.title,
                      style: TextStyle(
                        color: _offWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      '${item.archivedAgo} · ${item.lastUsedAgo} · Linked to ${item.linkedSessions} sessions',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),

              // Archive Box Icon on right
              Icon(Icons.inventory_2_outlined,
                color: _stoneGrey,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Divider
          Divider(height: 1, color: AppColors.cardBorder),
          const SizedBox(height: 12),

          // Bottom Action Row: Delete Permanently + Restore
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _confirmDeletePermanently(item),
                  child: UText(
                    'Delete Permanently',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _errorRed,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _mint,
                  side: const BorderSide(color: _forest, width: 1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _confirmRestore(item),
                child: const UText(
                  'Restore',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoSearchResults() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(Icons.search_off, color: _stoneGrey, size: 48),
            const SizedBox(height: 12),
            UText(
              'No archived items found',
              style: TextStyle(color: _offWhite, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            UText(
              'No items matching "$_searchQuery"',
              style: TextStyle(color: _stoneGrey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => _searchController.clear(),
              child: UText('Clear Search', style: TextStyle(color: _mint)),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // STATE 2: COMPLETE EMPTY STATE VIEW (Screenshot 2 / Figma Frame 1)
  // ===========================================================================

  Widget _buildEmptyStateView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Large circular icon container with download/archive icon
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _forest.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(Icons.archive_outlined,
                  color: _mint,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Title
            UText(
              'Archive is Empty',
              style: TextStyle(
                color: _offWhite,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),

            // Subtitle
            SizedBox(
              width: 320,
              child: UText(
                'You don’t have any archived Strength & Conditioning items. Archived activities and session templates will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _stoneGrey,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 32),

            // "Return to Dashboard" Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _carbon,
                foregroundColor: _offWhite,
                elevation: 0,
                side: BorderSide(color: AppColors.cardBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
              icon: const UlvenikIcon(UlvenikIcons.back, size: 18),
              label: const UText(
                'Return to Dashboard',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              onPressed: () {
                Navigator.of(context).maybePop();
              },
            ),
            const SizedBox(height: 18),

            // Demo Shortcut to Populated State
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: _mint),
              icon: const Icon(Icons.visibility, size: 16),
              label: const UText(
                'View Populated State (Demo Data)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
              onPressed: () {
                setState(() {
                  _resetDemoData();
                  _isEmptyState = false;
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Convenience alias
typedef ArchiveScreen = SCArchiveScreen;
