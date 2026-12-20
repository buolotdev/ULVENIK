// ignore_for_file: unused_element_parameter
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/skill_library.dart';
import 'exercise_details_screen.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import 'skill_details_screen.dart';
import 'add_skill_screen.dart';
import 'training_screen.dart';
import '../l10n/app_strings.dart';

// ─── Models ───────────────────────────────────────────────────────────────────

class _Skill {
  final String name;
  final int exercises;
  final int sessions;
  final int activeGoals;
  final int videos;
  final String lastTrained;
  final int recencyRank; // lower = trained more recently
  final bool needsWork;
  final bool mastered;
  final DateTime? lastAt;
  final DateTime? addedAt;

  const _Skill({
    required this.name,
    required this.exercises,
    required this.sessions,
    this.activeGoals = 0,
    this.videos = 0,
    required this.lastTrained,
    required this.recencyRank,
    this.needsWork = false,
    this.mastered = false,
    this.lastAt,
    this.addedAt,
  });
}

class _Dog {
  final String name;
  final String breed;
  final bool hasData;
  const _Dog(this.name, this.breed, this.hasData);
}

/// Names of the Core Training skills, so other areas (Sport) can link to them
/// instead of copying them.
List<String> coreSkillNames() => [for (final e in TrainingSessionStore.catalogForDog(null)) e.skillName];

String _formatLastTrained(DateTime? latest) {
  if (latest == null) return 'Not trained yet';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final thatDay = DateTime(latest.year, latest.month, latest.day);
  final diff = today.difference(thatDay).inDays;
  if (diff <= 0) return 'Last trained today';
  if (diff == 1) return 'Last trained yesterday';
  if (diff < 7) return 'Last trained $diff days ago';
  if (diff < 14) return 'Last trained last week';
  final weeks = (diff / 7).floor();
  return 'Last trained $weeks weeks ago';
}

/// Builds the skill rows for [dogName] from the real (synced) skill catalog.
List<_Skill> _skillsFromCatalog(String dogName) {
  var rank = 0;
  return [
    for (final e in TrainingSessionStore.catalogForDog(dogName))
      () {
        final matching = SkillLibrary.sessions(dogName, e.skillName);
        final last = matching.isEmpty ? null : matching.first.date;
        return _Skill(
          name: e.skillName,
          exercises: SkillLibrary.exercises(e.skillName, dogName).length,
          sessions: matching.length,
          lastTrained: _formatLastTrained(last),
          lastAt: last,
          addedAt: SkillLibrary.skillInfo(e.skillName, dogName).createdAt,
          recencyRank: rank++,
        );
      }(),
  ];
}
// ─── Screen ───────────────────────────────────────────────────────────────────

class SkillsListScreen extends StatefulWidget {
  final String dogName;
  final String breed;
  final bool hasData;

  const SkillsListScreen({
    super.key,
    this.dogName = '',
    this.breed = 'Belgian Malinois',
    this.hasData = true,
  });

  @override
  State<SkillsListScreen> createState() => _SkillsListScreenState();
}

class _SkillsListScreenState extends State<SkillsListScreen> {
  static const _filters = ['All', 'Recent', 'Focus Areas'];
  static const _sortLabels = ['Name (A–Z)', 'Most recently trained', 'Date added (newest first)'];

  late List<_Dog> _dogs;
  late _Dog _dog;
  int _filter = 0; // 0 = All (default), 1 = Recent, 2 = Focus Areas
  int _sort = 1; // display order only; never changes records

  List<_Skill> get _allSkills => _skillsFromCatalog(_dog.name);

  // Focus Areas are chosen by the handler, never classified automatically.
  bool _isFocus(String skill) => SkillLibrary.skillInfo(skill, _dog.name).focus;

  String _query = '';
  final TextEditingController _search = TextEditingController();

  bool get _hasData => _allSkills.isNotEmpty;

  void _onCatalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final storeDogs = DogsStore.instance.all;
    final current = _Dog(widget.dogName, widget.breed, widget.hasData);
    if (storeDogs.isNotEmpty) {
      _dogs = [
        for (final d in storeDogs) _Dog(d.name, d.breed, true),
      ];
      _dog = _dogs.firstWhere((d) => d.name == widget.dogName, orElse: () => current);
    } else {
      _dogs = [current];
      _dog = current;
    }
    TrainingSessionStore.skillCatalogNotifier.addListener(_onCatalogChanged);
    TrainingSessionStore.sessionsNotifier.addListener(_onCatalogChanged);
    _search.addListener(() => setState(() => _query = _search.text.toLowerCase()));
  }

  @override
  void dispose() {
    TrainingSessionStore.skillCatalogNotifier.removeListener(_onCatalogChanged);
    TrainingSessionStore.sessionsNotifier.removeListener(_onCatalogChanged);
    _search.dispose();
    super.dispose();
  }
  List<_Skill> get _visible {
    if (!_hasData) return const [];
    final list = _allSkills.where((s) {
      if (_query.isNotEmpty && !s.name.toLowerCase().contains(_query)) return false;
      if (_filter == 1) return s.sessions > 0; // Recent: trained skills only
      if (_filter == 2) return _isFocus(s.name);
      return true;
    }).toList();
    final never = DateTime(1900);
    switch (_filter == 1 ? 1 : _sort) {
      case 0:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case 2: // newest added first; records without a date keep list order, reversed
        list.sort((a, b) {
          final c = (b.addedAt ?? never).compareTo(a.addedAt ?? never);
          return c != 0 ? c : b.recencyRank.compareTo(a.recencyRank);
        });
      default:
        list.sort((a, b) {
          final c = (b.lastAt ?? never).compareTo(a.lastAt ?? never);
          return c != 0 ? c : a.recencyRank.compareTo(b.recencyRank);
        });
    }
    return list;
  }

  /// Exercises matching the search, shown with their parent skill.
  List<(String, String)> get _exerciseMatches {
    if (_query.isEmpty) return const [];
    return [
      for (final s in _allSkills)
        if (_filter == 0 || (_filter == 1 && s.sessions > 0) || (_filter == 2 && _isFocus(s.name)))
          for (final x in SkillLibrary.exercises(s.name, _dog.name))
            if (x.toLowerCase().contains(_query)) (x, s.name),
    ];
  }

  void _openSkillOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.skills, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Manage Skills', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                _showManage(exercises: false);
              },
            ),
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.exercises, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Manage Exercises', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                _showManage(exercises: true);
              },
            ),
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.sort, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Sort Skills', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                _showSort();
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _showSort() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText('Sort Skills',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            for (var i = 0; i < _sortLabels.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: UText(_sortLabels[i], style: TextStyle(color: AppColors.primaryTextOffWhite)),
                trailing: _sort == i ? const Icon(Icons.check, color: Color(0xFF6FBF8E)) : null,
                onTap: () {
                  setState(() {
                    _sort = i;
                    if (_filter == 1) _filter = 0;
                  });
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    );
  }

  /// Active and archived skills (or exercises) of this dog, with Restore.
  void _showManage({required bool exercises}) {
    var archived = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final dog = _dog.name;
        final all = TrainingSessionStore.catalogForDog(dog, includeArchived: true);
        final rows = <Widget>[];
        for (final e in all) {
          final skillArchived = SkillLibrary.skillInfo(e.skillName, dog).archived;
          void open(Widget screen) {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
          }

          if (!exercises) {
            if (skillArchived != archived) continue;
            final n = SkillLibrary.exercises(e.skillName, dog).length;
            rows.add(_manageRow(
              e.skillName,
              '$n ${n == 1 ? 'Exercise' : 'Exercises'}',
              onTap: () => open(SkillDetailsScreen(skillName: e.skillName, dogName: dog)),
              onRestore: !archived
                  ? null
                  : () {
                      SkillLibrary.update(SkillLibrary.skillKey(e.skillName, dog), archived: false);
                      setSheet(() {});
                    },
            ));
          } else {
            if (skillArchived && !archived) continue;
            for (final x in SkillLibrary.exercises(e.skillName, dog, archived: archived)) {
              rows.add(_manageRow(
                x,
                e.skillName,
                onTap: () => open(ExerciseDetailsScreen(exerciseName: x, skillName: e.skillName, dogName: dog)),
                onRestore: !archived
                    ? null
                    : () {
                        SkillLibrary.update(SkillLibrary.exerciseKey(e.skillName, x, dog), archived: false);
                        setSheet(() {});
                      },
              ));
            }
          }
        }
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.7,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
              UText(exercises ? 'Manage Exercises' : 'Manage Skills',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              UText(exercises ? 'Manage your active and archived exercises.' : 'Manage your active and archived skills.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
              const SizedBox(height: 12),
              Row(children: [
                for (final (label, value) in const [('Active', false), ('Archived', true)])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: UText(label,
                          style: TextStyle(
                              color: archived == value
                                  ? AppColors.onForestGreen
                                  : AppColors.primaryTextOffWhite)),
                      showCheckmark: false,
                      selectedColor: AppColors.primaryForestGreen,
                      backgroundColor: AppColors.cardsCarbon,
                      side: BorderSide(color: AppColors.cardBorder),
                      selected: archived == value,
                      onSelected: (_) => setSheet(() => archived = value),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: UText(
                      archived
                          ? (exercises ? 'No archived exercises' : 'No archived skills')
                          : (exercises ? 'No active exercises' : 'No active skills'),
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
                ),
              ...rows,
            ]),
          ),
        );
      }),
    );
  }

  Widget _manageRow(String title, String subtitle, {required VoidCallback onTap, VoidCallback? onRestore}) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: UText(title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontWeight: FontWeight.w600)),
        subtitle: UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
        trailing: onRestore == null
            ? UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey)
            : TextButton(onPressed: onRestore, child: const UText('Restore')),
        onTap: onTap,
      );

  void _chooseFocusAreas() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
            UText('Focus Areas',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            for (final s in _allSkills)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: UText(s.name, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                value: _isFocus(s.name),
                onChanged: (v) {
                  SkillLibrary.update(SkillLibrary.skillKey(s.name, _dog.name), focus: v ?? false);
                  setSheet(() {});
                },
              ),
          ]),
        ),
      ),
    );
  }


  Future<void> _openCreateSkill() async {
    final created = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => AddSkillScreen(dogName: _dog.name)),
    );
    if (created != null && mounted) {
      setState(() => _dog = _Dog(_dog.name, _dog.breed, true));
    }
  }

  void _pickDog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              UText('Select dog',
                  style: TextStyle(
                      color: AppColors.primaryTextOffWhite,
                      fontSize: 18,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ..._dogs.map((d) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _dogAvatar(d.name, 40),
                    title: UText(d.name,
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 15,
                            fontWeight: FontWeight.w500)),
                    subtitle: UText(d.breed,
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12)),
                    trailing: d.name == _dog.name
                        ? Icon(Icons.check,
                            color: AppColors.primaryForestGreen)
                        : null,
                    onTap: () {
                      Navigator.pop(c);
                      setState(() {
                        _dog = d;
                        _filter = 0;
                        _search.clear();
                      });
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final topSafe = MediaQuery.of(context).padding.top;
    final skills = _visible;

    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      body: Stack(
        children: [
          Column(
            children: [
              _buildTopBar(topSafe),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                      children: [
                        _buildDogSelector(),
                        const SizedBox(height: 16),
                        _buildStatStrip(),
                        const SizedBox(height: 12),
                        _buildAddSkillButton(),
                        const SizedBox(height: 16),
                        _buildSearch(),
                        if (_hasData) ...[
                          const SizedBox(height: 12),
                          _buildFilters(),
                        ],
                        const SizedBox(height: 20),
                        if (!_hasData)
                          _buildEmptyState()
                        else if (skills.isEmpty && _exerciseMatches.isEmpty)
                          _buildNoResults()
                        else ...[
                          ...skills.map((s) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildSkillCard(s),
                              )),
                          for (final (x, skill) in _exerciseMatches)
                            _manageRow(x, skill,
                                onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => ExerciseDetailsScreen(
                                            exerciseName: x, skillName: skill, dogName: _dog.name)))),
                        ],
                      ],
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

  /// Full-width Add Skill under the stat cards; scrolls with the page (no FAB).
  Widget _buildAddSkillButton() {
    return SizedBox(
      height: 50,
      child: ElevatedButton.icon(
        onPressed: _openCreateSkill,
        icon: const UlvenikIcon(UlvenikIcons.add, size: 20),
        label: const UText('Add Skill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryForestGreen,
          foregroundColor: AppColors.onForestGreen,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildTopBar(double topSafe) {
    return Container(
      padding: EdgeInsets.only(top: topSafe),
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      child: SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: UlvenikIcon(UlvenikIcons.back,
                    color: AppColors.secondaryTextStoneGrey, size: 28),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: UText('Skills & Exercises',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3)),
              ),
              IconButton(
                tooltip: AppStrings.tr('Skill options'),
                icon: UlvenikIcon(UlvenikIcons.overflowMenu,
                    color: AppColors.secondaryTextStoneGrey),
                onPressed: _openSkillOptions,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dogAvatar(String name, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.secondarySage.withValues(alpha: 0.2),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Center(
        child: UText(name.isEmpty ? '?' : name[0],
            style: TextStyle(
                color: AppColors.secondarySage,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildDogSelector() {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _pickDog,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              _dogAvatar(_dog.name, 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(_dog.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    UText(_dog.breed,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.unfold_more,
                  color: AppColors.secondaryTextStoneGrey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatStrip() {
    // Two equal, tappable cards (no Sessions figure: it lives on the dog profile).
    final skills = _hasData ? _allSkills.length : 0;
    final exercises = _hasData ? _allSkills.fold<int>(0, (a, s) => a + s.exercises) : 0;

    Widget card(String icon, String value, String label, VoidCallback onTap) => Expanded(
          child: Material(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.cardBorder)),
                child: Column(children: [
                  UlvenikIcon(icon, size: 22, color: AppColors.secondarySage),
                  const SizedBox(height: 8),
                  UText(value,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  UText(label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                ]),
              ),
            ),
          ),
        );

    return Row(children: [
      card(UlvenikIcons.skills, '$skills', 'Skills', () => setState(() {
            _filter = 0;
            _search.clear();
          })),
      const SizedBox(width: 12),
      card(UlvenikIcons.exercises, '$exercises', 'Exercises', () => _showManage(exercises: true)),
    ]);
  }

  Widget _buildSearch() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          UlvenikIcon(UlvenikIcons.search,
              color: AppColors.secondaryTextStoneGrey, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _search,
              enabled: _hasData,
              cursorColor: AppColors.primaryForestGreen,
              style: TextStyle(
                  color: AppColors.primaryTextOffWhite, fontSize: 14),
              decoration: InputDecoration(
                hintText: AppStrings.tr('Search skills and exercises...'),
                hintStyle: TextStyle(
                    color: AppColors.secondaryTextStoneGrey, fontSize: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: _search.clear,
              child: Icon(Icons.close,
                  size: 18, color: AppColors.secondaryTextStoneGrey),
            ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final active = _filter == i;
          return GestureDetector(
            onTap: () => setState(() => _filter = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primaryForestGreen
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(
                    color: active
                        ? AppColors.primaryForestGreen
                        : AppColors.cardBorder),
              ),
              child: UText(_filters[i],
                  style: TextStyle(
                      color: active
                          ? AppColors.onForestGreen
                          : AppColors.secondaryTextStoneGrey,
                      fontSize: 13,
                      fontWeight: FontWeight.w500)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSkillCard(_Skill s) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SkillDetailsScreen(skillName: s.name, dogName: _dog.name),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              _thumb(s),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: UText(s.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600)),
                        ),
                        // Subtle indicator for handler-chosen Focus Areas.
                        if (_isFocus(s.name)) ...[
                          const SizedBox(width: 8),
                          Tooltip(
                            message: AppStrings.tr('Focus Area'),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(color: Color(0xFF6FBF8E), shape: BoxShape.circle),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    UText('${s.exercises} ${s.exercises == 1 ? 'Exercise' : 'Exercises'}',
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 13)),
                    // Only when a qualifying session exists; no placeholder wording.
                    if (s.sessions > 0 && s.lastTrained.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      UText(s.lastTrained,
                          style: TextStyle(
                              color: AppColors.secondaryTextStoneGrey,
                              fontSize: 13)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              UlvenikIcon(UlvenikIcons.details, size: 20, color: AppColors.secondaryTextStoneGrey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(_Skill s) {
    final image = SkillLibrary.skillImage(s.name, _dog.name);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: image == null
            ? ColoredBox(
                color: AppColors.backgroundObsidian,
                child: UlvenikIcon(UlvenikIcons.skills, size: 28, color: AppColors.secondaryTextStoneGrey))
            : Image(image: image, fit: BoxFit.cover),
      ),
    );
  }


  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.backgroundObsidian,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: UlvenikIcon(UlvenikIcons.skills,
                size: 30, color: AppColors.primaryForestGreen),
          ),
          const SizedBox(height: 20),
          UText('No Skills Yet',
              style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 22,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          UText(
            "Create your dog’s skills, add exercises and track their progress over time.",
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 15,
                height: 1.5),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: Material(
              color: AppColors.primaryForestGreen,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _openCreateSkill,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: UText('Create First Skill',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.onForestGreen,
                                fontSize: 14,
                                fontWeight: FontWeight.w600)),
                      ),
                      SizedBox(width: 8),
                      UlvenikIcon(UlvenikIcons.details,
                          size: 18, color: AppColors.onForestGreen),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.search_off,
              size: 40,
              color: AppColors.secondaryTextStoneGrey.withValues(alpha: 0.5)),
          const SizedBox(height: 12),
          UText(
              _query.isEmpty && _filter == 1
                  ? 'No recently trained skills'
                  : _query.isEmpty && _filter == 2
                      ? 'No focus areas yet'
                      : 'No matching skills or exercises',
              style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
          const SizedBox(height: 8),
          if (_query.isEmpty && _filter == 2)
            TextButton(
              onPressed: _chooseFocusAreas,
              child: UText('Choose focus areas', style: TextStyle(color: AppColors.primaryForestGreen)),
            ),
          TextButton(
            onPressed: () => setState(() {
              _filter = 0;
              _search.clear();
            }),
            child: UText('Clear Filters',
                style: TextStyle(color: AppColors.primaryForestGreen)),
          ),
        ],
      ),
    );
  }
}
