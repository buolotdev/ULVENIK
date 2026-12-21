import 'package:flutter/material.dart';
import '../widgets/record_media.dart';
import '../data/media_store.dart';
import '../data/sport_store.dart';
import '../services/competition_reminders.dart';
import '../widgets/action_menu.dart';
import '../widgets/period_sheet.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import 'media_links.dart';
import 'sport_screens.dart';
import '../l10n/app_strings.dart';

String competitionWhen(Competition c) => c.hasTime ? '${fmtDate(c.date)} · ${fmtTime(c.date)}' : fmtDate(c.date);

/// What deleting a competition removes and keeps.
const competitionDeleteMessage =
    'Will be deleted: the competition, its results, notes and reminder, and its calendar entry.\n\n'
    'Will be kept: your sport, training sessions, and the photos and videos in your media library.\n\n'
    'This action cannot be undone.';

Widget _cardFor(BuildContext context, Competition c, VoidCallback onTap, {Widget? trailing, bool history = false}) {
  final parts = [competitionWhen(c), c.sportName, if (c.location.isNotEmpty) c.location];
  final outcome = [
    if (c.needsReview) 'Needs review' else if (c.status != 'Upcoming' && c.status != 'Completed') c.status,
    if (c.placement.isNotEmpty) c.placement,
    if (c.result.isNotEmpty) c.result,
  ].join(' · ');
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: HealthCard(
      onTap: onTap,
      child: Row(children: [
        Icon(Icons.military_tech_outlined, size: 24, color: AppColors.secondarySage),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(c.name,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            UText(parts.join(' · '),
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            if (history && outcome.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: UText(outcome,
                    style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
        if (c.reminder != null && c.isUpcoming)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(Icons.notifications_active_outlined, size: 18, color: AppColors.secondarySage),
          ),
        trailing ?? UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
      ]),
    ),
  );
}

/// Competitions & Trials. From the Sport tab it lists every sport; from an
/// individual sport it filters the same records to that sport (no copies).
/// A competition moves from Upcoming to History by itself once its date passes.
class CompetitionsScreen extends StatefulWidget {
  final String dogName;
  final String? sportId;
  const CompetitionsScreen({super.key, required this.dogName, this.sportId});

  @override
  State<CompetitionsScreen> createState() => _CompetitionsScreenState();
}

class _CompetitionsScreenState extends State<CompetitionsScreen> {
  final _search = TextEditingController();
  String _period = 'Lifetime';
  bool _reverse = false;
  String? _sportFilter;
  String get dogName => widget.dogName;
  String? get sportId => widget.sportId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CompetitionFormScreen(dogName: dogName, sportId: sportId)),
      );

  void _open(Competition c) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CompetitionDetailsScreen(dogName: dogName, competitionId: c.id)),
      );

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.competitions(dogName, sportId: sportId);
        final q = _search.text.trim().toLowerCase();
        final from = periodStart(_period);
        final sports = {for (final c in all) c.sportId: c.sportName};
        final shown = all
            .where((c) =>
                (q.isEmpty ||
                    [c.name, c.sportName, c.location, c.organisation].any((t) => t.toLowerCase().contains(q))) &&
                (from == null || !c.date.isBefore(from)) &&
                (_sportFilter == null || c.sportId == _sportFilter))
            .toList();
        // Upcoming nearest first and history newest first, unless reversed.
        final dir = _reverse ? -1 : 1;
        final upcoming = shown.where((c) => c.isUpcoming).toList()..sort((a, b) => dir * a.date.compareTo(b.date));
        final history = shown.where((c) => !c.isUpcoming).toList()..sort((a, b) => dir * b.date.compareTo(a.date));
        return HealthScaffold(
          title: 'Competitions & Trials',
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction(
                  'Archived Competitions & Trials',
                  archiveIcon,
                  () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ArchivedCompetitionsScreen(dogName: dogName, sportId: sportId)),
                      )),
            ]),
          ],
          bottom: all.isEmpty
              ? null
              : PrimaryButton(label: 'Add Competition or Trial', icon: UlvenikIcons.add, onPressed: _add),
          body: all.isEmpty
              ? Center(
                  child: EmptyState(
                    icon: Icons.military_tech_outlined,
                    title: 'No Competitions or Trials Yet',
                    message:
                        'Add your first competition or trial to start building your dog\u2019s competition history.',
                    actionLabel: 'Add Competition or Trial',
                    onAction: _add,
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                      decoration: healthDecoration('Search competitions and trials...').copyWith(
                        suffixIcon: q.isEmpty
                            ? null
                            : IconButton(
                                tooltip: AppStrings.tr('Clear search'),
                                icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                                onPressed: () => setState(_search.clear),
                              ),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(alignment: WrapAlignment.spaceBetween, children: [
                      TextButton.icon(
                        onPressed: () async {
                          final p = await showPeriodSheet(context, _period);
                          if (p != null && mounted) setState(() => _period = p);
                        },
                        icon: const Icon(Icons.date_range, size: 18),
                        label: UText(_period),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() => _reverse = !_reverse),
                        icon: const Icon(Icons.swap_vert, size: 18),
                        label: UText(_reverse ? 'Sort: reversed' : 'Sort: by date'),
                      ),
                    ]),
                    ),
                    if (sportId == null && sports.length > 1) ...[
                      ChoiceRow(
                        options: ['All Sports', ...sports.values],
                        value: sports[_sportFilter] ?? 'All Sports',
                        onChanged: (n) => setState(() =>
                            _sportFilter = sports.entries.where((e) => e.value == n).map((e) => e.key).firstOrNull),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: UText('No matching competitions or trials.',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                        ),
                      ),
                    if (upcoming.isNotEmpty) ...[
                      const SectionLabel('Upcoming Competitions & Trials'),
                      for (final c in upcoming) _cardFor(context, c, () => _open(c)),
                      const SizedBox(height: 10),
                    ],
                    if (history.isNotEmpty) ...[
                      const SectionLabel('Competition History'),
                      for (final c in history) _cardFor(context, c, () => _open(c), history: true),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class ArchivedCompetitionsScreen extends StatelessWidget {
  final String dogName;
  final String? sportId;
  const ArchivedCompetitionsScreen({super.key, required this.dogName, this.sportId});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.competitions(dogName, sportId: sportId, archived: true)
          ..sort((a, b) => b.date.compareTo(a.date));
        return HealthScaffold(
          title: 'Archived Competitions & Trials',
          nav: true,
          body: list.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No Archived Competitions',
                    message: 'Competitions you archive will appear here.',
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    for (final c in list)
                      _cardFor(
                        context,
                        c,
                        () {},
                        history: true,
                        trailing: TextButton(
                          onPressed: () {
                            c.archived = false;
                            store.saveCompetition(dogName, c);
                            AppSnackbar.show(context, message: 'Competition restored', type: SnackbarType.success);
                          },
                          child: UText('Restore',
                              style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600)),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class CompetitionDetailsScreen extends StatelessWidget {
  final String dogName;
  final String competitionId;
  const CompetitionDetailsScreen({super.key, required this.dogName, required this.competitionId});

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.competition(dogName, competitionId);
        if (c == null) return const HealthScaffold(title: 'Competition Details', body: SizedBox.shrink());

        Widget row(String k, String v) => v.isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(k, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                  const SizedBox(height: 3),
                  UText(v, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, height: 1.4)),
                ]),
              );

        List<Widget> group(String title, List<(String, String)> rows) => rows.every((r) => r.$2.isEmpty)
            ? const []
            : [
                const SizedBox(height: 18),
                SectionLabel(title),
                HealthCard(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [for (final r in rows) row(r.$1, r.$2)]),
                  ),
                ),
              ];

        return HealthScaffold(
          title: 'Competition Details',
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction('Edit Competition', Icons.edit_outlined, () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => CompetitionFormScreen(dogName: dogName, competition: c)));
              }),
              MenuAction('Archive Competition', archiveIcon, () {
                c.archived = true;
                store.saveCompetition(dogName, c);
                AppSnackbar.show(context, message: 'Competition archived', type: SnackbarType.success);
                Navigator.pop(context);
              }),
              MenuAction('Delete Competition', Icons.delete_outline, () async {
                final ok = await confirmDelete(context,
                    title: 'Delete competition?', message: competitionDeleteMessage);
                if (!ok || !context.mounted) return;
                MediaStore.instance.unlinkRecord(dogName, 'competition:${c.id}');
                store.deleteCompetition(dogName, c.id);
                AppSnackbar.show(context, message: 'Competition deleted', type: SnackbarType.success);
                Navigator.pop(context);
              }, destructive: true),
            ]),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Row(children: [
                Expanded(
                  child: UText(c.name,
                      style:
                          TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 24, fontWeight: FontWeight.w700)),
                ),
                if (c.reminder != null && c.isUpcoming)
                  Icon(Icons.notifications_active_outlined, color: AppColors.secondarySage),
              ]),
              if (c.needsReview) ...[
                const SizedBox(height: 14),
                HealthCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    UText('Did this competition take place?',
                        style:
                            TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    UText('The date has passed, but it is still marked Upcoming.',
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      for (final st in const ['Completed', 'Withdrawn', 'Cancelled'])
                        ActionChip(
                          label: UText(st),
                          onPressed: () {
                            c.status = st;
                            c.reminder = null;
                            store.saveCompetition(dogName, c);
                          },
                          backgroundColor: AppColors.backgroundObsidian,
                          side: BorderSide(color: AppColors.cardBorder),
                          labelStyle: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13),
                        ),
                    ]),
                  ]),
                ),
              ],
              ...group('Overview', [
                ('Status', c.needsReview ? 'Upcoming (date has passed)' : c.status),
                ('Date', competitionWhen(c)),
                ('Sport', c.sportName),
              ]),
              ...group('Score Summary', [
                ('Result / Score', c.result),
                ('Placement', c.placement),
                ('Judge', c.judge),
              ]),
              ...group('Event', [
                ('Location', c.location),
                ('Organisation / Club', c.organisation),
                ('Competition Level / Class', c.level),
                ('Reminder', c.reminder == null ? '' : reminderText(c)),
              ]),
              ...group('Custom Results', [for (final r in c.custom) (r.label.isEmpty ? 'Result' : r.label, r.value)]),
              ...group('Notes', [('Notes', c.notes)]),
              if (c.files.isNotEmpty) ...[
                const SectionLabel('Attachments'),
                RecordMedia(dog: dogName, names: c.files, linkKey: 'competition:${c.id}'),
                const SizedBox(height: 18),
              ],
            ],
          ),
        );
      },
    );
  }
}

String reminderText(Competition c) {
  final r = c.reminder ?? '';
  if (!r.startsWith('Custom|')) return r;
  final at = DateTime.tryParse(r.substring(7));
  return at == null ? 'Custom' : '${fmtDate(at)} · ${fmtTime(at)}';
}

/// Add / Edit Competition. Name, sport and date are required; everything else
/// is optional and free-form (including any number of custom result fields).
class CompetitionFormScreen extends StatefulWidget {
  final String dogName;
  final String? sportId; // preselected, still changeable
  final Competition? competition;
  /// A status to propose, still needing Save (used by the calendar's Complete).
  final String? initialStatus;
  const CompetitionFormScreen(
      {super.key, required this.dogName, this.sportId, this.competition, this.initialStatus});

  @override
  State<CompetitionFormScreen> createState() => _CompetitionFormScreenState();
}

class _CompetitionFormScreenState extends State<CompetitionFormScreen> {
  static const _timings = ['At Event Time', '1 Hour Before', '1 Day Before', 'Custom'];
  final _store = SportStore.instance;
  late final Competition? _c = widget.competition;
  late final _name = TextEditingController(text: _c?.name ?? '');
  late final _location = TextEditingController(text: _c?.location ?? '');
  late final _org = TextEditingController(text: _c?.organisation ?? '');
  late final _level = TextEditingController(text: _c?.level ?? '');
  late final _result = TextEditingController(text: _c?.result ?? '');
  late final _placement = TextEditingController(text: _c?.placement ?? '');
  late final _judge = TextEditingController(text: _c?.judge ?? '');
  late final _notes = TextEditingController(text: _c?.notes ?? '');
  late String? _sportId = _c?.sportId ?? widget.sportId;
  late DateTime? _date = _c == null ? null : DateTime(_c.date.year, _c.date.month, _c.date.day);
  late TimeOfDay? _time = _c != null && _c.hasTime ? TimeOfDay.fromDateTime(_c.date) : null;
  late List<String> _files = [...?_c?.files];
  final Map<String, MediaFile> _pickedFiles = {};
  late bool _remind = _c?.reminder != null;
  late String _status = widget.initialStatus ?? _c?.status ?? 'Upcoming';
  late String _timing = _c?.reminder == null
      ? '1 Day Before'
      : (_timings.contains(_c!.reminder) ? _c.reminder! : 'Custom');
  late DateTime? _customAt =
      (_c?.reminder?.startsWith('Custom|') ?? false) ? DateTime.tryParse(_c!.reminder!.substring(7)) : null;
  String? _reminderError;
  bool _noPermission = false;
  late final String _initial = _snapshot();
  late final List<({TextEditingController label, TextEditingController value})> _custom = [
    for (final r in _c?.custom ?? <CompetitionResult>[])
      (label: TextEditingController(text: r.label), value: TextEditingController(text: r.value)),
  ];
  String? _nameError;
  String? _sportError;
  String? _dateError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _initial; // remember what the form opened with
  }

  String _snapshot() => [
        for (final c in [_name, _location, _org, _level, _result, _placement, _judge, _notes]) c.text,
        for (final r in _custom) '${r.label.text}=${r.value.text}',
        _sportId,
        _date,
        _time,
        _files.join(','),
        _remind,
        _timing,
        _customAt,
        widget.initialStatus == null ? _status : _c?.status ?? _status,
      ].join('|');

  DateTime get _when => DateTime(_date!.year, _date!.month, _date!.day, _time?.hour ?? 0, _time?.minute ?? 0);

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _customAt != null && _customAt!.isAfter(now) ? _customAt! : now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
    );
    if (d == null || !mounted) return;
    final t = await pickTime24(context, TimeOfDay.fromDateTime(_customAt ?? DateTime(2000, 1, 1, 9)));
    if (t == null || !mounted) return;
    setState(() {
      _customAt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      _reminderError = null;
    });
  }

  Future<void> _setReminder(bool on) async {
    setState(() => _remind = on);
    if (!on) return;
    final granted = await CompetitionReminders.requestPermission();
    if (mounted) setState(() => _noPermission = !granted);
  }

  @override
  void dispose() {
    for (final c in [_name, _location, _org, _level, _result, _placement, _judge, _notes]) {
      c.dispose();
    }
    for (final r in _custom) {
      r.label.dispose();
      r.value.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_saving) return;
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Please enter a competition name.' : null;
      _reminderError = null;
      if (_remind && _status == 'Upcoming' && _date != null && _when.isAfter(DateTime.now())) {
        if (_timing == 'Custom' && _customAt == null) {
          _reminderError = 'Choose the reminder date and time.';
        } else if (_time == null && (_timing == 'At Event Time' || _timing == '1 Hour Before')) {
          _reminderError = 'Add an event time, or choose 1 Day Before or Custom.';
        }
      }
      _sportError = _sportId == null ? 'Please choose a sport.' : null;
      _dateError = _date == null ? 'Please choose a date.' : null;
    });
    // Save is pinned to the bottom, so the field with the problem may be scrolled out of view.
    final problem = _nameError ?? _sportError ?? _dateError ?? _reminderError;
    if (problem != null) {
      AppSnackbar.show(context, message: problem, type: SnackbarType.error);
      return;
    }
    _saving = true;
    final sport = _store.sport(widget.dogName, _sportId!);
    final c = _c ??
        Competition(id: _store.newId(), name: '', sportId: _sportId!, sportName: sport?.name ?? '', date: _when);
    c
      ..name = _name.text.trim()
      ..sportId = _sportId!
      ..sportName = sport?.name ?? c.sportName
      ..date = _when
      ..location = _location.text.trim()
      ..organisation = _org.text.trim()
      ..level = _level.text.trim()
      ..result = _result.text.trim()
      ..placement = _placement.text.trim()
      ..judge = _judge.text.trim()
      ..notes = _notes.text.trim()
      ..files = _files
      ..custom = [
        for (final r in _custom)
          if (r.label.text.trim().isNotEmpty || r.value.text.trim().isNotEmpty)
            CompetitionResult(r.label.text.trim(), r.value.text.trim()),
      ]
      ..status = _status
      ..reminder = (_remind && _status == 'Upcoming')
          ? (_timing == 'Custom' ? (_customAt == null ? null : 'Custom|${_customAt!.toIso8601String()}') : _timing)
          : null;
    // Past events go to History; they stay marked Upcoming until you say what happened.
    if (c.reminder != null && !c.isUpcoming) c.reminder = null;
    _store.saveCompetition(widget.dogName, c);
    MediaStore.instance.attach(widget.dogName,
        [for (final n in _files) if (_pickedFiles[n] != null) _pickedFiles[n]!], MediaLinks.competition(widget.dogName, c.id),
        mediaDate: c.date.isAfter(DateTime.now()) ? DateTime.now() : c.date);
    AppSnackbar.show(context, message: 'Competition saved', type: SnackbarType.success);
    Navigator.pop(context);
  }

  Future<void> _addFiles() async {
    final r = await pickMediaFiles();
    if (r.isEmpty) return;
    setState(() {
      for (final f in r) {
        _pickedFiles[f.name] = f;
      }
      _files = {..._files, ...r.map((f) => f.name)}.toList();
    });
  }

  Widget _field(TextEditingController c, String label, String hint, {int lines = 1, String? error, bool required = false, bool showLabel = true}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (showLabel) FieldLabel(label, required: required),
        TextField(
          controller: c,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 2,
          onChanged: (_) => error == null ? null : setState(() {
            _nameError = null;
          }),
          style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
          decoration: healthDecoration(hint, error: error),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final sports = _store.sports(widget.dogName);
    final upcoming = _status == 'Upcoming' &&
        _date != null &&
        !_date!.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));
    return DiscardGuard(
      dirty: () => !_saving && _snapshot() != _initial,
      child: HealthScaffold(
      title: _c == null ? 'Add Competition or Trial' : 'Edit Competition',
      bottom: PrimaryButton(label: 'Save Competition', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          _field(_name, 'Competition Name', 'Enter competition name', error: _nameError, required: true),
          const FieldLabel('Sport', required: true),
          if (sports.isEmpty)
            OutlinedButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => SportFormScreen(dogName: widget.dogName))),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 46)),
              child: const UText('Add Sport'),
            )
          else
            ChoiceRow(
              options: [for (final s in sports) s.name],
              value: sports.where((s) => s.id == _sportId).map((s) => s.name).firstOrNull,
              onChanged: (n) => setState(() {
                _sportId = sports.firstWhere((s) => s.name == n).id;
                _sportError = null;
              }),
            ),
          if (_sportError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(_sportError!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
          const FieldLabel('Competition Date', required: true),
          DateField(
            value: _date,
            error: _dateError,
            onChanged: (d) => setState(() {
              _date = d;
              _dateError = null;
            }),
          ),
          const FieldLabel('Time'),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final t = await pickTime24(context, _time ?? const TimeOfDay(hour: 9, minute: 0));
              if (t != null && mounted) setState(() => _time = t);
            },
            child: InputDecorator(
              decoration: healthDecoration('Select time').copyWith(
                suffixIcon: _time == null
                    ? null
                    : IconButton(
                        tooltip: AppStrings.tr('Clear time'),
                        icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                        onPressed: () => setState(() => _time = null),
                      ),
              ),
              child: UText(
                  _time == null
                      ? 'Not set (optional)'
                      : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
            ),
          ),
          const FieldLabel('Status'),
          ChoiceRow(
            options: const ['Upcoming', 'Completed', 'Withdrawn', 'Cancelled'],
            value: _status,
            onChanged: (v) => setState(() {
              _status = v;
              if (v != 'Upcoming') _remind = false;
            }),
          ),
          if (_status != 'Upcoming')
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: UText('Reminders are only kept for upcoming competitions.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ),
          _field(_location, 'Location', 'Add location'),
          _field(_org, 'Organisation / Club', 'Add organisation or club'),
          _field(_level, 'Competition Level / Class', 'Enter level or class'),
          _field(_result, 'Result / Score', 'Add result or score'),
          _field(_placement, 'Placement', 'Enter placement'),
          _field(_judge, 'Judge', 'Add judge'),
          const SizedBox(height: 22),
          const SectionLabel('Custom Results'),
          for (var i = 0; i < _custom.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextField(
                    controller: _custom[i].label,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: healthDecoration('Result name'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _custom[i].value,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: healthDecoration('Result'),
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.tr('Remove'),
                  icon: Icon(Icons.close, size: 20, color: AppColors.secondaryTextStoneGrey),
                  onPressed: () => setState(() {
                    final r = _custom.removeAt(i);
                    r.label.dispose();
                    r.value.dispose();
                  }),
                ),
              ]),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _custom.add((label: TextEditingController(), value: TextEditingController()))),
              icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
              label: const UText('Add Result Field'),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44)),
            ),
          ),
          _field(_notes, 'Notes', 'Add notes...', lines: 3),
          const FieldLabel('Photos, Videos & Documents'),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _addFiles,
              icon: const Icon(Icons.attach_file, size: 18),
              label: const UText('Add File'),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44)),
            ),
          ),
          if (_files.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final n in _files)
                  InputChip(
                    label: UText(n, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5)),
                    backgroundColor: AppColors.cardsCarbon,
                    side: BorderSide(color: AppColors.cardBorder),
                    deleteIconColor: AppColors.secondaryTextStoneGrey,
                    onDeleted: () => setState(() => _files = [..._files]..remove(n)),
                  ),
              ]),
            ),
          if (upcoming) ...[
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.primaryForestGreen,
              title: UText('Reminder', style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
              subtitle: UText('Receive a notification before your competition or trial.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              value: _remind,
              onChanged: _setReminder,
            ),
            if (_remind) ...[
              ChoiceRow(
                options: _timings,
                value: _timing,
                onChanged: (v) {
                  setState(() {
                    _timing = v;
                    _reminderError = null;
                  });
                  if (v == 'Custom') _pickCustom();
                },
              ),
              if (_timing == 'Custom')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    onPressed: _pickCustom,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: UText(_customAt == null
                        ? 'Choose date and time'
                        : '${fmtDate(_customAt!)} · ${fmtTime(_customAt!)}'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 44)),
                  ),
                ),
              if (_reminderError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: UText(_reminderError!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
                ),
              if (_noPermission)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: UText('Enable notifications to receive event reminders.',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                ),
            ],
          ],
        ],
      ),
    ),
    );
  }
}
