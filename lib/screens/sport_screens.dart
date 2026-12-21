import 'package:flutter/material.dart';
import '../data/sport_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/action_menu.dart';
import 'sport_competition_screens.dart';
import 'sport_items_screens.dart';
import 'sport_progress_screen.dart';
import 'sport_session_screens.dart';
import '../l10n/app_strings.dart';

/// A sport is marked with an outline trophy, a competition with a medal.
const sportIcon = Icons.emoji_events_outlined;
const competitionIcon = Icons.military_tech_outlined;

Widget _iconBox(Object icon) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
          color: AppColors.primaryForestGreen.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: icon is IconData
          ? Icon(icon, size: 24, color: AppColors.secondarySage)
          : Padding(
              padding: const EdgeInsets.all(11), child: UlvenikIcon(icon as String, color: AppColors.secondarySage)),
    );

Widget _chevron() => UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey);

void _go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

/// Dog Profile › Sport tab: Record Sport Session, then My Sports, Competitions
/// & Trials and Sport Sessions, directly — no dashboard.
class SportTab extends StatelessWidget {
  final String dogName;
  const SportTab({super.key, required this.dogName});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final sports = store.sports(dogName).length;
        final sessions = store.sessions(dogName).length;
        final comps = store.competitions(dogName).length;

        Widget card(Object icon, String title, String subtitle, Widget to) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HealthCard(
                onTap: () => _go(context, to),
                child: Row(children: [
                  _iconBox(icon),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(title,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                    ]),
                  ),
                  _chevron(),
                ]),
              ),
            );

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            PrimaryButton(
              label: 'Record Sport Session',
              icon: UlvenikIcons.recordSession,
              onPressed: () => _go(context, SportRecordSessionScreen(dogName: dogName)),
            ),
            const SizedBox(height: 14),
            card(sportIcon, 'My Sports', '$sports ${sports == 1 ? 'sport' : 'sports'}',
                MySportsScreen(dogName: dogName)),
            card(competitionIcon, 'Competitions & Trials', '$comps ${comps == 1 ? 'entry' : 'entries'}',
                CompetitionsScreen(dogName: dogName)),
            card(UlvenikIcons.history, 'Sport Sessions', '$sessions ${sessions == 1 ? 'session' : 'sessions'} recorded',
                SportSessionsHistoryScreen(dogName: dogName)),
          ],
        );
      },
    );
  }
}

/// My Sports: this dog's user-created sports. + adds a sport, ⋮ opens
/// Archived Sports. Search and sort live here and survive a visit to Archived.
class MySportsScreen extends StatefulWidget {
  final String dogName;
  const MySportsScreen({super.key, required this.dogName});

  @override
  State<MySportsScreen> createState() => _MySportsScreenState();
}

class _MySportsScreenState extends State<MySportsScreen> {
  static const _sortLabels = ['Name A–Z', 'Most Recently Trained', 'Date Added (Newest)'];
  final _store = SportStore.instance;
  final _search = TextEditingController();
  int _sort = 0;

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
    _search.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    _search.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _add() => _go(context, SportFormScreen(dogName: widget.dogName));

  void _showSort() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText('Sort Sports',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              for (var i = 0; i < _sortLabels.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: UText(_sortLabels[i], style: TextStyle(color: AppColors.primaryTextOffWhite)),
                  trailing: _sort == i ? const Icon(Icons.check, color: Color(0xFF6FBF8E)) : null,
                  onTap: () {
                    setState(() => _sort = i);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final dog = widget.dogName;
    final all = _store.sports(dog);
    final q = _search.text.trim().toLowerCase();
    final list = all.where((s) => q.isEmpty || s.name.toLowerCase().contains(q)).toList();
    DateTime lastTrained(Sport s) =>
        _store.sessions(dog, sportId: s.id).fold(DateTime(0), (t, x) => x.at.isAfter(t) ? x.at : t);
    int byName(Sport a, Sport b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
    switch (_sort) {
      case 1:
        list.sort((a, b) {
          final n = lastTrained(b).compareTo(lastTrained(a));
          return n != 0 ? n : byName(a, b);
        });
      case 2:
        // Sports are kept in the order they were added.
        list.sort((a, b) => all.indexOf(b).compareTo(all.indexOf(a)));
      default:
        list.sort(byName);
    }

    return HealthScaffold(
      title: 'My Sports',
      actions: [
        IconButton(
          tooltip: AppStrings.tr('Add Sport'),
          icon: UlvenikIcon(UlvenikIcons.add, color: AppColors.primaryForestGreen),
          onPressed: _add,
        ),
        overflowButton(context, [
          MenuAction('Archived Sports', archiveIcon, () => _go(context, ArchivedSportsScreen(dogName: widget.dogName))),
        ]),
      ],
      nav: true,
      body: all.isEmpty
          ? Center(
              child: EmptyState(
                icon: sportIcon,
                title: 'No Sports Yet',
                message: 'Add your first sport to start organising your dog’s sport training.',
                actionLabel: 'Add Sport',
                onAction: _add,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                UText('${all.length} ${all.length == 1 ? 'sport' : 'sports'}',
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                      decoration: healthDecoration('Search sports...').copyWith(
                        prefixIcon: Padding(
                          padding: EdgeInsets.all(12),
                          child: UlvenikIcon(UlvenikIcons.search, size: 20, color: AppColors.secondaryTextStoneGrey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _showSort,
                      icon: UlvenikIcon(UlvenikIcons.sort, size: 18, color: AppColors.secondaryTextStoneGrey),
                      label: const UText('Sort'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        backgroundColor: AppColors.cardsCarbon,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                if (list.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: UText('No sports match your search.',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                    ),
                  ),
                for (final s in list) ...[
                  SportCard(
                    dogName: dog,
                    sport: s,
                    onTap: () => _go(context, SportDetailScreen(dogName: dog, sportId: s.id)),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class SportCard extends StatelessWidget {
  final String dogName;
  final Sport sport;
  final VoidCallback onTap;
  final Widget? trailing;
  const SportCard({super.key, required this.dogName, required this.sport, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    final skills = store.items(dogName, sport.id, kind: SportItemKind.skill).length;
    final exercises = store.items(dogName, sport.id, kind: SportItemKind.exercise).length;
    final sessions = store.sessions(dogName, sportId: sport.id).length;
    return HealthCard(
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _iconBox(sportIcon),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(sport.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
            if (sport.description.trim().isNotEmpty) ...[
              const SizedBox(height: 3),
              UText(sport.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, height: 1.35)),
            ],
            const SizedBox(height: 6),
            UText(
              '$skills ${skills == 1 ? 'Skill' : 'Skills'} · $exercises ${exercises == 1 ? 'Exercise' : 'Exercises'} · $sessions ${sessions == 1 ? 'Session' : 'Sessions'}',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5),
            ),
          ]),
        ),
        trailing ?? _chevron(),
      ]),
    );
  }
}

class ArchivedSportsScreen extends StatelessWidget {
  final String dogName;
  const ArchivedSportsScreen({super.key, required this.dogName});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.sports(dogName, archived: true);
        return HealthScaffold(
          title: 'Archived Sports',
          nav: true,
          body: list.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: sportIcon,
                    title: 'No Archived Sports',
                    message: 'Sports you archive will appear here.',
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    for (final s in list) ...[
                      SportCard(
                        dogName: dogName,
                        sport: s,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SportDetailScreen(dogName: dogName, sportId: s.id),
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () {
                            store.setSportArchived(dogName, s.id, false);
                            AppSnackbar.show(context, message: 'Sport restored', type: SnackbarType.success);
                          },
                          child: UText('Restore Sport',
                              style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// Add / Edit Sport: name required; description and notes optional.
class SportFormScreen extends StatefulWidget {
  final String dogName;
  final Sport? sport;
  const SportFormScreen({super.key, required this.dogName, this.sport});

  @override
  State<SportFormScreen> createState() => _SportFormScreenState();
}

class _SportFormScreenState extends State<SportFormScreen> {
  late final _name = TextEditingController(text: widget.sport?.name ?? '');
  late final _desc = TextEditingController(text: widget.sport?.description ?? '');
  late final _notes = TextEditingController(text: widget.sport?.notes ?? '');
  String? _error;
  bool _saving = false;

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
      setState(() => _error = 'Please enter a sport name.');
      return;
    }
    _saving = true;
    final store = SportStore.instance;
    final s = widget.sport ?? Sport(id: store.newId(), name: '');
    s
      ..name = _name.text.trim()
      ..description = _desc.text.trim()
      ..notes = _notes.text.trim();
    store.saveSport(widget.dogName, s);
    AppSnackbar.show(context, message: 'Sport saved', type: SnackbarType.success);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      dirty: () =>
          !_saving &&
          (_name.text != (widget.sport?.name ?? '') ||
              _desc.text != (widget.sport?.description ?? '') ||
              _notes.text != (widget.sport?.notes ?? '')),
      child: HealthScaffold(
      title: widget.sport == null ? 'Add Sport' : 'Edit Sport',
      bottom: PrimaryButton(label: 'Save Sport', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const FieldLabel('Sport Name', required: true),
          TextField(
            controller: _name,
            onChanged: (_) => _error == null ? null : setState(() => _error = null),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Enter sport name', error: _error),
          ),
          const FieldLabel('Description'),
          TextField(
            controller: _desc,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Describe this sport...'),
          ),
          const FieldLabel('Notes'),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Add notes...'),
          ),
        ],
      ),
    ),
    );
  }
}

/// Individual sport: Sport Skills & Exercises, Sport Sessions, Sport Progress
/// (and Competitions & Trials filtered to this sport).
class SportDetailScreen extends StatelessWidget {
  final String dogName;
  final String sportId;
  const SportDetailScreen({super.key, required this.dogName, required this.sportId});

  Future<void> _archive(BuildContext context, Sport s) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            UText('Archive Sport?',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            UText(
              'This sport will be hidden from My Sports. Its skills, exercises, sessions, competitions and attachments are kept. It will not be offered for new sessions or competitions until you restore it.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Archive Sport', onPressed: () => Navigator.pop(ctx, true)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14), side: BorderSide(color: AppColors.cardBorder)),
                child: UText('Cancel', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              ),
            ),
          ]),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    SportStore.instance.setSportArchived(dogName, s.id, true);
    AppSnackbar.show(context, message: 'Sport archived', type: SnackbarType.success);
    Navigator.pop(context);
  }

  Future<void> _delete(BuildContext context, Sport s) async {
    final ok = await confirmDelete(context,
        title: 'Delete Sport?',
        message:
            'Will be deleted: this sport, along with access to its skills, exercises and sport notes.\n\n'
            'Will be kept: your past sport sessions and competitions, which keep their names, durations and attachments, media in your library, and all other sports.\n\n'
            'This action cannot be undone.');
    if (!ok || !context.mounted) return;
    SportStore.instance.deleteSport(dogName, s.id);
    AppSnackbar.show(context, message: 'Sport deleted', type: SnackbarType.success);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.sport(dogName, sportId);
        if (s == null || s.deleted) return const HealthScaffold(title: 'Sport', body: SizedBox.shrink());
        final skills = store.items(dogName, s.id, kind: SportItemKind.skill).length;
        final exercises = store.items(dogName, s.id, kind: SportItemKind.exercise).length;
        final sessions = store.sessions(dogName, sportId: s.id).length;
        final comps = store.competitions(dogName, sportId: s.id).length;

        Widget card(Object icon, String title, String subtitle, String action, VoidCallback onTap) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: HealthCard(
                onTap: onTap,
                child: Row(children: [
                  _iconBox(icon),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(title,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      UText(subtitle,
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      UText(action,
                          style: TextStyle(
                              color: AppColors.primaryForestGreen, fontSize: 13, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  _chevron(),
                ]),
              ),
            );

        return HealthScaffold(
          title: s.name,
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction('Edit Sport', Icons.edit_outlined,
                  () => _go(context, SportFormScreen(dogName: dogName, sport: s))),
              MenuAction('Archive Sport', archiveIcon, () => _archive(context, s)),
              MenuAction('Delete Sport', Icons.delete_outline, () => _delete(context, s), destructive: true),
            ]),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (s.description.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: UText(s.description,
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45)),
                ),
              card(UlvenikIcons.skills, 'Sport Skills & Exercises',
                  '$skills ${skills == 1 ? 'skill' : 'skills'} · $exercises ${exercises == 1 ? 'exercise' : 'exercises'}',
                  'View Skills & Exercises', () => _go(context, SportItemsScreen(dogName: dogName, sportId: s.id))),
              card(UlvenikIcons.history, 'Sport Sessions', '$sessions ${sessions == 1 ? 'session' : 'sessions'} recorded',
                  'View Sport Sessions', () => _go(context, SportSessionsHistoryScreen(dogName: dogName, sportId: s.id))),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PrimaryButton(
                  label: 'Record Sport Session',
                  icon: UlvenikIcons.recordSession,
                  onPressed: () => _go(context, SportRecordSessionScreen(dogName: dogName, sportId: s.id)),
                ),
              ),
              card(UlvenikIcons.progress, 'Sport Progress', 'Track training activity and progress', 'View Progress',
                  () => _go(context, SportProgressScreen(dogName: dogName, sportId: s.id))),
              card(competitionIcon, 'Competitions & Trials', '$comps ${comps == 1 ? 'entry' : 'entries'}',
                  'View Competitions & Trials',
                  () => _go(context, CompetitionsScreen(dogName: dogName, sportId: s.id))),
              if (s.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                const SectionLabel('Notes'),
                UText(s.notes,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, height: 1.45)),
              ],
            ],
          ),
        );
      },
    );
  }
}
