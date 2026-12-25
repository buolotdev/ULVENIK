import 'sc_session_details_screen.dart';
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/media_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../data/timeline_store.dart';
import '../data/trainer_store.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import 'dog_media_library.dart';
import 'dog_profile_screen.dart';
import 'goal_details_screen.dart';
import 'timeline_screen.dart';
import 'clients_page_screen.dart';
import 'training_screen.dart';
import 'training_session_screen.dart';
import '../l10n/app_strings.dart';

enum _SearchScope {
  all,
  dogs,
  training,
  sport,
  goals,
  health,
  timeline,
  media,
  competitions,
  clients,
}

class _GlobalSearchItem {
  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final _SearchScope scope;
  final String dogName;
  final String summary;
  final String metricLine;
  final bool isMediaVideo;
  final bool isMediaPhoto;
  final bool isActiveBadge;
  final GoalInfo? goalRef;
  final TimelineEvent? timelineRef;
  final TrainingSession? trainingRef;

  const _GlobalSearchItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.scope,
    required this.dogName,
    required this.summary,
    required this.metricLine,
    this.isMediaVideo = false,
    this.isMediaPhoto = false,
    this.isActiveBadge = false,
    this.goalRef,
    this.timelineRef,
    this.trainingRef,
  });
}

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  String _query = '';
  List<String> _activeFilterChips = [];
  _SearchScope _selectedScope = _SearchScope.all;

  List<String> _recentSearches = [];

  static const List<String> _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _fmtDate(DateTime d) =>
      '${d.day} ${_shortMonths[d.month - 1]} ${d.year}';

  List<String> get _availableDogNames =>
      [for (final d in DogsStore.instance.all) d.name];

  List<_GlobalSearchItem> get _allItems {
    final out = <_GlobalSearchItem>[];
    final seenTimelineKeys = <String>{};
    String dedupKey(String dog, String title, DateTime dt) =>
        '${dog.toLowerCase()}|${title.trim().toLowerCase()}|${_fmtDate(dt)}';
    final dogs = DogsStore.instance.all;

    // 1. Dogs
    for (final d in dogs) {
      out.add(
        _GlobalSearchItem(
          id: 'dg:${d.id}',
          title: d.breed.trim().isNotEmpty ? '${d.name} — ${d.breed}' : d.name,
          subtitle: '${d.isClient ? 'Client Dog' : 'My Dog'} · ${d.details}',
          badge: 'DOG',
          scope: _SearchScope.dogs,
          dogName: d.name,
          summary: d.ownerName != null && d.ownerName!.isNotEmpty
              ? 'Client Owner: ${d.ownerName} · ${d.breed} · ${d.sex}'
              : '${d.breed} · ${d.age} · ${d.sex}',
          metricLine:
              '${d.sessionCount} ${(d.sessionCount) == 1 ? 'session' : 'sessions'} · ${GoalsStore.instance.goalsFor(d.name).where((g) => g.status == GoalStatus.active && !g.archived).length} active goals',
        ),
      );
    }

    // 2. Training sessions (General + S&C)
    for (final s in TrainingSessionStore.sessionsNotifier.value) {
      if (s.status == SessionStatus.draft) continue;
      final durText = s.duration ?? 'Logged';
      seenTimelineKeys.add(dedupKey(s.dogName, s.title, s.date));
      out.add(
        _GlobalSearchItem(
          id: 'tr:${s.id}',
          title: s.title,
          subtitle: '${s.dogName} · ${_fmtDate(s.date)} · $durText',
          badge: 'TRAINING',
          scope: _SearchScope.training,
          dogName: s.dogName,
          summary: s.notes.trim().isNotEmpty
              ? s.notes.trim()
              : '${s.purpose} session at ${s.location}.',
          metricLine:
              'Skills: ${s.skillCount} · Location: ${s.location}',
          trainingRef: s,
        ),
      );
    }

    for (final d in dogs) {
      for (final sc in SCStore.instance.sessions(d.name)) {
        final dur = sc.durationSeconds != null
            ? scDurationSeconds(sc.durationSeconds!)
            : '${sc.entries.length} ${(sc.entries.length) == 1 ? 'exercise' : 'exercises'}';
        final scTitle = sc.name.isEmpty ? 'S&C Session' : sc.name;
        seenTimelineKeys.add(dedupKey(d.name, scTitle, sc.at));
        out.add(
          _GlobalSearchItem(
            id: 'sc:${sc.id}',
            title: scTitle,
            subtitle: '${d.name} · ${_fmtDate(sc.at)} · $dur',
            badge: 'S&C',
            scope: _SearchScope.training,
            dogName: d.name,
            summary: sc.notes.trim().isNotEmpty
                ? sc.notes.trim()
                : 'Strength & conditioning session with ${sc.entries.length} logged exercises.',
            metricLine: 'Exercises: ${sc.entries.length} · $dur',
          ),
        );
      }

      for (final sp in SportStore.instance.sessions(d.name)) {
        final dur = sp.durationMinutes != null && sp.durationMinutes! > 0
            ? '${sp.durationMinutes} min'
            : '${sp.entries.length} entries';
        final spTitle = sp.name.isEmpty ? 'Sport Session' : sp.name;
        seenTimelineKeys.add(dedupKey(d.name, spTitle, sp.at));
        out.add(
          _GlobalSearchItem(
            id: 'sp:${sp.id}',
            title: spTitle,
            subtitle: '${d.name} · ${_fmtDate(sp.at)} · $dur',
            badge: 'SPORT',
            scope: _SearchScope.sport,
            dogName: d.name,
            summary: sp.notes.trim().isNotEmpty
                ? sp.notes.trim()
                : 'Sport training session (${sp.entries.map((e) => e.sportName).join(', ')}).',
            metricLine: 'Entries: ${sp.entries.length} · $dur',
          ),
        );
      }

      // 3. Goals
      for (final g in GoalsStore.instance.goalsFor(d.name)) {
        if (g.archived) continue;
        final isAct = g.status == GoalStatus.active;
        out.add(
          _GlobalSearchItem(
            id: 'gl:${g.id}',
            title: g.title,
            subtitle: '${d.name} · ${isAct ? 'Active' : 'Completed'} · ${g.category}',
            badge: isAct ? 'ACTIVE' : 'DONE',
            scope: _SearchScope.goals,
            dogName: d.name,
            summary: (g.description?.trim().isNotEmpty ?? false)
                ? g.description!.trim()
                : '${g.category} goal for ${d.name}.',
            metricLine: g.isMeasurable
                ? 'Progress: ${g.current} / ${g.targetValue} ${g.targetUnit}'
                : 'Category: ${g.category}${g.priority != null ? ' · Priority: ${g.priority}' : ''}',
            isActiveBadge: isAct,
            goalRef: g,
          ),
        );
      }

      // 4. Media
      for (final m in MediaStore.instance.items(d.name)) {
        final badge = switch (m.type) {
          MediaType.video => 'VIDEO',
          MediaType.photo => 'PHOTO',
          MediaType.document => 'DOC',
        };
        out.add(
          _GlobalSearchItem(
            id: 'md:${m.id}',
            title: m.displayTitle,
            subtitle: '${d.name} · ${_fmtDate(m.mediaDate)}',
            badge: badge,
            scope: _SearchScope.media,
            dogName: d.name,
            summary: m.description.trim().isNotEmpty
                ? m.description.trim()
                : '${badge.toLowerCase()} stored in ${d.name} Media Library.',
            metricLine: '${m.name} · ${(m.size / 1024).toStringAsFixed(0)} KB',
            isMediaVideo: m.type == MediaType.video,
            isMediaPhoto: m.type == MediaType.photo,
          ),
        );
      }

      // 5. Health
      for (final r in HealthStore.instance.reminders(d.name)) {
        out.add(
          _GlobalSearchItem(
            id: 'hr:${r.id}',
            title: r.title,
            subtitle: '${d.name} · ${_fmtDate(r.due)} · ${r.type.label}',
            badge: 'HEALTH',
            scope: _SearchScope.health,
            dogName: d.name,
            summary: r.notes.trim().isNotEmpty
                ? r.notes.trim()
                : '${r.type.label} reminder (${r.completed ? 'Completed' : 'Pending'}).',
            metricLine: 'Status: ${r.completed ? 'Completed' : 'Upcoming'} · Repeat: ${r.repeat}',
          ),
        );
      }
      for (final log in HealthStore.instance.allLogs(d.name)) {
        seenTimelineKeys.add(dedupKey(d.name, log.title, log.date));
        out.add(
          _GlobalSearchItem(
            id: 'hl:${log.id}',
            title: log.title,
            subtitle: '${d.name} · ${_fmtDate(log.date)} · ${log.area}',
            badge: 'HEALTH',
            scope: _SearchScope.health,
            dogName: d.name,
            summary: log.notes.trim().isNotEmpty
                ? log.notes.trim()
                : '${log.area} record logged for ${d.name}.',
            metricLine: 'Area: ${log.area}',
          ),
        );
      }
      for (final w in HealthStore.instance.weights(d.name)) {
        out.add(
          _GlobalSearchItem(
            id: 'hw:${w.id}',
            title: 'Weight · ${w.value} ${w.unit}',
            subtitle: '${d.name} · ${_fmtDate(w.date)}',
            badge: 'HEALTH',
            scope: _SearchScope.health,
            dogName: d.name,
            summary: w.notes.trim().isNotEmpty ? w.notes.trim() : 'Body weight entry.',
            metricLine: 'Recorded: ${w.value} ${w.unit}',
          ),
        );
      }
      for (final b in HealthStore.instance.bcs(d.name)) {
        out.add(
          _GlobalSearchItem(
            id: 'hb:${b.id}',
            title: 'Body Condition Score · ${b.score}/9',
            subtitle: '${d.name} · ${_fmtDate(b.date)} · BCS',
            badge: 'HEALTH',
            scope: _SearchScope.health,
            dogName: d.name,
            summary: b.notes.trim().isNotEmpty
                ? b.notes.trim()
                : 'Body condition score logged for ${d.name}.',
            metricLine: 'Score: ${b.score}/9',
          ),
        );
      }

      // 6. Competitions
      for (final c in SportStore.instance.competitions(d.name)) {
        if (c.archived) continue;
        seenTimelineKeys.add(dedupKey(d.name, c.name, c.date));
        out.add(
          _GlobalSearchItem(
            id: 'cp:${c.id}',
            title: c.name,
            subtitle: '${d.name} · ${_fmtDate(c.date)} · ${c.sportName}',
            badge: 'COMPETITION',
            scope: _SearchScope.competitions,
            dogName: d.name,
            summary: c.notes.trim().isNotEmpty
                ? c.notes.trim()
                : '${c.sportName} (${c.level.isNotEmpty ? c.level : c.status}) at ${c.location.isNotEmpty ? c.location : 'Venue TBD'}.',
            metricLine: 'Status: ${c.status == 'Upcoming' && !c.isUpcoming ? 'Past' : c.status}${c.placement.isNotEmpty ? ' · Placement: ${c.placement}' : ''}',
            isActiveBadge: c.isUpcoming,
          ),
        );
      }
    }

    // 7. Timeline events (milestones + non-duplicate timeline records)
    for (final ev in TimelineStore.instance.events()) {
      if (seenTimelineKeys.contains(dedupKey(ev.dog, ev.title, ev.at))) {
        continue;
      }
      out.add(
        _GlobalSearchItem(
          id: 'tl:${ev.id}',
          title: ev.title,
          subtitle: '${ev.dog} · ${_fmtDate(ev.at)} · ${ev.typeLabel}',
          badge: 'TIMELINE',
          scope: _SearchScope.timeline,
          dogName: ev.dog,
          summary: ev.notes.trim().isNotEmpty
              ? ev.notes.trim()
              : (ev.detail.isNotEmpty ? ev.detail : '${ev.category} timeline event.'),
          metricLine: '${ev.category} · ${ev.typeLabel}',
          timelineRef: ev,
        ),
      );
    }

    // 8. Clients
    for (final c in TrainerStore.instance.clients()) {
      if (c.archived) continue;
      final dogLabel = c.dogs.isNotEmpty ? c.dogs.join(', ') : 'No dog linked';
      out.add(
        _GlobalSearchItem(
          id: 'cl:${c.id}',
          title: c.name,
          subtitle: 'Client · Dogs: $dogLabel',
          badge: 'CLIENT',
          scope: _SearchScope.clients,
          dogName: c.dogs.isNotEmpty ? c.dogs.first : c.name,
          summary: c.email.isNotEmpty
              ? 'Email: ${c.email}${c.phone.isNotEmpty ? ' · ${c.phone}' : ''}'
              : 'Synced client workspace.',
          metricLine: c.active ? 'Active Client' : 'Inactive Client',
          isActiveBadge: c.active,
        ),
      );
    }

    return out;
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _query);
    _searchFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
    });
  }

  void _removeFilterChip(String chip) {
    setState(() {
      _activeFilterChips.remove(chip);
      if (chip == _scopeLabel(_selectedScope)) {
        _selectedScope = _SearchScope.all;
      }
    });
  }

  void _clearAllFilters() {
    setState(() {
      _activeFilterChips = [];
      _selectedScope = _SearchScope.all;
    });
  }

  void _selectScope(_SearchScope scope) {
    setState(() {
      _selectedScope = scope;
      _activeFilterChips.removeWhere((c) => _scopeNames.contains(c));
      if (scope != _SearchScope.all) {
        _activeFilterChips.add(_scopeLabel(scope));
      }
    });
  }

  void _toggleDogFilter(String dog) {
    setState(() {
      if (_activeFilterChips.contains(dog)) {
        _activeFilterChips.remove(dog);
      } else {
        _activeFilterChips.removeWhere((c) => !_scopeNames.contains(c));
        _activeFilterChips.add(dog);
      }
    });
  }

  static const Set<String> _scopeNames = {
    'Dogs',
    'Training',
    'Sport',
    'Goals',
    'Health',
    'Timeline',
    'Media',
    'Competitions',
    'Clients',
  };

  String _scopeLabel(_SearchScope scope) {
    switch (scope) {
      case _SearchScope.all:
        return 'All';
      case _SearchScope.dogs:
        return 'Dogs';
      case _SearchScope.training:
        return 'Training';
      case _SearchScope.sport:
        return 'Sport';
      case _SearchScope.goals:
        return 'Goals';
      case _SearchScope.health:
        return 'Health';
      case _SearchScope.timeline:
        return 'Timeline';
      case _SearchScope.media:
        return 'Media';
      case _SearchScope.competitions:
        return 'Competitions';
      case _SearchScope.clients:
        return 'Clients';
    }
  }

  String _sectionHeaderTitle(_SearchScope scope) {
    switch (scope) {
      case _SearchScope.training:
        return 'TRAINING SESSIONS';
      case _SearchScope.sport:
        return 'SPORT SESSIONS';
      case _SearchScope.goals:
        return 'GOALS';
      case _SearchScope.media:
        return 'MEDIA';
      case _SearchScope.dogs:
        return 'DOGS';
      case _SearchScope.health:
        return 'HEALTH RECORDS';
      case _SearchScope.timeline:
        return 'TIMELINE';
      case _SearchScope.competitions:
        return 'COMPETITIONS';
      case _SearchScope.clients:
        return 'CLIENTS';
      case _SearchScope.all:
        return 'RESULTS';
    }
  }

  int _countForScope(_SearchScope scope) {
    if (scope == _SearchScope.all) return _allItems.length;
    return _allItems.where((i) => i.scope == scope).length;
  }

  List<_GlobalSearchItem> get _filteredItems {
    final q = _query.trim().toLowerCase();
    final activeDogs =
        _activeFilterChips.where((c) => !_scopeNames.contains(c)).toSet();
    final activeScopes =
        _activeFilterChips.where((c) => _scopeNames.contains(c)).toSet();

    final filtered = _allItems.where((item) {
      if (_selectedScope != _SearchScope.all && item.scope != _selectedScope) {
        return false;
      }
      if (activeScopes.isNotEmpty) {
        final itemScopeName = _scopeLabel(item.scope);
        if (_selectedScope == _SearchScope.all &&
            !activeScopes.contains(itemScopeName)) {
          return false;
        }
      }
      if (activeDogs.isNotEmpty && !activeDogs.contains(item.dogName)) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q) ||
          item.dogName.toLowerCase().contains(q) ||
          item.badge.toLowerCase().contains(q) ||
          item.summary.toLowerCase().contains(q) ||
          item.metricLine.toLowerCase().contains(q);
    }).toList();

    if (q.isNotEmpty) {
      int matchRank(_GlobalSearchItem item) {
        final title = item.title.toLowerCase();
        final dog = item.dogName.toLowerCase();
        if (dog == q || title == q) return 0;
        if (dog.startsWith(q) || title.startsWith(q)) return 1;
        return 2;
      }

      filtered.sort((a, b) => matchRank(a).compareTo(matchRank(b)));
    }
    return filtered;
  }

  void _applyRecentSearch(String term) {
    setState(() {
      _query = term;
      _searchController.text = term;
      _searchController.selection = TextSelection.collapsed(
        offset: term.length,
      );
      _recentSearches.remove(term);
      _recentSearches.insert(0, term);
    });
  }

  void _recordSearchTerm(String term) {
    final cleaned = term.trim();
    if (cleaned.isEmpty) return;
    setState(() {
      _recentSearches.removeWhere(
        (e) => e.toLowerCase() == cleaned.toLowerCase(),
      );
      _recentSearches.insert(0, cleaned);
      if (_recentSearches.length > 8) {
        _recentSearches = _recentSearches.sublist(0, 8);
      }
    });
  }

  void _openResultPreview(_GlobalSearchItem item) {
    if (_query.trim().isNotEmpty) {
      _recordSearchTerm(_query);
    }

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.cardBorder, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.secondaryTextStoneGrey.withValues(
                        alpha: 0.35,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _buildResultBadge(item),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: UText(
                        item.dogName,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.secondaryTextStoneGrey,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: Icon(Icons.close_rounded,
                        color: AppColors.secondaryTextStoneGrey,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                UText(
                  item.title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryTextOffWhite,
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  item.subtitle,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.secondaryTextStoneGrey,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundObsidian,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UText(
                        item.summary,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.primaryTextOffWhite,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const UlvenikIcon(UlvenikIcons.progress,
                            size: 15,
                            color: Color(0xFF53A689),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: UText(
                              item.metricLine,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.secondaryTextStoneGrey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      _navigateToLinkedDestination(item);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryForestGreen,
                      foregroundColor: AppColors.onForestGreen,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: UText(
                      _destinationActionLabel(item.scope),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _destinationActionLabel(_SearchScope scope) {
    switch (scope) {
      case _SearchScope.training:
        return 'Open Session Details';
      case _SearchScope.sport:
        return 'Open Sport Session';
      case _SearchScope.goals:
        return 'Open Goal Details';
      case _SearchScope.dogs:
        return 'Open Dog Profile';
      case _SearchScope.health:
        return 'Open Health Record';
      case _SearchScope.timeline:
        return 'Open Timeline Event';
      case _SearchScope.media:
        return 'Open Media Record';
      case _SearchScope.competitions:
        return 'View Competition Entry';
      case _SearchScope.clients:
        return 'Open Client Record';
      case _SearchScope.all:
        return 'Open Record';
    }
  }

  void _navigateToLinkedDestination(_GlobalSearchItem item) {
    Widget? screen;
    switch (item.scope) {
      case _SearchScope.training:
        if (item.trainingRef != null) {
          screen = TrainingSessionScreen(session: item.trainingRef!);
        } else if (item.badge == 'S&C') {
          screen = DogProfileScreen(
            dogName: item.dogName,
            initialTab: 'S&C',
          );
        } else {
          screen = DogProfileScreen(
            dogName: item.dogName,
            initialTab: 'Training',
          );
        }
        break;
      case _SearchScope.sport:
        screen = DogProfileScreen(
          dogName: item.dogName,
          initialTab: 'Sport',
        );
        break;
      case _SearchScope.goals:
        final g = item.goalRef;
        screen = GoalDetailsScreen(
          title: item.title,
          category: (g?.category ?? 'Training').toUpperCase(),
          current: g?.current.toInt() ?? 0,
          total: g?.targetValue?.toInt() ?? 1,
        );
        break;
      case _SearchScope.dogs:
        screen = DogProfileScreen(dogName: item.dogName);
        break;
      case _SearchScope.health:
        screen = DogProfileScreen(
          dogName: item.dogName,
          initialTab: 'Health',
        );
        break;
      case _SearchScope.media:
        screen = DogMediaLibrary(dogName: item.dogName);
        break;
      case _SearchScope.timeline:
        if (item.timelineRef != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (ctx) => item.timelineRef!.open(ctx),
            ),
          );
          return;
        }
        screen = const TimelineScreen();
        break;
      case _SearchScope.competitions:
        screen = DogProfileScreen(
          dogName: item.dogName,
          initialTab: 'Sport',
        );
        break;
      case _SearchScope.clients:
        screen = const ClientsPageScreen();
        break;
      case _SearchScope.all:
        AppSnackbar.show(
          context,
          title: item.title,
          message: '${item.metricLine} — synced in ${item.dogName} workspace.',
          type: SnackbarType.info,
        );
        return;
    }

    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
  }

  @override
  Widget build(BuildContext context) {
    final bool showRecentState =
        _query.trim().isEmpty &&
        _selectedScope == _SearchScope.all &&
        _activeFilterChips.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      // CRITICAL: Modal screen — strictly NO bottomNavigationBar
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            DogsStore.instance,
            TrainingSessionStore.sessionsNotifier,
            SCStore.instance,
            SportStore.instance,
            HealthStore.instance,
            GoalsStore.instance,
            MediaStore.instance,
            TimelineStore.instance,
            TrainerStore.instance,
          ]),
          builder: (context, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopSearchHeader(),
                Container(height: 1, color: AppColors.cardBorder),
                _buildFilterAndScopeSection(),
                Expanded(
                  child: showRecentState
                      ? _buildRecentAndDiscoveryBody()
                      : _buildSearchResultsBody(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopSearchHeader() {
    final bool hasText = _query.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'Search All Records',
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.primaryTextOffWhite,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.cardsCarbon,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _searchFocusNode.hasFocus
                          ? AppColors.primaryForestGreen.withValues(alpha: 0.55)
                          : AppColors.cardBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      UlvenikIcon(UlvenikIcons.search,
                        color: AppColors.secondaryTextStoneGrey,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onChanged: _onQueryChanged,
                          onSubmitted: _recordSearchTerm,
                          cursorColor: AppColors.primaryForestGreen,
                          cursorWidth: 1.8,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: AppStrings.tr('Search all records...'),
                            hintStyle: TextStyle(
                              fontFamily: 'Inter',
                              color: AppColors.secondaryTextStoneGrey,
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (hasText)
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _searchController.clear();
                              _query = '';
                              _activeFilterChips = [];
                              _selectedScope = _SearchScope.all;
                            });
                            _searchFocusNode.requestFocus();
                          },
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.close_rounded,
                              color: AppColors.secondaryTextStoneGrey,
                              size: 18,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                  child: UText(
                    'Cancel',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.secondaryTextStoneGrey,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterAndScopeSection() {
    if (_activeFilterChips.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < _activeFilterChips.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          _buildRemovableChip(_activeFilterChips[i]),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: _clearAllFilters,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: UText(
                      'Clear All',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.primaryForestGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildScopePillsRow(),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      child: _buildScopePillsRow(),
    );
  }

  Widget _buildRemovableChip(String label) {
    return GestureDetector(
      onTap: () => _removeFilterChip(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.cardBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UText(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(width: 7),
            Icon(Icons.close_rounded,
              size: 14,
              color: AppColors.secondaryTextStoneGrey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopePillsRow() {
    const scopes = _SearchScope.values;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (int i = 0; i < scopes.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _buildScopePill(scopes[i]),
          ],
          if (_availableDogNames.isNotEmpty) ...[
            const SizedBox(width: 10),
            Container(
              width: 1,
              height: 20,
              color: AppColors.cardBorder,
            ),
            const SizedBox(width: 10),
            for (final dog in _availableDogNames) ...[
              _buildDogQuickPill(dog),
              const SizedBox(width: 8),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildScopePill(_SearchScope scope) {
    final bool selected = _selectedScope == scope;
    return GestureDetector(
      onTap: () => _selectScope(scope),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryForestGreen.withValues(alpha: 0.22)
              : AppColors.cardsCarbon,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.primaryForestGreen
                : AppColors.cardBorder,
            width: 1,
          ),
        ),
        child: UText(
          _scopeLabel(scope),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected
                ? AppColors.primaryTextOffWhite
                : AppColors.secondaryTextStoneGrey,
          ),
        ),
      ),
    );
  }

  Widget _buildDogQuickPill(String dog) {
    final bool active = _activeFilterChips.contains(dog);
    return GestureDetector(
      onTap: () => _toggleDogFilter(dog),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? AppColors.secondarySage.withValues(alpha: 0.22)
              : AppColors.cardsCarbon,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AppColors.secondarySage : AppColors.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UlvenikIcon(UlvenikIcons.dogs,
              size: 12,
              color: active
                  ? AppColors.primaryTextOffWhite
                  : AppColors.secondaryTextStoneGrey,
            ),
            const SizedBox(width: 5),
            UText(
              dog,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active
                    ? AppColors.primaryTextOffWhite
                    : AppColors.secondaryTextStoneGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentAndDiscoveryBody() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        if (_recentSearches.isNotEmpty) ...[
          Row(
            children: [
              UText(
                'RECENT SEARCHES',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                  color: AppColors.secondaryTextStoneGrey,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _recentSearches.clear()),
                child: UText(
                  'Clear All',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primaryForestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _recentSearches.length; i++) ...[
                  if (i > 0)
                    Container(height: 1, color: AppColors.cardBorder),
                  InkWell(
                    onTap: () => _applyRecentSearch(_recentSearches[i]),
                    borderRadius: BorderRadius.vertical(
                      top: i == 0 ? const Radius.circular(16) : Radius.zero,
                      bottom: i == _recentSearches.length - 1
                          ? const Radius.circular(16)
                          : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          UlvenikIcon(UlvenikIcons.history,
                            size: 18,
                            color: AppColors.secondaryTextStoneGrey,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: UText(
                              _recentSearches[i],
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primaryTextOffWhite,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _recentSearches.removeAt(i);
                              });
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.close_rounded,
                                size: 16,
                                color: AppColors.secondaryTextStoneGrey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
        UText(
          'SEARCH ACROSS WORKSPACE',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: AppColors.secondaryTextStoneGrey,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildDiscoveryCard(
              icon: Icons.pets_outlined,
              label: 'Dogs',
              count: '${_countForScope(_SearchScope.dogs)} ${(_countForScope(_SearchScope.dogs)) == 1 ? 'profile' : 'profiles'}',
              scope: _SearchScope.dogs,
            ),
            _buildDiscoveryCard(
              icon: Icons.fitness_center_rounded,
              label: 'Training',
              count: '${_countForScope(_SearchScope.training)} ${(_countForScope(_SearchScope.training)) == 1 ? 'session' : 'sessions'}',
              scope: _SearchScope.training,
            ),
            _buildDiscoveryCard(
              icon: Icons.sports_outlined,
              label: 'Sport',
              count: '${_countForScope(_SearchScope.sport)} ${(_countForScope(_SearchScope.sport)) == 1 ? 'session' : 'sessions'}',
              scope: _SearchScope.sport,
            ),
            _buildDiscoveryCard(
              icon: Icons.adjust_rounded,
              label: 'Goals',
              count: '${_countForScope(_SearchScope.goals)} ${(_countForScope(_SearchScope.goals)) == 1 ? 'goal' : 'goals'}',
              scope: _SearchScope.goals,
            ),
            _buildDiscoveryCard(
              icon: Icons.favorite_border_rounded,
              label: 'Health',
              count: '${_countForScope(_SearchScope.health)} ${(_countForScope(_SearchScope.health)) == 1 ? 'record' : 'records'}',
              scope: _SearchScope.health,
            ),
            _buildDiscoveryCard(
              icon: Icons.timeline_rounded,
              label: 'Timeline',
              count: '${_countForScope(_SearchScope.timeline)} ${(_countForScope(_SearchScope.timeline)) == 1 ? 'event' : 'events'}',
              scope: _SearchScope.timeline,
            ),
            _buildDiscoveryCard(
              icon: Icons.perm_media_outlined,
              label: 'Media',
              count: '${_countForScope(_SearchScope.media)} ${(_countForScope(_SearchScope.media)) == 1 ? 'item' : 'items'}',
              scope: _SearchScope.media,
            ),
            _buildDiscoveryCard(
              icon: Icons.emoji_events_outlined,
              label: 'Competitions',
              count: '${_countForScope(_SearchScope.competitions)} ${(_countForScope(_SearchScope.competitions)) == 1 ? 'entry' : 'entries'}',
              scope: _SearchScope.competitions,
            ),
            _buildDiscoveryCard(
              icon: Icons.people_outline_rounded,
              label: 'Clients',
              count: '${_countForScope(_SearchScope.clients)} ${(_countForScope(_SearchScope.clients)) == 1 ? 'client' : 'clients'}',
              scope: _SearchScope.clients,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscoveryCard({
    required IconData icon,
    required String label,
    required String count,
    required _SearchScope scope,
  }) {
    final width = (MediaQuery.of(context).size.width - 40) / 2;
    return GestureDetector(
      onTap: () => _selectScope(scope),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primaryForestGreen.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: UlvenikIcon.fromMaterial(
                icon,
                size: 18,
                color: const Color(0xFF53A689),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UText(
                    label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryTextOffWhite,
                    ),
                  ),
                  const SizedBox(height: 2),
                  UText(
                    count,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: AppColors.secondaryTextStoneGrey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultsBody() {
    final results = _filteredItems;
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.cardsCarbon,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Icon(Icons.search_off_rounded,
                  color: AppColors.secondaryTextStoneGrey,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              UText(
                'No matches for "${_query.trim()}"',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryTextOffWhite,
                ),
              ),
              const SizedBox(height: 6),
              UText(
                'Try clearing active scope filters or searching by dog name, session, goal, or health log.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  height: 1.45,
                  color: AppColors.secondaryTextStoneGrey,
                ),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_query.trim().isNotEmpty &&
                        (_activeFilterChips.isNotEmpty ||
                            _selectedScope != _SearchScope.all)) {
                      _query = '';
                      _searchController.clear();
                      _activeFilterChips = [];
                      _selectedScope = _SearchScope.all;
                    } else if (_query.trim().isNotEmpty) {
                      _query = '';
                      _searchController.clear();
                    } else {
                      _activeFilterChips = [];
                      _selectedScope = _SearchScope.all;
                    }
                  });
                },
                child: UText(
                  (_query.trim().isNotEmpty &&
                          (_activeFilterChips.isNotEmpty ||
                              _selectedScope != _SearchScope.all))
                      ? 'Clear All'
                      : (_query.trim().isNotEmpty
                          ? 'Clear Search'
                          : 'Clear Filters'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryForestGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Group in canonical order, ranking Dogs first when there is a direct dog profile match
    final q = _query.trim().toLowerCase();
    final hasExactDogMatch = q.isNotEmpty &&
        results.any(
          (r) =>
              r.scope == _SearchScope.dogs &&
              (r.dogName.toLowerCase() == q || r.title.toLowerCase().startsWith(q)),
        );
    final groupOrder = <_SearchScope>[
      if (hasExactDogMatch) _SearchScope.dogs,
      _SearchScope.training,
      _SearchScope.sport,
      _SearchScope.goals,
      _SearchScope.media,
      if (!hasExactDogMatch) _SearchScope.dogs,
      _SearchScope.health,
      _SearchScope.timeline,
      _SearchScope.competitions,
      _SearchScope.clients,
    ];

    final sections = <Widget>[];
    for (final scope in groupOrder) {
      final groupItems = results.where((r) => r.scope == scope).toList();
      if (groupItems.isEmpty) continue;

      if (sections.isNotEmpty) {
        sections.add(const SizedBox(height: 22));
      }
      sections.add(
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: UText(
            _sectionHeaderTitle(scope),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.4,
              color: AppColors.secondaryTextStoneGrey,
            ),
          ),
        ),
      );
      sections.add(_buildSectionCard(groupItems));
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: sections,
    );
  }

  Widget _buildSectionCard(List<_GlobalSearchItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) Container(height: 1, color: AppColors.cardBorder),
            _buildResultRow(
              items[i],
              isFirst: i == 0,
              isLast: i == items.length - 1,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultRow(
    _GlobalSearchItem item, {
    required bool isFirst,
    required bool isLast,
  }) {
    final bool isMedia = item.isMediaVideo || item.isMediaPhoto;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openResultPreview(item),
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(16) : Radius.zero,
          bottom: isLast ? const Radius.circular(16) : Radius.zero,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: isMedia ? 13 : 15,
          ),
          child: Row(
            children: [
              _buildLeadingIcon(item),
              SizedBox(width: isMedia ? 14 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHighlightedTitle(item.title, _query.trim()),
                    const SizedBox(height: 4),
                    UText(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: AppColors.secondaryTextStoneGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _buildResultBadge(item),
              const SizedBox(width: 10),
              UlvenikIcon(UlvenikIcons.details,
                size: 18,
                color: AppColors.secondaryTextStoneGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingIcon(_GlobalSearchItem item) {
    if (item.isMediaVideo || item.isMediaPhoto) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.cardBorder,
            width: 1,
          ),
        ),
        child: Center(
          child: UlvenikIcon.fromMaterial(
            item.isMediaVideo
                ? Icons.play_arrow_outlined
                : Icons.image_outlined,
            color: AppColors.secondaryTextStoneGrey,
            size: item.isMediaVideo ? 23 : 20,
          ),
        ),
      );
    }

    switch (item.scope) {
      case _SearchScope.training:
        return const SizedBox(
          width: 22,
          height: 22,
          child: CustomPaint(painter: _BarbellGlyphPainter()),
        );
      case _SearchScope.sport:
        return Icon(Icons.sports_outlined,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.goals:
        return const SizedBox(
          width: 22,
          height: 22,
          child: CustomPaint(painter: _ConcentricTargetPainter()),
        );
      case _SearchScope.dogs:
        return UlvenikIcon(UlvenikIcons.dogs,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.health:
        return UlvenikIcon(UlvenikIcons.health,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.timeline:
        return UlvenikIcon(UlvenikIcons.history,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.competitions:
        return Icon(Icons.emoji_events_outlined,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.clients:
        return Icon(Icons.person_outline_rounded,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
      case _SearchScope.media:
      case _SearchScope.all:
        return Icon(Icons.insert_drive_file_outlined,
          size: 20,
          color: AppColors.secondaryTextStoneGrey,
        );
    }
  }

  Widget _buildHighlightedTitle(String title, String query) {
    final baseStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      color: AppColors.primaryTextOffWhite,
    );

    if (query.isEmpty) {
      return UText(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final lowerTitle = title.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final matchIndex = lowerTitle.indexOf(lowerQuery);
    if (matchIndex < 0) {
      return UText(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final before = title.substring(0, matchIndex);
    final match = title.substring(matchIndex, matchIndex + query.length);
    final after = title.substring(matchIndex + query.length);

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.primaryForestGreen.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(4),
              ),
              child: UText(
                match,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryTextOffWhite,
                ),
              ),
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }

  Widget _buildResultBadge(_GlobalSearchItem item) {
    if (item.isActiveBadge) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
        decoration: BoxDecoration(
          color: AppColors.primaryForestGreen.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.primaryForestGreen.withValues(alpha: 0.42),
            width: 1,
          ),
        ),
        child: UText(
          item.badge,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
            color: Color(0xFF43987B),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1,
        ),
      ),
      child: UText(
        item.badge,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
          color: AppColors.secondaryTextStoneGrey,
        ),
      ),
    );
  }
}

class _BarbellGlyphPainter extends CustomPainter {
  const _BarbellGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.secondaryTextStoneGrey
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final cy = size.height / 2;
    // Center bar
    canvas.drawLine(Offset(5.5, cy), Offset(size.width - 5.5, cy), paint);
    // Inner plates
    canvas.drawLine(Offset(5.5, cy - 5.5), Offset(5.5, cy + 5.5), paint);
    canvas.drawLine(
      Offset(size.width - 5.5, cy - 5.5),
      Offset(size.width - 5.5, cy + 5.5),
      paint,
    );
    // Outer plates
    canvas.drawLine(Offset(2.5, cy - 3.5), Offset(2.5, cy + 3.5), paint);
    canvas.drawLine(
      Offset(size.width - 2.5, cy - 3.5),
      Offset(size.width - 2.5, cy + 3.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConcentricTargetPainter extends CustomPainter {
  const _ConcentricTargetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.secondaryTextStoneGrey
      ..strokeWidth = 1.35
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, 8.5, paint);
    canvas.drawCircle(center, 5.2, paint);
    canvas.drawCircle(center, 2.0, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
