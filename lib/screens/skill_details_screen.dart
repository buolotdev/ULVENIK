import 'package:flutter/material.dart';
import '../data/goals_store.dart';
import '../data/media_store.dart';
import '../data/skill_library.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/skill_parts.dart';
import '../widgets/ulvenik_icon.dart';
import '../l10n/app_strings.dart';
import 'add_exercise_screen.dart';
import 'cover_photo_editor_screen.dart';
import 'edit_skill_screen.dart';
import 'exercise_details_screen.dart';
import 'media_viewer_screen.dart';
import 'training_screen.dart';
import 'training_session_screen.dart';

class SkillDetailsScreen extends StatefulWidget {
  final String skillName;
  final String dogName;

  const SkillDetailsScreen({super.key, required this.skillName, this.dogName = ''});

  @override
  State<SkillDetailsScreen> createState() => _SkillDetailsScreenState();
}

class _SkillDetailsScreenState extends State<SkillDetailsScreen> {
  late String _name = widget.skillName;
  String get _dog => widget.dogName;
  String get _key => SkillLibrary.skillKey(_name, _dog);

  late final Listenable _data = Listenable.merge([
    TrainingSessionStore.skillCatalogNotifier,
    TrainingSessionStore.sessionsNotifier,
    GoalsStore.instance,
    MediaStore.instance,
  ]);

  void _push(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  String _date(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  Future<void> _edit() async {
    final name = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => EditSkillScreen(skillName: _name, dogName: _dog)),
    );
    if (name != null && mounted) setState(() => _name = name);
  }

  Future<void> _editNotes() async {
    final key = _key;
    var text = SkillLibrary.info(key).notes;
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          sectionTitle('Skill notes'),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: text,
            onChanged: (t) => text = t,
            minLines: 3,
            maxLines: 8,
            style: TextStyle(color: AppColors.primaryTextOffWhite),
            decoration: InputDecoration(hintText: AppStrings.tr('Add notes...')),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: const UText('Save'),
          ),
        ]),
      ),
    );
    if (v != null) SkillLibrary.update(key, notes: v);
  }

  Future<void> _changePhoto() async {
    final p = await SkillLibrary.pickPhoto(context);
    if (p != null) SkillLibrary.update(_key, photo: p);
  }

  Future<void> _editCover() async {
    final image = SkillLibrary.skillImage(_name, _dog);
    if (image == null) return _changePhoto();
    final info = SkillLibrary.info(_key);
    final before = info.photo;
    var picked = before;
    final r = await Navigator.push<CoverCrop>(
      context,
      MaterialPageRoute(
        builder: (_) => CoverPhotoEditorScreen(
          image: image,
          dogName: _name,
          initial: CoverCrop(scale: info.coverScale, dx: info.coverDx, dy: info.coverDy),
          onChangePhoto: (ctx) async {
            final p = await SkillLibrary.pickPhoto(ctx);
            if (p != null) picked = p;
            return SkillLibrary.image(p);
          },
        ),
      ),
    );
    if (r == null) return;
    SkillLibrary.update(_key, photo: picked == before ? null : picked);
    SkillLibrary.update(_key, coverScale: r.scale, coverDx: r.dx, coverDy: r.dy);
  }

  Future<void> _archive(bool archive) async {
    if (archive &&
        !await confirmSkillAction(context,
            title: 'Archive Skill?',
            message:
                'Archiving this skill will hide it and its linked exercises from your active training lists. Your training history and progress will be retained, and you can restore the skill at any time.',
            action: 'Archive Skill')) {
      return;
    }
    SkillLibrary.update(_key, archived: archive);
    if (!mounted) return;
    AppSnackbar.show(context, message: archive ? 'Skill archived' : 'Skill restored', type: SnackbarType.success);
    if (archive) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmSkillAction(context,
        title: 'Delete Skill?',
        message:
            'This skill and all its linked exercises will be permanently deleted and cannot be restored. Previous training sessions and historical progress will be retained.',
        action: 'Delete Skill',
        destructive: true,
        deleted: 'The skill and its linked exercises, with their descriptions, notes and cover photos',
        retained: 'Past session records, their media, goals and historical statistics');
    if (!ok || !mounted) return;
    final name = _name;
    Navigator.pop(context);
    AppSnackbar.show(context, message: 'Skill deleted', type: SnackbarType.success);
    SkillLibrary.deleteSkill(name, _dog);
  }

  void _openMenu() {
    final info = SkillLibrary.info(_key);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      isScrollControlled: true,
      builder: (ctx) {
        Widget item(String label, VoidCallback onTap, {Color? color, String? subtitle}) => ListTile(
              title: UText(label, style: TextStyle(color: color ?? AppColors.primaryTextOffWhite)),
              subtitle: subtitle == null
                  ? null
                  : UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            item('Edit Skill', _edit, subtitle: 'Name, description, photo and notes'),
            item(info.focus ? 'Remove from Focus Areas' : 'Add to Focus Areas',
                () => SkillLibrary.update(_key, focus: !info.focus)),
            item(info.archived ? 'Restore Skill' : 'Archive Skill', () => _archive(!info.archived)),
            item('Delete Skill', _delete, color: AppColors.destructiveText),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) {
        final info = SkillLibrary.info(_key);
        final sessions = SkillLibrary.sessions(_dog, _name);
        return Scaffold(
          backgroundColor: AppColors.backgroundObsidian,
          body: CustomScrollView(slivers: [
            _hero(info),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 64),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (info.archived) ...[emptyCard('Archived'), const SizedBox(height: 16)],
                  _actions(),
                  const SizedBox(height: 28),
                  LinkedGoals(dogName: _dog, name: _name, title: 'Current Goal'),
                  const SizedBox(height: 28),
                  ..._exercises(),
                  const SizedBox(height: 28),
                  sectionTitle('Recent Sessions'),
                  const SizedBox(height: 12),
                  if (sessions.isEmpty)
                    emptyCard('No sessions logged for this skill yet.')
                  else
                    for (final s in sessions.take(5))
                      _row(s.title, '${_date(s.date)} · ${s.durationMinutes}m',
                          () => _push(TrainingSessionScreen(session: s))),
                  const SizedBox(height: 28),
                  ..._media(),
                  const SizedBox(height: 28),
                  sectionTitle('Notes',
                      trailing: TextButton(onPressed: _editNotes, child: const UText('Edit'))),
                  const SizedBox(height: 8),
                  InkWell(onTap: _editNotes, child: emptyCard(info.notes.isEmpty ? 'Add notes...' : info.notes)),
                  const SizedBox(height: 28),
                  ..._history(info, sessions),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _round(String icon, String tooltip, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: const Color(0x99121212),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: AppStrings.tr(tooltip),
            padding: EdgeInsets.zero,
            icon: UlvenikIcon(icon, color: Colors.white, size: 20),
            onPressed: onTap,
          ),
        ),
      );

  Widget _hero(ItemInfo info) {
    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      backgroundColor: AppColors.backgroundObsidian,
      surfaceTintColor: Colors.transparent,
      leading: _round(UlvenikIcons.back, 'Back', () => Navigator.pop(context)),
      actions: [
        _round(UlvenikIcons.edit, 'Edit cover photo', _editCover),
        _round(UlvenikIcons.overflowMenu, 'Skill options', _openMenu),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Stack(fit: StackFit.expand, children: [
          CroppedCover(
            image: SkillLibrary.skillImage(_name, _dog),
            crop: CoverCrop(scale: info.coverScale, dx: info.coverDx, dy: info.coverDy),
            placeholder: ColoredBox(color: AppColors.cardsCarbon),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [AppColors.backgroundObsidian, AppColors.backgroundObsidian.withValues(alpha: 0)],
                stops: const [0.0, 0.7],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(_name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.primaryTextOffWhite)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: _edit,
                child: UText(info.description.isEmpty ? 'Add a description' : info.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: AppColors.secondaryTextStoneGrey, height: 1.4)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _actions() {
    ButtonStyle style(bool primary) => ElevatedButton.styleFrom(
          backgroundColor: primary ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
          foregroundColor: primary ? AppColors.onForestGreen : AppColors.primaryTextOffWhite,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        );
    return Row(children: [
      Expanded(
        child: ElevatedButton.icon(
          onPressed: () => openNewTrainingSession(context, dogName: _dog, skill: _name),
          icon: const UlvenikIcon(UlvenikIcons.recordSession, size: 18),
          label: const UText('Record Session'),
          style: style(true),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: ElevatedButton.icon(
          onPressed: _addExercise,
          icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
          label: const UText('Add Exercise'),
          style: style(false),
        ),
      ),
    ]);
  }

  void _addExercise() => _push(AddExerciseScreen(parentSkill: _name, dogName: _dog));

  Widget _row(String title, String subtitle, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: skillCardDecoration(),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(title,
                      style: TextStyle(
                          color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                ]),
              ),
              UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey, size: 20),
            ]),
          ),
        ),
      );

  List<Widget> _exercises() {
    final list = SkillLibrary.exercises(_name, _dog);
    return [
      sectionTitle('Exercises', trailing: TextButton(onPressed: _addExercise, child: const UText('Add'))),
      const SizedBox(height: 8),
      if (list.isEmpty)
        emptyCard('No exercises added yet.')
      else
        for (final x in list)
          _row(x, 'Tap to view exercise details',
              () => _push(ExerciseDetailsScreen(exerciseName: x, skillName: _name, dogName: _dog))),
    ];
  }

  List<Widget> _media() {
    final items = SkillLibrary.media(_dog, _name);
    return [
      sectionTitle('Media'),
      const SizedBox(height: 12),
      if (items.isEmpty)
        emptyCard('No media added yet.')
      else
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => _push(MediaViewerScreen(dogName: _dog, items: items, initialIndex: i)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(width: 100, child: _thumb(items[i])),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _thumb(MediaItem i) {
    final face = ColoredBox(
      color: AppColors.surfaceElevated,
      child: Icon(
        i.type == MediaType.video
            ? Icons.play_arrow
            : i.type == MediaType.photo
                ? Icons.photo_outlined
                : Icons.description_outlined,
        color: AppColors.secondarySage,
      ),
    );
    if (i.type != MediaType.photo) return face;
    final local = SkillLibrary.image(i.path);
    final image = local ?? (i.remoteUrl == null ? null : NetworkImage(i.remoteUrl!));
    return image == null ? face : Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => face);
  }

  /// Only things that really happened to this skill.
  List<Widget> _history(ItemInfo info, List<TrainingSession> sessions) {
    final events = <({DateTime at, String title, String detail})>[
      for (final s in sessions)
        (
          at: s.date,
          title: s.title,
          detail: [
            for (final k in s.recordedSkills)
              if (normalizeTrainingKey(k.skillName) == normalizeTrainingKey(_name))
                for (final e in k.exercises) e.name,
          ].join(', '),
        ),
      for (final g in GoalsStore.instance.goalsFor(_dog))
        if (g.completedAt != null && g.linkedRecords.contains(_name))
          (at: g.completedAt!, title: 'Goal completed', detail: g.title),
      if (info.createdAt != null) (at: info.createdAt!, title: 'Skill added', detail: ''),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return [
      sectionTitle('Skill History'),
      const SizedBox(height: 12),
      if (events.isEmpty)
        emptyCard('No skill history yet')
      else
        for (final e in events)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(_date(e.at).toUpperCase(),
                  style: TextStyle(color: AppColors.secondarySage, fontSize: 11, fontWeight: FontWeight.w700)),
              UText(e.title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
              if (e.detail.isNotEmpty)
                UText(e.detail, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
            ]),
          ),
    ];
  }
}
