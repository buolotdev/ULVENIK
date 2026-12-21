import 'package:flutter/material.dart';
import '../widgets/record_media.dart';
import '../data/sport_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/action_menu.dart';
import '../data/goals_store.dart';
import '../data/skill_library.dart';
import 'create_goal_screen.dart';
import 'goal_details_screen.dart';
import 'sport_session_screens.dart';
import '../l10n/app_strings.dart';
import 'skills_list_screen.dart' show coreSkillNames;

/// Sport Skills & Exercises for one sport: user-created only.
class SportItemsScreen extends StatefulWidget {
  final String dogName;
  final String sportId;
  const SportItemsScreen({super.key, required this.dogName, required this.sportId});

  @override
  State<SportItemsScreen> createState() => _SportItemsScreenState();
}

class _SportItemsScreenState extends State<SportItemsScreen> {
  final _search = TextEditingController();
  bool _archived = false;
  String _filter = 'All'; // All | Recent | Focus Areas
  int _sort = 1; // display order only; never changes records
  static const _sortLabels = ['Name (A–Z)', 'Most recently trained', 'Date added (newest first)'];
  String get dogName => widget.dogName;
  String get sportId => widget.sportId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Links an existing Core Training skill to this sport. It is one skill:
  /// nothing is duplicated in Training.
  Future<void> _linkCore(BuildContext context) async {
    final store = SportStore.instance;
    final have = store.items(dogName, sportId).followedBy(store.items(dogName, sportId, archived: true)).where((i) => i.linked).map((i) => i.name.toLowerCase()).toSet();
    final options = coreSkillNames().where((n) => !have.contains(n.toLowerCase())).toList();
    if (options.isEmpty) {
      AppSnackbar.show(context, message: 'Every Training skill is already linked to this sport.', type: SnackbarType.info);
      return;
    }
    // Kept outside the builder: a redraw must not reset the choice.
    final draft = <String>{};
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
                UText('Link Training skills',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final n in options)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.primaryForestGreen,
                    checkColor: AppColors.primaryTextOffWhite,
                    title: UText(n, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                    value: draft.contains(n),
                    onChanged: (v) => setSheet(() => v == true ? draft.add(n) : draft.remove(n)),
                  ),
                const SizedBox(height: 8),
                PrimaryButton(label: 'Link', onPressed: () => Navigator.pop(ctx, draft)),
              ]),
            ),
          ),
        );
      },
    );
    if (chosen == null || chosen.isEmpty) return;
    for (final n in chosen) {
      store.saveItem(dogName, SportItem(id: store.newId(), sportId: sportId, kind: SportItemKind.skill, name: n, linked: true));
    }
    if (context.mounted) AppSnackbar.show(context, message: 'Skills linked', type: SnackbarType.success);
  }

  void _showSort() => showModalBottomSheet<void>(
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
                  trailing: _sort == i ? Icon(Icons.check, color: AppColors.primaryForestGreen) : null,
                  onTap: () {
                    setState(() => _sort = i);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
          ),
        ),
      );

  void _add(BuildContext context, SportItemKind kind) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SportItemFormScreen(dogName: dogName, sportId: sportId, kind: kind)),
      );

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.items(dogName, sportId, archived: _archived);
        final q = _search.text.trim().toLowerCase();
        String parentName(SportItem i) => i.skillId == null ? '' : store.item(dogName, i.skillId!)?.name ?? '';
        List<SportItem> children(SportItem skill) =>
            store.items(dogName, sportId, kind: SportItemKind.exercise).where((e) => e.skillId == skill.id).toList();
        bool matches(SportItem i) =>
            q.isEmpty ||
            i.name.toLowerCase().contains(q) ||
            parentName(i).toLowerCase().contains(q) ||
            (i.kind == SportItemKind.skill && children(i).any((e) => e.name.toLowerCase().contains(q)));
        final sessions = store.sessions(dogName);
        DateTime? lastTrained(SportItem i) =>
            sessions.where((s) => s.entries.any((e) => e.itemIds.contains(i.id))).firstOrNull?.at;
        bool passes(SportItem i) {
          if (_archived || _filter == 'All') return true;
          if (_filter == 'Recent') return lastTrained(i) != null;
          return i.focus || (i.skillId != null && (store.item(dogName, i.skillId!)?.focus ?? false));
        }

        final order = {for (var n = 0; n < all.length; n++) all[n].id: n};
        List<SportItem> shown(SportItemKind kind) {
          final list = all.where((i) => i.kind == kind && matches(i) && passes(i)).toList();
          final never = DateTime(1900);
          list.sort((a, b) {
            final c = switch (_sort) {
              0 => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
              1 => (lastTrained(b) ?? never).compareTo(lastTrained(a) ?? never),
              _ => 0,
            };
            return c != 0 ? c : order[b.id]!.compareTo(order[a.id]!); // newest added first
          });
          return list;
        }

        final skills = shown(SportItemKind.skill);
        final exercises = shown(SportItemKind.exercise);

        String subtitle(SportItem i) {
          if (i.kind == SportItemKind.exercise) return parentName(i).isEmpty ? '' : 'Skill: ${parentName(i)}';
          final n = children(i).length;
          return [
            if (n > 0) '$n ${n == 1 ? 'exercise' : 'exercises'}',
            if (i.linked) 'Linked from Training',
          ].join(' · ');
        }

        Widget tile(SportItem i) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HealthCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SportItemDetailsScreen(dogName: dogName, itemId: i.id)),
                ),
                child: Row(children: [
                  UlvenikIcon(i.kind == SportItemKind.skill ? UlvenikIcons.skills : UlvenikIcons.exercises,
                      size: 22, color: AppColors.secondarySage),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(i.name,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                      if (subtitle(i).isNotEmpty)
                        UText(subtitle(i), style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5)),
                      if (i.description.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: UText(i.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        ),
                    ]),
                  ),
                  if (_archived)
                    TextButton(
                      onPressed: () {
                        store.setItemArchived(dogName, i.id, false);
                        AppSnackbar.show(context, message: '${i.kindLabel} restored', type: SnackbarType.success);
                      },
                      child: UText('Restore',
                          style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600)),
                    )
                  else
                    UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                ]),
              ),
            );

        Widget addButton(String label, SportItemKind kind) => Expanded(
              child: PrimaryButton(label: label, icon: UlvenikIcons.add, onPressed: () => _add(context, kind)),
            );

        return HealthScaffold(
          title: 'Skills & Exercises',
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction('Link a Training skill', Icons.link, () => _linkCore(context)),
              MenuAction('Sort Skills', Icons.sort, _showSort),
            ]),
          ],
          bottom: _archived
              ? null
              : Row(children: [
                  addButton('Add Skill', SportItemKind.skill),
                  const SizedBox(width: 10),
                  addButton('Add Exercise', SportItemKind.exercise),
                ]),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              ChoiceRow(
                options: const ['Active', 'Archived'],
                value: _archived ? 'Archived' : 'Active',
                onChanged: (v) => setState(() => _archived = v == 'Archived'),
              ),
              const SizedBox(height: 12),
              if (all.isNotEmpty) ...[
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Search skills and exercises...').copyWith(
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            tooltip: AppStrings.tr('Clear search'),
                            icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_archived) ...[
                  ChoiceRow(
                    options: const ['All', 'Recent', 'Focus Areas'],
                    value: _filter,
                    onChanged: (v) => setState(() => _filter = v),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
              if (all.isEmpty)
                EmptyState(
                  icon: Icons.layers_outlined,
                  svg: UlvenikIcons.skills,
                  title: _archived ? 'No Archived Skills or Exercises' : 'No Skills or Exercises Yet',
                  message: _archived
                      ? 'Skills and exercises you archive will appear here.'
                      : 'Add your first skill or exercise for this sport.',
                )
              else if (skills.isEmpty && exercises.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Column(children: [
                      UText(
                          q.isEmpty && !_archived && _filter == 'Recent'
                              ? 'No recently trained skills'
                              : q.isEmpty && !_archived && _filter == 'Focus Areas'
                                  ? 'No focus areas yet'
                                  : 'No matching skills or exercises.',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                      if (q.isEmpty && !_archived && _filter == 'Focus Areas')
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: UText('Open a skill and choose Add to Focus Areas from its menu.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        ),
                      TextButton(
                        onPressed: () => setState(() {
                          _filter = 'All';
                          _search.clear();
                        }),
                        child: UText('Clear Filters', style: TextStyle(color: AppColors.primaryForestGreen)),
                      ),
                    ]),
                  ),
                ),
              if (skills.isNotEmpty) ...[const SectionLabel('Skills'), for (final i in skills) tile(i)],
              if (exercises.isNotEmpty) ...[
                const SizedBox(height: 8),
                const SectionLabel('Exercises'),
                for (final i in exercises) tile(i),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Add / Edit a sport skill or exercise. Pops with the saved item's id.
class SportItemFormScreen extends StatefulWidget {
  final String dogName;
  final String sportId;
  final SportItemKind kind;
  final SportItem? item;
  final String? skillId; // preselected parent for a new exercise
  final String initialName;
  const SportItemFormScreen(
      {super.key,
      required this.dogName,
      required this.sportId,
      required this.kind,
      this.item,
      this.skillId,
      this.initialName = ''});

  @override
  State<SportItemFormScreen> createState() => _SportItemFormScreenState();
}

class _SportItemFormScreenState extends State<SportItemFormScreen> {
  late final _name = TextEditingController(text: widget.item?.name ?? widget.initialName);
  late final _desc = TextEditingController(text: widget.item?.description ?? '');
  late final _notes = TextEditingController(text: widget.item?.notes ?? '');
  late String? _skillId = widget.item?.skillId ?? widget.skillId;
  late String? _photo = widget.item?.photo;
  String? _error;
  bool _saving = false;

  String get _noun => widget.kind == SportItemKind.skill ? 'Skill' : 'Exercise';

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a ${_noun.toLowerCase()} name.');
      return;
    }
    _saving = true;
    final store = SportStore.instance;
    final i = widget.item ??
        SportItem(id: store.newId(), sportId: widget.sportId, kind: widget.kind, name: '');
    i
      ..name = _name.text.trim()
      ..description = _desc.text.trim()
      ..notes = _notes.text.trim()
      ..skillId = widget.kind == SportItemKind.exercise ? _skillId : null
      ..photo = _photo;
    store.saveItem(widget.dogName, i);
    AppSnackbar.show(context, message: '$_noun saved', type: SnackbarType.success);
    Navigator.pop(context, i.id);
  }

  Widget _input(TextEditingController c, String hint, {int lines = 1, String? error}) => TextField(
        controller: c,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        onChanged: (_) => _error == null ? null : setState(() => _error = null),
        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
        decoration: healthDecoration(hint, error: error),
      );

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    final sport = store.sport(widget.dogName, widget.sportId);
    final skills = store.items(widget.dogName, widget.sportId, kind: SportItemKind.skill);
    final image = SkillLibrary.image(_photo);
    return DiscardGuard(
      dirty: () =>
          !_saving &&
          (_name.text != (widget.item?.name ?? widget.initialName) ||
              _desc.text != (widget.item?.description ?? '') ||
              _notes.text != (widget.item?.notes ?? '') ||
              _photo != widget.item?.photo),
      child: HealthScaffold(
      title: widget.item == null ? 'Add $_noun' : 'Edit $_noun',
      bottom: PrimaryButton(label: 'Save $_noun', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const FieldLabel('Sport', required: true),
          HealthCard(
            child: UText(sport?.name ?? 'Sport',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15)),
          ),
          const FieldLabel('Cover Photo'),
          if (image != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image(image: image, height: 150, width: double.infinity, fit: BoxFit.cover),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                final p = await SkillLibrary.pickPhoto(context);
                if (p != null && mounted) setState(() => _photo = p);
              },
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: UText(image == null ? 'Add Photo' : 'Change Photo'),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44)),
            ),
          ),
          FieldLabel('$_noun Name', required: true),
          _input(_name, 'Enter ${_noun.toLowerCase()} name', error: _error),
          if (widget.kind == SportItemKind.exercise && skills.isNotEmpty) ...[
            const FieldLabel('Linked Skill'),
            ChoiceRow(
              options: ['None', for (final k in skills) k.name],
              value: skills.where((k) => k.id == _skillId).map((k) => k.name).firstOrNull ?? 'None',
              onChanged: (n) => setState(() => _skillId = skills.where((k) => k.name == n).map((k) => k.id).firstOrNull),
            ),
          ],
          const FieldLabel('Description'),
          _input(_desc, 'Describe this ${_noun.toLowerCase()}...', lines: 3),
          const FieldLabel('Notes'),
          _input(_notes, 'Add notes...', lines: 3),
        ],
      ),
    ),
    );
  }
}

/// Skill / Exercise details for a sport item. ⋮ Edit / Archive / Delete.
class SportItemDetailsScreen extends StatelessWidget {
  final String dogName;
  final String itemId;
  const SportItemDetailsScreen({super.key, required this.dogName, required this.itemId});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, GoalsStore.instance]),
      builder: (context, _) {
        final i = store.item(dogName, itemId);
        if (i == null || i.deleted) return const HealthScaffold(title: 'Details', body: SizedBox.shrink());
        final sessions = store.sessions(dogName).where((s) => s.entries.any((e) => e.itemIds.contains(i.id))).toList();
        final parent = i.skillId == null ? null : store.item(dogName, i.skillId!);
        final exercises = store
            .items(dogName, i.sportId, kind: SportItemKind.exercise)
            .where((e) => e.skillId == i.id)
            .toList();
        final goals = GoalsStore.instance.goalsFor(dogName).where((g) => g.linkedRecords.contains(i.name)).toList();
        final image = SkillLibrary.image(i.photo) ?? SkillLibrary.image(parent?.photo);
        final media = {for (final s in sessions) ...s.media}.toList();
        final grey = TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5, height: 1.45);
        final body = TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, height: 1.45);

        void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

        Widget link(String title, String subtitle, VoidCallback onTap) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HealthCard(
                onTap: onTap,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(title,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                      if (subtitle.isNotEmpty) UText(subtitle, style: grey),
                    ]),
                  ),
                  UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                ]),
              ),
            );

        Widget outlined(String label, VoidCallback onTap) => Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onTap,
                icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
                label: UText(label),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryTextOffWhite,
                    side: BorderSide(color: AppColors.cardBorder),
                    minimumSize: const Size(0, 44)),
              ),
            );

        /// What was recorded for this item in one session.
        String performance(SportSession s) => [
              for (final e in s.entries.where((e) => e.itemIds.contains(i.id))) ...[
                if (e.reps[i.id] != null) '${e.reps[i.id]} ${e.reps[i.id] == 1 ? 'rep' : 'reps'}',
                if ((e.results[i.id] ?? '').isNotEmpty) e.results[i.id]!,
              ],
            ].join(' · ');

        return HealthScaffold(
          title: '${i.kindLabel} Details',
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction(
                  'Edit ${i.kindLabel}',
                  Icons.edit_outlined,
                  () => open(SportItemFormScreen(dogName: dogName, sportId: i.sportId, kind: i.kind, item: i))),
              if (i.kind == SportItemKind.skill)
                MenuAction(i.focus ? 'Remove from Focus Areas' : 'Add to Focus Areas', Icons.star_outline,
                    () => store.setItemFocus(i, !i.focus)),
              MenuAction('Archive ${i.kindLabel}', archiveIcon, () {
                store.setItemArchived(dogName, i.id, true);
                AppSnackbar.show(context, message: '${i.kindLabel} archived', type: SnackbarType.success);
                Navigator.pop(context);
              }),
              MenuAction('Delete ${i.kindLabel}', Icons.delete_outline, () async {
                final noun = i.kindLabel.toLowerCase();
                final ok = await confirmDelete(context,
                    title: 'Delete ${i.kindLabel}?',
                    message: 'Will be deleted: this $noun with its description, notes and cover photo.\n\n'
                        'Will be kept: past sport sessions and their results and media, goals'
                        '${i.kind == SportItemKind.skill ? ', and its exercises' : ''}.\n\n'
                        'This action cannot be undone.');
                if (!ok || !context.mounted) return;
                store.deleteItem(dogName, i.id);
                Navigator.pop(context);
              }, destructive: true),
            ]),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: image != null
                    ? Image(image: image, height: 170, width: double.infinity, fit: BoxFit.cover)
                    : Container(
                        height: 120,
                        color: AppColors.cardsCarbon,
                        alignment: Alignment.center,
                        child: UlvenikIcon(
                            i.kind == SportItemKind.skill ? UlvenikIcons.skills : UlvenikIcons.exercises,
                            size: 40,
                            color: AppColors.secondarySage),
                      ),
              ),
              const SizedBox(height: 14),
              UText(i.name,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 26, fontWeight: FontWeight.w700)),
              UText(store.sport(dogName, i.sportId)?.name ?? '',
                  style: TextStyle(color: AppColors.secondarySage, fontSize: 13)),
              if (i.description.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                UText(i.description, style: grey),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Record Sport Session',
                icon: UlvenikIcons.recordSession,
                onPressed: () => open(SportRecordSessionScreen(dogName: dogName, sportId: i.sportId, itemId: i.id)),
              ),
              const SizedBox(height: 22),
              if (i.kind == SportItemKind.exercise) ...[
                const SectionLabel('Linked Skill'),
                if (parent != null && !parent.deleted)
                  link(parent.name, '', () => open(SportItemDetailsScreen(dogName: dogName, itemId: parent.id)))
                else
                  UText('No skill linked. Use Edit to link one.', style: grey),
              ] else ...[
                const SectionLabel('Exercises'),
                for (final e in exercises)
                  link(e.name, e.description, () => open(SportItemDetailsScreen(dogName: dogName, itemId: e.id))),
                outlined(
                    'Add Exercise',
                    () => open(SportItemFormScreen(
                        dogName: dogName, sportId: i.sportId, kind: SportItemKind.exercise, skillId: i.id))),
              ],
              const SizedBox(height: 22),
              const SectionLabel('Goals'),
              for (final g in goals)
                link(g.title, '', () => open(GoalDetailsScreen.fromGoal(g))),
              if (goals.isEmpty) ...[
                UText('No goal set', style: grey),
                const SizedBox(height: 8),
              ],
              outlined(
                  'Add Goal',
                  () => open(CreateGoalScreen(
                      initialDogName: dogName, initialCategory: 'Sport', initialLinked: [i.name]))),
              if (i.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 22),
                const SectionLabel('Notes'),
                UText(i.notes, style: body),
              ],
              if (media.isNotEmpty) ...[
                const SizedBox(height: 22),
                const SectionLabel('Media'),
                RecordMedia(dog: dogName, names: media),
              ],
              const SizedBox(height: 22),
              const SectionLabel('Recent Sessions'),
              if (sessions.isEmpty)
                const EmptyState(
                  icon: Icons.history,
                  title: 'No Sessions Recorded Yet',
                  message: 'Record your first session to start tracking this.',
                )
              else
                for (final s in sessions)
                  link(s.name, [fmtDate(s.at), if (performance(s).isNotEmpty) performance(s)].join(' · '),
                      () => open(SportSessionDetailsScreen(dogName: dogName, sessionId: s.id))),
            ],
          ),
        );
      },
    );
  }
}
