import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../data/media_store.dart';
import '../data/timeline_store.dart';
import '../services/plan.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import '../widgets/ulvenik_icon.dart';
import 'timeline_common.dart';
import '../l10n/app_strings.dart';

/// One row in the overview: either a built-in rule or a saved definition.
class _Def {
  final String key; // 'b:<name>' or 'c:<id>'
  final String name;
  final String group;
  final String rule;
  final bool Function(TimelineEvent e) test;
  final SmartCollection? custom;
  final bool pinned;
  _Def(this.key, this.name, this.group, this.rule, this.test, {this.custom, this.pinned = false});
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

List<_Def> _definitions(TimelineStore st) {
  final now = DateTime.now();
  final today = _day(now);
  final weekStart = today.subtract(Duration(days: today.weekday - 1));
  bool hasMedia(TimelineEvent e, bool Function(MediaItem i) f) =>
      e.linkKey.isNotEmpty &&
      MediaStore.instance.items(e.dog).any((i) => i.links.any((l) => l.key == e.linkKey) && f(i));

  _Def b(String name, String group, String rule, bool Function(TimelineEvent) t) =>
      _Def('b:$name', name, group, rule, t, pinned: st.isBuiltInPinned('b:$name'));

  return [
    for (final c in st.collections())
      _Def('c:${c.id}', c.name, 'My Collections', c.rule, (e) => st.matches(c, e), custom: c, pinned: c.pinned),
    b('This Week', 'By Date', 'Records dated this week', (e) => !e.at.isBefore(weekStart) && e.at.isBefore(weekStart.add(const Duration(days: 7)))),
    b('This Month', 'By Date', 'Records dated this month and year', (e) => e.at.year == now.year && e.at.month == now.month),
    b('Last Month', 'By Date', 'Records dated last month', (e) {
      final lm = DateTime(now.year, now.month - 1);
      return e.at.year == lm.year && e.at.month == lm.month;
    }),
    b('This Year', 'By Date', 'Records dated this year', (e) => e.at.year == now.year),
    b('Events with Photos', 'With Attachments', 'Records with at least one photo', (e) => hasMedia(e, (i) => i.type == MediaType.photo)),
    b('Events with Videos', 'With Attachments', 'Records with at least one video', (e) => hasMedia(e, (i) => i.type == MediaType.video)),
    b('Events with Documents', 'With Attachments', 'Records with at least one document', (e) => hasMedia(e, (i) => i.type == MediaType.document)),
    b('Training Records', 'By Record Type', 'Training sessions', (e) => e.category == 'Training'),
    b('S&C Records', 'By Record Type', 'S&C sessions', (e) => e.category == 'S&C'),
    if (Plan.sport)
      b('Sport Records', 'By Record Type', 'Sport sessions and competitions', (e) => e.category == 'Sport'),
    b('Milestones', 'By Record Type', 'Manual milestones', (e) => e.category == 'Milestones'),
    b('Health Records', 'Health', 'All Health records', (e) => e.category == 'Health'),
    b('Weight Records', 'Health', 'Saved weights', (e) => e.typeLabel == 'Weight'),
    b('Vet Visit Records', 'Health', 'Saved vet visit records', (e) => e.typeLabel == 'Vet Visit'),
  ];
}

const _groups = ['My Collections', 'By Date', 'With Attachments', 'By Record Type', 'Health'];

/// Smart Collections: reusable filters that return Timeline records. These are
/// not Media Library collections and never copy or move anything.
class TimelineSmartCollectionsScreen extends StatefulWidget {
  final String initialDog;
  const TimelineSmartCollectionsScreen({super.key, this.initialDog = kAllDogs});

  @override
  State<TimelineSmartCollectionsScreen> createState() => _TimelineSmartCollectionsScreenState();
}

class _TimelineSmartCollectionsScreenState extends State<TimelineSmartCollectionsScreen> {
  final _store = TimelineStore.instance;
  final _search = TextEditingController();
  late String _dog = widget.initialDog;
  String _sort = 'Grouped';
  String _type = 'All Collections';

  @override
  void initState() {
    super.initState();
    _store.addListener(_r);
    _search.addListener(_r);
  }

  @override
  void dispose() {
    _store.removeListener(_r);
    _search.dispose();
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  void _open(_Def d) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SmartCollectionDetailScreen(defKey: d.key, dog: _dog)),
      );

  Future<void> _pick(String title, List<String> options, String current, ValueChanged<String> set) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            for (final o in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: UText(o, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                trailing: o == current ? const Icon(Icons.check, color: Color(0xFF6FBF8E)) : null,
                onTap: () => Navigator.pop(ctx, o),
              ),
          ]),
        ),
      ),
    );
    if (v != null) setState(() => set(v));
  }

  @override
  Widget build(BuildContext context) {
    final events = _store.events(dog: dogScope(_dog));
    final defs = _definitions(_store);
    int count(_Def d) => events.where(d.test).length;
    final q = _search.text.trim().toLowerCase();
    var list = defs.where((d) {
      if (q.isNotEmpty && !d.name.toLowerCase().contains(q)) return false;
      return switch (_type) {
        'All Collections' => true,
        'My Collections' => d.group == 'My Collections',
        'By Date' => d.group == 'By Date',
        'With Attachments' => d.group == 'With Attachments',
        'Training' => d.name == 'Training Records',
        'S&C' => d.name == 'S&C Records',
        'Health' => d.group == 'Health',
        _ => true,
      };
    }).toList();
    final counts = {for (final d in list) d.key: count(d)};
    final grouped = _sort == 'Grouped';
    if (_sort == 'Most Events') {
      list.sort((a, b) {
        final c = counts[b.key]!.compareTo(counts[a.key]!);
        return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else if (_sort == 'Pinned First') {
      list.sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else if (_sort == 'A–Z') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (_sort == 'Z–A') {
      list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }
    final noHistory = _store.events(dog: dogScope(_dog)).isEmpty && _store.collections().isEmpty;

    Widget row(_Def d) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: HealthCard(
            onTap: () => _open(d),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(d.group == 'My Collections' ? Icons.folder_special_outlined : Icons.filter_list, size: 20, color: AppColors.secondarySage),
              const SizedBox(width: 12),
              Expanded(
                child: Row(children: [
                  Flexible(
                    child: UText(d.name, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15)),
                  ),
                  if (d.pinned)
                    Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.push_pin_outlined, size: 15, color: AppColors.primaryForestGreen)),
                ]),
              ),
              UText('${counts[d.key]}', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
              const SizedBox(width: 6),
              UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
            ]),
          ),
        );

    return HealthScaffold(
      title: 'Smart Collections',
      nav: true,
      navTab: UlvenikNavTab.timeline,
      actions: [
        IconButton(
          tooltip: AppStrings.tr('More'),
          icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            backgroundColor: AppColors.cardsCarbon,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
            builder: (ctx) => SafeArea(
              child: ListTile(
                title: UText('Archived Collections', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchivedCollectionsScreen()));
                },
              ),
            ),
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          TimelineDogHeader(
            dog: _dog,
            onSwitch: () async {
              final d = await showDogSheet(context, _dog);
              if (d != null) setState(() => _dog = d);
            },
          ),
          const SizedBox(height: 6),
          UText('Find groups of records using saved filters.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
          const SizedBox(height: 12),
          if (noHistory)
            EmptyState(
              icon: Icons.folder_outlined,
              title: 'No Records to Group Yet',
              message:
                  'Collections help you find groups of Timeline records. Add your dog’s first record, or create a collection to automatically include future matches.',
              actionLabel: 'Create Collection',
              onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateCollectionScreen(dog: _dog))),
            )
          else ...[
            searchField(_search, 'Search collections...'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick('Sort Collections', const ['Grouped', 'Most Events', 'Pinned First', 'A–Z', 'Z–A'], _sort, (v) => _sort = v),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTextOffWhite,
                      side: BorderSide(color: AppColors.cardBorder),
                      backgroundColor: AppColors.cardsCarbon,
                      minimumSize: const Size(0, 44)),
                  child: UText(_sort, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick('Collection Type',
                      const ['All Collections', 'My Collections', 'By Date', 'With Attachments', 'Training', 'S&C', 'Health'], _type, (v) => _type = v),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTextOffWhite,
                      side: BorderSide(color: AppColors.cardBorder),
                      backgroundColor: AppColors.cardsCarbon,
                      minimumSize: const Size(0, 44)),
                  child: UText(_type, overflow: TextOverflow.ellipsis),
                ),
              ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateCollectionScreen(dog: _dog))),
                icon: UlvenikIcon(UlvenikIcons.add, size: 16, color: AppColors.primaryForestGreen),
                label: UText('Create Collection', style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600)),
              ),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(children: [
                  UText('No Matching Collections',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                  UText('Try another search or collection type.',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                  TextButton(
                    onPressed: () {
                      _search.clear();
                      setState(() => _type = 'All Collections');
                    },
                    child: UText('Clear Search and Filters', style: TextStyle(color: AppColors.primaryForestGreen)),
                  ),
                ]),
              )
            else if (grouped) ...[
              for (final g in _groups)
                if (list.any((d) => d.group == g)) ...[
                  SectionLabel(g),
                  for (final d in list.where((d) => d.group == g)) row(d),
                ],
            ] else ...[
              for (final d in list) row(d),
            ],
            if (grouped && !defs.any((d) => d.group == 'My Collections') && _type == 'All Collections' && q.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: UText('No Custom Collections Yet. Create one to group records your own way.',
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
              ),
          ],
        ],
      ),
    );
  }
}

/// A collection's rule and the records that match it, newest first.
class SmartCollectionDetailScreen extends StatelessWidget {
  final String defKey;
  final String dog;
  const SmartCollectionDetailScreen({super.key, required this.defKey, required this.dog});

  @override
  Widget build(BuildContext context) {
    final st = TimelineStore.instance;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final d = _definitions(st).where((x) => x.key == defKey).firstOrNull;
        if (d == null) {
          return const HealthScaffold(title: 'Collection', body: Center(child: UText('This collection is no longer available.')));
        }
        final matches = st.events(dog: dogScope(dog)).where(d.test).toList()..sort((a, b) => b.at.compareTo(a.at));
        return HealthScaffold(
          title: d.name,
          nav: true,
          navTab: UlvenikNavTab.timeline,
          actions: [
            IconButton(
              tooltip: AppStrings.tr('More'),
              icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.cardsCarbon,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                      title: UText(d.pinned ? 'Unpin Collection' : 'Pin Collection', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (d.custom != null) {
                          d.custom!.pinned = !d.custom!.pinned;
                          st.saveCollection(d.custom!);
                        } else {
                          st.toggleBuiltInPin(d.key);
                        }
                      },
                    ),
                    if (d.custom != null) ...[
                      ListTile(
                        title: UText('Edit Collection', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => CreateCollectionScreen(dog: d.custom!.dog, existing: d.custom)),
                          );
                        },
                      ),
                      ListTile(
                        title: UText('Duplicate Collection', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                        onTap: () {
                          Navigator.pop(ctx);
                          final src = d.custom!;
                          st.saveCollection(SmartCollection(
                            id: st.newId(),
                            name: '${src.name} (Copy)',
                            dog: src.dog,
                            type: src.type,
                            mediaOnly: src.mediaOnly,
                            favouritesOnly: src.favouritesOnly,
                            keyword: src.keyword,
                            minMinutes: src.minMinutes,
                          ));
                          AppSnackbar.show(context, message: 'Collection duplicated', type: SnackbarType.success);
                        },
                      ),
                      ListTile(
                        title: UText('Archive Collection', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                        onTap: () {
                          Navigator.pop(ctx);
                          d.custom!
                            ..archived = true
                            ..pinned = false;
                          st.saveCollection(d.custom!);
                          Navigator.pop(context);
                        },
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              HealthCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText('${matches.length} matching ${matches.length == 1 ? 'record' : 'records'}',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  UText(d.rule, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                  UText(dog == kAllDogs ? 'All Dogs' : dog, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                ]),
              ),
              const SectionLabel('Matching Records'),
              if (matches.isEmpty)
                UText('No Matching Records', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
              for (final e in matches) TimelineEventCard(event: e, showDog: dog == kAllDogs, onTap: () => openEvent(context, e)),
            ],
          ),
        );
      },
    );
  }
}

class CreateCollectionScreen extends StatefulWidget {
  final String dog;
  final SmartCollection? existing;
  const CreateCollectionScreen({super.key, required this.dog, this.existing});

  @override
  State<CreateCollectionScreen> createState() => _CreateCollectionScreenState();
}

class _CreateCollectionScreenState extends State<CreateCollectionScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _min = TextEditingController(text: widget.existing?.minMinutes?.toString() ?? '');
  late final _keyword = TextEditingController(text: widget.existing?.keyword ?? '');
  late String _type = widget.existing?.type ?? 'All Record Types';
  late bool _media = widget.existing?.mediaOnly ?? false;
  late bool _favOnly = widget.existing?.favouritesOnly ?? false;
  String? _nameError;
  late String _dog = widget.existing?.dog ?? widget.dog;
  String? _minError;

  @override
  void dispose() {
    _name.dispose();
    _min.dispose();
    _keyword.dispose();
    super.dispose();
  }

  bool get _durationOk => _type == 'Training' || _type == 'S&C';

  SmartCollection _draft() => SmartCollection(
        id: widget.existing?.id ?? 'draft',
        name: _name.text.trim(),
        dog: _dog,
        type: _type,
        mediaOnly: _media,
        favouritesOnly: _favOnly,
        keyword: _keyword.text.trim(),
        minMinutes: _durationOk ? int.tryParse(_min.text.trim()) : null,
      );

  @override
  Widget build(BuildContext context) {
    final st = TimelineStore.instance;
    final d = _draft();
    final count = st.events(dog: dogScope(_dog)).where((e) => st.matches(d, e)).length;
    return HealthScaffold(
      title: widget.existing == null ? 'Create Collection' : 'Edit Collection',
      bottom: Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryTextOffWhite,
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const UText('Cancel'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PrimaryButton(
            label: widget.existing == null ? 'Create Collection' : 'Save Changes',
            onPressed: () {
              final mins = _min.text.trim();
              setState(() {
                _nameError = _name.text.trim().isEmpty ? 'Enter a collection name.' : null;
                _minError = _durationOk && mins.isNotEmpty && (int.tryParse(mins) == null || int.parse(mins) <= 0)
                    ? 'Enter a positive whole number of minutes.'
                    : null;
              });
              if (_nameError != null || _minError != null) return;
              final c = SmartCollection(
                id: widget.existing?.id ?? st.newId(),
                name: _name.text.trim(),
                dog: _dog,
                type: _type,
                mediaOnly: _media,
                favouritesOnly: _favOnly,
                keyword: _keyword.text.trim(),
                minMinutes: _durationOk ? int.tryParse(mins) : null,
                pinned: widget.existing?.pinned ?? false,
                archived: widget.existing?.archived ?? false,
              );
              st.saveCollection(c);
              AppSnackbar.show(
                context,
                message: widget.existing == null ? 'Collection created' : 'Collection updated',
                type: SnackbarType.success,
              );
              Navigator.pop(context);
            },
          ),
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          UText('Save filters to group matching Timeline records automatically.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5, height: 1.4)),
          const FieldLabel('Dog'),
          HealthCard(
            onTap: () async {
              final picked = await showDogSheet(context, _dog);
              if (picked != null) setState(() => _dog = picked);
            },
            child: Row(children: [
              Expanded(child: UText(_dog == kAllDogs ? 'All Dogs' : _dog, style: TextStyle(color: AppColors.primaryTextOffWhite))),
              Icon(Icons.keyboard_arrow_down, color: AppColors.secondaryTextStoneGrey),
            ]),
          ),
          const FieldLabel('Collection name', required: true),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() => _nameError = null),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('e.g. Training with Videos', error: _nameError),
          ),
          const FieldLabel('Record type'),
          ChoiceRow(
            options: ['All Record Types', ...kTimelineCategories],
            value: _type,
            onChanged: (v) => setState(() {
              _type = v;
              if (!(_type == 'Training' || _type == 'S&C')) _min.clear();
            }),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppColors.primaryForestGreen,
            title: UText('With photos or videos', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            subtitle: UText('Only include records with at least one photo or video.',
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            value: _media,
            onChanged: (v) => setState(() => _media = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppColors.primaryForestGreen,
            title: UText('Favourites only', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            subtitle: UText('Only include starred Timeline records.',
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            value: _favOnly,
            onChanged: (v) => setState(() => _favOnly = v),
          ),
          const FieldLabel('Keyword (optional)'),
          TextField(
            controller: _keyword,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Filter by title or notes'),
          ),
          if (_durationOk) ...[
            const FieldLabel('Minimum session duration'),
            TextField(
              controller: _min,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => _minError = null),
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Minutes', error: _minError),
            ),
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: UText('Leave blank for any duration.', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ),
          ],
          const SizedBox(height: 18),
          HealthCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(d.rule, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
              const SizedBox(height: 4),
              UText('$count matching ${count == 1 ? 'record' : 'records'} now',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
            ]),
          ),
        ],
      ),
    );
  }
}

class ArchivedCollectionsScreen extends StatelessWidget {
  const ArchivedCollectionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = TimelineStore.instance;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final list = st.collections(archived: true);
        return HealthScaffold(
          title: 'Archived Collections',
          nav: true,
          navTab: UlvenikNavTab.timeline,
          body: list.isEmpty
              ? Center(
                  child: EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No Archived Collections Yet',
                    message: 'Custom collections you archive will appear here. Your original records and attachments stay unchanged.',
                    actionLabel: 'Back to Collections',
                    onAction: () => Navigator.pop(context),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: HealthCard(
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                UText(c.name, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                                UText(c.rule, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                              ]),
                            ),
                            TextButton(
                              onPressed: () {
                                c.archived = false; // restored unpinned, same definition
                                st.saveCollection(c);
                              },
                              child: UText('Restore',
                                  style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600, fontSize: 13)),
                            ),
                            IconButton(
                              tooltip: AppStrings.tr('Delete Collection'),
                              icon: Icon(Icons.delete_outline, color: AppColors.destructiveText, size: 20),
                              onPressed: () async {
                                final ok = await confirmDelete(
                                  context,
                                  title: 'Delete collection?',
                                  message: 'This permanently deletes the saved filter. Your Timeline records remain untouched.',
                                );
                                if (!ok) return;
                                st.deleteCollection(c.id);
                              },
                            ),
                          ]),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

/// Activity Map: shows user-saved locations with real GPS or entered
/// coordinates (no preloaded/fictitious locations).
class TimelineActivityMapScreen extends StatefulWidget {
  final String initialDog;
  const TimelineActivityMapScreen({super.key, this.initialDog = kAllDogs});

  @override
  State<TimelineActivityMapScreen> createState() => _TimelineActivityMapScreenState();
}

class _TimelineActivityMapScreenState extends State<TimelineActivityMapScreen> {
  final _store = TimelineStore.instance;
  late String _dog = widget.initialDog;
  String? _selectedId;

  Future<void> _addOrEditLocation([SavedLocation? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final latCtrl = TextEditingController(text: existing?.lat.toStringAsFixed(5) ?? '');
    final lngCtrl = TextEditingController(text: existing?.lng.toStringAsFixed(5) ?? '');
    String? error;
    bool locating = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 16),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText(existing == null ? 'Add Location' : 'Edit Location',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                const FieldLabel('Location Name', required: true),
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Enter location name'),
                ),
                const FieldLabel('Address / Postcode (optional)'),
                TextField(
                  controller: addrCtrl,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Enter address or postcode'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: locating
                      ? null
                      : () async {
                          setSheet(() {
                            locating = true;
                            error = null;
                          });
                          try {
                            var perm = await Geolocator.checkPermission();
                            if (perm == LocationPermission.denied) {
                              perm = await Geolocator.requestPermission();
                            }
                            if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
                              setSheet(() => error = 'Location permission denied. Enter coordinates manually.');
                            } else {
                              final pos = await Geolocator.getCurrentPosition();
                              latCtrl.text = pos.latitude.toStringAsFixed(5);
                              lngCtrl.text = pos.longitude.toStringAsFixed(5);
                            }
                          } catch (_) {
                            setSheet(() => error = 'Could not read GPS location. Enter coordinates manually.');
                          } finally {
                            setSheet(() => locating = false);
                          }
                        },
                  icon: Icon(Icons.my_location, size: 18, color: AppColors.primaryForestGreen),
                  label: UText(locating ? 'Locating...' : 'Use Current GPS Location',
                      style: TextStyle(color: AppColors.primaryForestGreen)),
                  style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.primaryForestGreen), minimumSize: const Size(double.infinity, 44)),
                ),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FieldLabel('Latitude', required: true),
                      TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                        decoration: healthDecoration('51.5074'),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FieldLabel('Longitude', required: true),
                      TextField(
                        controller: lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                        decoration: healthDecoration('-0.1278'),
                      ),
                    ]),
                  ),
                ]),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: UText(error!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
                  ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: existing == null ? 'Save Location' : 'Save Changes',
                  onPressed: () {
                    final n = nameCtrl.text.trim();
                    final lat = double.tryParse(latCtrl.text.trim());
                    final lng = double.tryParse(lngCtrl.text.trim());
                    if (n.isEmpty || lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
                      setSheet(() => error = 'Enter a name and valid latitude/longitude.');
                      return;
                    }
                    _store.saveLocation(SavedLocation(
                      id: existing?.id ?? _store.newId(),
                      dog: existing?.dog ?? _dog,
                      name: n,
                      address: addrCtrl.text.trim(),
                      lat: lat,
                      lng: lng,
                    ));
                    Navigator.pop(ctx);
                  },
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final locs = _store.locations(dog: _dog);
        return HealthScaffold(
          title: 'Activity Map',
          nav: true,
          navTab: UlvenikNavTab.timeline,
          actions: [
            IconButton(
              tooltip: AppStrings.tr('Add Location'),
              icon: UlvenikIcon(UlvenikIcons.add, color: AppColors.primaryTextOffWhite),
              onPressed: () => _addOrEditLocation(),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              TimelineDogHeader(
                dog: _dog,
                onSwitch: () async {
                  final d = await showDogSheet(context, _dog);
                  if (d != null) setState(() => _dog = d);
                },
              ),
              const SizedBox(height: 12),
              if (locs.isEmpty)
                EmptyState(
                  icon: Icons.map_outlined,
                  title: 'No Recorded Locations',
                  message: 'Add a custom location with GPS or coordinates to pin your dog’s training spots.',
                  actionLabel: 'Add Location',
                  onAction: () => _addOrEditLocation(),
                )
              else ...[
                Container(
                  height: 190,
                  decoration: BoxDecoration(
                    color: AppColors.cardsCarbon,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: LayoutBuilder(builder: (context, box) {
                      final lats = locs.map((l) => l.lat);
                      final lngs = locs.map((l) => l.lng);
                      final minLat = lats.reduce(math.min);
                      final maxLat = lats.reduce(math.max);
                      final minLng = lngs.reduce(math.min);
                      final maxLng = lngs.reduce(math.max);
                      final dLat = math.max(maxLat - minLat, 0.01);
                      final dLng = math.max(maxLng - minLng, 0.01);
                      return Stack(children: [
                        CustomPaint(size: Size(box.maxWidth, box.maxHeight), painter: _MapGridPainter()),
                        for (final loc in locs)
                          Positioned(
                            left: 24 + ((loc.lng - minLng) / dLng) * (box.maxWidth - 64),
                            top: 20 + (1 - (loc.lat - minLat) / dLat) * (box.maxHeight - 56),
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedId = loc.id),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Icon(
                                  Icons.location_on,
                                  size: _selectedId == loc.id ? 32 : 26,
                                  color: _selectedId == loc.id ? AppColors.accentMint : AppColors.primaryForestGreen,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.backgroundObsidian.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: UText(loc.name, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 10.5)),
                                ),
                              ]),
                            ),
                          ),
                      ]);
                    }),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionLabel('Saved Locations'),
                for (final loc in locs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: HealthCard(
                      onTap: () => _addOrEditLocation(loc),
                      child: Row(children: [
                        Icon(Icons.location_on_outlined, color: AppColors.primaryForestGreen, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            UText(loc.name, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                            if (loc.address.isNotEmpty)
                              UText(loc.address, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                            UText('${loc.lat.toStringAsFixed(4)}, ${loc.lng.toStringAsFixed(4)}',
                                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                          ]),
                        ),
                        IconButton(
                          tooltip: AppStrings.tr('Delete'),
                          icon: Icon(Icons.delete_outline, color: AppColors.destructiveText, size: 20),
                          onPressed: () => _store.deleteLocation(loc.id),
                        ),
                      ]),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.cardBorder.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
