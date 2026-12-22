import 'dart:async';
import '../widgets/record_media.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../data/sport_store.dart';
import '../services/session_pdf.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/period_sheet.dart';
import '../widgets/session_items_picker.dart';
import '../widgets/session_rating.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/action_menu.dart';
import 'sport_items_screens.dart';
import 'media_links.dart';
import 'sport_screens.dart';
import '../l10n/app_strings.dart';

String sportDefaultName(DateTime d) => 'Sport Session · ${fmtDate(d)}';

String sportDuration(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

class _SportDraft {
  final String sportId;
  final String name;
  final Set<String> itemIds;
  final TextEditingController minutes;
  final Map<String, int> reps;
  final Map<String, String> results;
  _SportDraft(this.sportId, this.name, this.itemIds, this.minutes, {Map<String, int>? reps, Map<String, String>? results})
      : reps = {...?reps},
        results = {...?results};
}

/// Record Sport Session (also edits one). One saved record can involve
/// several of the dog's sports; each has its own skills and exercises and,
/// only when several sports are chosen, optional time attributed to it.
class SportRecordSessionScreen extends StatefulWidget {
  final String dogName;
  final String? sportId; // preselected
  final String? itemId; // preselected skill or exercise
  final SportSession? session;
  const SportRecordSessionScreen({super.key, required this.dogName, this.sportId, this.itemId, this.session});

  @override
  State<SportRecordSessionScreen> createState() => _SportRecordSessionScreenState();
}

class _SportRecordSessionScreenState extends State<SportRecordSessionScreen> {
  final _store = SportStore.instance;
  late final _name = TextEditingController(text: widget.session?.name ?? '');
  late final _notes = TextEditingController(text: widget.session?.notes ?? '');
  late final _minutes = TextEditingController(
      text: widget.session?.durationMinutes == null ? '' : '${widget.session!.durationMinutes}');
  late DateTime _at = widget.session?.at ?? DateTime.now();
  late List<String> _rewards = [...?widget.session?.rewards];
  late List<String> _equipment = [...?widget.session?.equipment];
  late List<String> _media = [...?widget.session?.media];
  final Map<String, MediaFile> _mediaFiles = {};
  late SessionRating? _rating = widget.session?.rating;
  final List<_SportDraft> _drafts = [];
  String? _error;
  bool _saving = false;
  Timer? _timer;
  DateTime? _timerStart;
  int _elapsed = 0; // seconds from earlier timer runs
  String? _draftId;
  late final String _id = widget.session?.id ?? _store.newId();
  String _initial = '';

  int get _seconds => _elapsed + (_timerStart == null ? 0 : DateTime.now().difference(_timerStart!).inSeconds);

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    if (s != null) {
      for (final e in s.entries) {
        _drafts.add(_SportDraft(e.sportId, e.sportName, {...e.itemIds},
            TextEditingController(text: e.minutes == null ? '' : '${e.minutes}'),
            reps: e.reps, results: e.results));
      }
    } else if (widget.sportId != null) {
      final sp = _store.sport(widget.dogName, widget.sportId!);
      if (sp != null) {
        final item = widget.itemId == null ? null : _store.item(widget.dogName, widget.itemId!);
        final parent = item?.skillId == null ? null : _store.item(widget.dogName, item!.skillId!);
        // From an exercise, its skill comes preselected with it.
        _drafts.add(_SportDraft(sp.id, sp.name, {
          if (item != null) item.id,
          if (parent != null && !parent.deleted) parent.id,
        }, TextEditingController()));
      }
    }
    _initial = jsonEncode(_snapshot());
    if (s == null && _store.draft(widget.dogName) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _offerDraft());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _notes.dispose();
    _minutes.dispose();
    for (final d in _drafts) {
      d.minutes.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _snapshot() => {
        'name': _name.text,
        'notes': _notes.text,
        'minutes': _minutes.text,
        'at': widget.session == null ? null : _at.toIso8601String(),
        'rewards': _rewards,
        'equipment': _equipment,
        'media': _media,
        'rating': _rating?.name,
        'sports': [
          for (final d in _drafts)
            {
              'sportId': d.sportId,
              'name': d.name,
              'items': d.itemIds.toList(),
              'minutes': d.minutes.text,
              'reps': d.reps,
              'results': d.results,
            }
        ],
      };

  bool get _dirty => jsonEncode(_snapshot()) != _initial || _timerStart != null;

  Future<String?> _ask(String title, List<String> actions) => showModalBottomSheet<String>(
        context: context,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              UText(title,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              for (final a in actions)
                ListTile(
                  title: Center(
                      child: UText(a,
                          style: TextStyle(
                              color: a == 'Discard' || a == 'Start New'
                                  ? AppColors.destructiveText
                                  : AppColors.primaryTextOffWhite))),
                  onTap: () => Navigator.pop(ctx, a),
                ),
            ]),
          ),
        ),
      );

  Future<void> _offerDraft() async {
    final choice = await _ask('You have an unfinished session', const ['Resume Draft', 'Start New']);
    if (!mounted) return;
    if (choice == 'Start New') _store.setDraft(widget.dogName, null);
    if (choice != 'Resume Draft') return;
    final d = _store.draft(widget.dogName);
    if (d == null) return;
    setState(() {
      _draftId = d['id'] as String?;
      _name.text = '${d['name'] ?? ''}';
      _notes.text = '${d['notes'] ?? ''}';
      _minutes.text = '${d['minutes'] ?? ''}';
      _at = DateTime.tryParse('${d['at'] ?? ''}') ?? _at;
      _rewards = [for (final x in (d['rewards'] as List? ?? [])) '$x'];
      _equipment = [for (final x in (d['equipment'] as List? ?? [])) '$x'];
      _media = [for (final x in (d['media'] as List? ?? [])) '$x'];
      _rating = SessionRating.values.where((r) => r.name == d['rating']).firstOrNull;
      for (final x in _drafts) {
        x.minutes.dispose();
      }
      _drafts
        ..clear()
        ..addAll([
          for (final m in (d['sports'] as List? ?? []).cast<Map>())
            _SportDraft(
              '${m['sportId']}',
              '${m['name']}',
              {for (final x in (m['items'] as List? ?? [])) '$x'},
              TextEditingController(text: '${m['minutes'] ?? ''}'),
              reps: {for (final e in ((m['reps'] as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()},
              results: {for (final e in ((m['results'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'},
            )
        ]);
    });
  }

  void _attachMedia(String recordId) => MediaStore.instance.attach(
      widget.dogName,
      [for (final n in _media) if (_mediaFiles[n] != null) _mediaFiles[n]!],
      MediaLinks.sport(widget.dogName, recordId),
      mediaDate: _at);

  Future<void> _leave() async {
    if (_saving || !_dirty) {
      Navigator.pop(context);
      return;
    }
    final editing = widget.session != null;
    final choice = await _ask(editing ? 'Discard your changes?' : 'Keep this session?',
        [if (!editing) 'Save Draft', 'Discard', 'Keep Editing']);
    if (!mounted || choice == null || choice == 'Keep Editing') return;
    if (choice == 'Save Draft') {
      if (_timerStart != null) _toggleTimer();
      final id = _draftId ?? _id;
      _attachMedia(id);
      _store.setDraft(widget.dogName, {..._snapshot(), 'at': _at.toIso8601String(), 'id': id});
      AppSnackbar.show(context, message: 'Draft saved', type: SnackbarType.success);
    }
    _saving = true;
    Navigator.pop(context);
  }

  Future<void> _pickSports() async {
    final all = _store.sports(widget.dogName);
    if (all.isEmpty) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => SportFormScreen(dogName: widget.dogName)));
      return;
    }
    // Kept outside the builder: a redraw must not reset the choice.
    final draft = {for (final d in _drafts) d.sportId};
    final result = await showModalBottomSheet<Set<String>>(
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
                UText('Select Sports',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final s in all)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.primaryForestGreen,
                    checkColor: AppColors.primaryTextOffWhite,
                    title: UText(s.name, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                    value: draft.contains(s.id),
                    onChanged: (v) => setSheet(() => v == true ? draft.add(s.id) : draft.remove(s.id)),
                  ),
                const SizedBox(height: 8),
                PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(ctx, draft)),
              ]),
            ),
          ),
        );
      },
    );
    if (result == null) return;
    setState(() {
      _drafts.removeWhere((d) {
        final drop = !result.contains(d.sportId);
        if (drop) d.minutes.dispose();
        return drop;
      });
      for (final id in result) {
        if (_drafts.any((d) => d.sportId == id)) continue;
        final sp = _store.sport(widget.dogName, id);
        if (sp != null) _drafts.add(_SportDraft(sp.id, sp.name, {}, TextEditingController()));
      }
      _error = null;
    });
  }

  Future<void> _pickItems(_SportDraft d) async {
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _ItemPickerSheet(dogName: widget.dogName, sportId: d.sportId, sportName: d.name, selected: d.itemIds),
    );
    if (result != null) {
      setState(() {
        d.itemIds
          ..clear()
          ..addAll(result);
        d.reps.removeWhere((k, _) => !result.contains(k));
        d.results.removeWhere((k, _) => !result.contains(k));
      });
    }
  }

  void _toggleTimer() {
    if (_timerStart != null) {
      _elapsed = _seconds;
      _timerStart = null;
      _timer?.cancel();
      _timer = null;
      final mins = (_elapsed / 60).ceil();
      setState(() => _minutes.text = '${mins < 1 ? 1 : mins}');
    } else {
      // Measured from the clock, so it stays right while the app is in the background.
      _timerStart = DateTime.now();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
      setState(() {});
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
  }

  Future<void> _addMedia() async {
    final r = await pickMediaFiles(type: FileType.media);
    if (r.isEmpty) return;
    setState(() {
      for (final f in r) {
        _mediaFiles[f.name] = f;
      }
      _media = {..._media, ...r.map((f) => f.name)}.toList();
    });
  }

  /// Shown by the field and as a message, since the field may be off screen.
  void _fail(String message) {
    setState(() => _error = message);
    AppSnackbar.show(context, message: message, type: SnackbarType.error);
  }

  void _save() {
    if (_saving) return;
    if (_drafts.isEmpty) {
      _fail('Choose at least one sport.');
      return;
    }
    if (_timerStart != null) _toggleTimer();
    final dur = int.tryParse(_minutes.text.trim());
    if (_drafts.length > 1 && dur != null) {
      final assigned = _drafts.fold<int>(0, (t, d) => t + (int.tryParse(d.minutes.text.trim()) ?? 0));
      if (assigned > dur) {
        _fail('Time per sport adds up to $assigned min, more than the $dur min total.');
        return;
      }
    }
    _saving = true;
    // Keep the names of items that were archived or deleted since.
    final oldNames = {
      for (final e in widget.session?.entries ?? <SportEntry>[])
        for (var k = 0; k < e.itemIds.length; k++) e.itemIds[k]: e.itemNames[k],
    };
    final entries = <SportEntry>[];
    for (final d in _drafts) {
      final items = _store.items(widget.dogName, d.sportId).where((i) => d.itemIds.contains(i.id)).toList();
      final known = items.map((i) => i.id).toSet();
      final missing = d.itemIds.where((id) => !known.contains(id)).toList();
      final ids = [...items.map((i) => i.id), ...missing];
      final names = [
        ...items.map((i) => i.name),
        ...missing.map((id) => oldNames[id] ?? _store.item(widget.dogName, id)?.name ?? ''),
      ];
      final m = _drafts.length > 1 ? int.tryParse(d.minutes.text.trim()) : null;
      entries.add(SportEntry(d.sportId, d.name, ids, names, (m != null && m > 0) ? m : null, reps: {
        ...d.reps
      }, results: {
        for (final e in d.results.entries)
          if (e.value.trim().isNotEmpty) e.key: e.value.trim()
      }));
    }
    final name = _name.text.trim().isEmpty ? sportDefaultName(_at) : _name.text.trim();
    final s = widget.session ?? SportSession(id: _draftId ?? _id, name: name, at: _at);
    s
      ..name = name
      ..at = _at
      ..durationMinutes = (dur != null && dur > 0) ? dur : null
      ..entries = entries
      ..rewards = _rewards
      ..equipment = _equipment
      ..notes = _notes.text.trim()
      ..media = _media
      ..rating = _rating;
    _store.saveSession(widget.dogName, s);
    _attachMedia(s.id);
    if (widget.session == null) _store.setDraft(widget.dogName, null);
    AppSnackbar.show(context, message: 'Sport session saved', type: SnackbarType.success);
    if (widget.session != null) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SportSessionDetailsScreen(dogName: widget.dogName, sessionId: s.id)),
      );
    }
  }

  /// Repetitions and result for one selected skill or exercise.
  Widget _entry(_SportDraft d, SportItem i) {
    final reps = d.reps[i.id] ?? 0;
    Widget step(IconData icon, String tip, VoidCallback? onTap) => IconButton(
          tooltip: AppStrings.tr(tip),
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
          icon: Icon(icon, size: 20, color: onTap == null ? AppColors.cardBorder : AppColors.primaryTextOffWhite),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: UText(i.name, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5))),
          step(
              Icons.remove_circle_outline,
              'Fewer repetitions',
              reps == 0
                  ? null
                  : () => setState(() {
                        reps == 1 ? d.reps.remove(i.id) : d.reps[i.id] = reps - 1;
                      })),
          SizedBox(
            width: 52,
            child: UText(reps == 0 ? 'Reps' : '$reps',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: reps == 0 ? AppColors.secondaryTextStoneGrey : AppColors.primaryTextOffWhite,
                    fontSize: 13.5)),
          ),
          step(Icons.add_circle_outline, 'More repetitions', () => setState(() => d.reps[i.id] = reps + 1)),
        ]),
        TextFormField(
          key: ValueKey('${d.sportId}-${i.id}'),
          initialValue: d.results[i.id] ?? '',
          onChanged: (v) => d.results[i.id] = v,
          style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
          decoration: healthDecoration('Result or measurement (optional)'),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timerText = '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
    final hasTime = _at.hour != 0 || _at.minute != 0;
    List<SportItem> picked(_SportDraft d, SportItemKind kind) => [
          for (final id in d.itemIds)
            if (_store.item(widget.dogName, id) case final i? when i.kind == kind) i
        ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: HealthScaffold(
        title: widget.session == null ? 'Record Sport Session' : 'Edit Sport Session',
        bottom: PrimaryButton(label: 'Save Sport Session', icon: UlvenikIcons.save, onPressed: _save),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            const FieldLabel('Select Sports', required: true),
            OutlinedButton.icon(
              onPressed: _pickSports,
              icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
              label: UText(_drafts.isEmpty ? 'Add Sports' : _drafts.map((d) => d.name).join(', ')),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryTextOffWhite,
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size(double.infinity, 46),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: UText(_error!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
              ),
            const FieldLabel('Session Name'),
            TextField(
              controller: _name,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration(sportDefaultName(_at)),
            ),
            const FieldLabel('Date', required: true),
            DateField(
                value: _at,
                onChanged: (d) => setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute))),
            const FieldLabel('Time'),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _pickTime,
              child: InputDecorator(
                decoration: healthDecoration('Select time').copyWith(
                  suffixIcon: !hasTime
                      ? null
                      : IconButton(
                          tooltip: AppStrings.tr('Clear time'),
                          icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                          onPressed: () => setState(() => _at = DateTime(_at.year, _at.month, _at.day)),
                        ),
                ),
                child: UText(hasTime ? fmtTime(_at) : 'Not set',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
              ),
            ),
            const FieldLabel('Session Duration'),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Total minutes', suffix: 'min'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: _toggleTimer,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 50),
                ),
                child: UText(_timer != null ? 'Stop  $timerText' : (_elapsed > 0 ? 'Resume Timer' : 'Start Timer')),
              ),
            ]),
            const SizedBox(height: 22),
            if (_drafts.isNotEmpty) const SectionLabel('Skills and Exercises'),
            for (final d in _drafts) ...[
              HealthCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(d.name,
                      style:
                          TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                  for (final kind in SportItemKind.values)
                    if (picked(d, kind).isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: UText(kind == SportItemKind.skill ? 'Skills' : 'Exercises',
                            style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5)),
                      ),
                      for (final i in picked(d, kind)) _entry(d, i),
                    ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _pickItems(d),
                    icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
                    label: const UText('Select skills and exercises'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 44)),
                  ),
                  if (_drafts.length > 1) ...[
                    const SizedBox(height: 12),
                    UText('Time spent on ${d.name} (optional)',
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: d.minutes,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                      decoration: healthDecoration('Minutes', suffix: 'min'),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 12),
            SessionItemsField(
                kind: SessionItemKind.rewards,
                selected: _rewards,
                onChanged: (v) => setState(() => _rewards = v)),
            const SizedBox(height: 10),
            SessionItemsField(
                kind: SessionItemKind.equipment,
                selected: _equipment,
                onChanged: (v) => setState(() => _equipment = v)),
            const FieldLabel('Notes'),
            TextField(
              controller: _notes,
              minLines: 3,
              maxLines: 6,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Add notes about this session...'),
            ),
            const FieldLabel('Photos and Videos'),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _addMedia,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const UText('Add Photos or Videos'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
            if (_media.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final n in _media)
                    InputChip(
                      label: UText(n, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5)),
                      backgroundColor: AppColors.cardsCarbon,
                      side: BorderSide(color: AppColors.cardBorder),
                      deleteIconColor: AppColors.secondaryTextStoneGrey,
                      onDeleted: () => setState(() => _media = [..._media]..remove(n)),
                    ),
                ]),
              ),
            const SizedBox(height: 18),
            SessionRatingField(value: _rating, onChanged: (r) => setState(() => _rating = r)),
          ],
        ),
      ),
    );
  }
}

/// Searchable, sport-scoped picker grouped into skills and exercises, with
/// creation in place so the form behind it is never lost.
class _ItemPickerSheet extends StatefulWidget {
  final String dogName;
  final String sportId;
  final String sportName;
  final Set<String> selected;
  const _ItemPickerSheet(
      {required this.dogName, required this.sportId, required this.sportName, required this.selected});

  @override
  State<_ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends State<_ItemPickerSheet> {
  final _search = TextEditingController();
  late final Set<String> _draft = {...widget.selected};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create(SportItemKind kind) async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
          builder: (_) => SportItemFormScreen(
              dogName: widget.dogName, sportId: widget.sportId, kind: kind, initialName: _search.text.trim())),
    );
    if (id != null && mounted) {
      setState(() {
        _draft.add(id);
        _search.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    final q = _search.text.trim().toLowerCase();
    final all = store.items(widget.dogName, widget.sportId);
    String parent(SportItem i) => i.skillId == null ? '' : store.item(widget.dogName, i.skillId!)?.name ?? '';
    final shown =
        all.where((i) => q.isEmpty || i.name.toLowerCase().contains(q) || parent(i).toLowerCase().contains(q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
            UText('${widget.sportName} · Skills & Exercises',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Search or create custom skill or exercise').copyWith(
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        tooltip: AppStrings.tr('Clear search'),
                        icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: UText(all.isEmpty ? 'Nothing added to this sport yet.' : 'No matching skills or exercises.',
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
              ),
            for (final kind in SportItemKind.values)
              for (final (n, i) in shown.where((i) => i.kind == kind).indexed) ...[
                if (n == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SectionLabel(kind == SportItemKind.skill ? 'Skills' : 'Exercises'),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primaryForestGreen,
                  checkColor: AppColors.primaryTextOffWhite,
                  title: UText(i.name, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                  subtitle: parent(i).isEmpty
                      ? null
                      : UText(parent(i), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                  secondary: IconButton(
                    tooltip: AppStrings.tr('Edit'),
                    icon: Icon(Icons.edit_outlined, size: 18, color: AppColors.secondaryTextStoneGrey),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SportItemFormScreen(
                                dogName: widget.dogName, sportId: widget.sportId, kind: i.kind, item: i)),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  value: _draft.contains(i.id),
                  onChanged: (v) => setState(() => v == true ? _draft.add(i.id) : _draft.remove(i.id)),
                ),
              ],
            const SizedBox(height: 8),
            Row(children: [
              for (final kind in SportItemKind.values) ...[
                if (kind == SportItemKind.exercise) const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _create(kind),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 46)),
                    child: UText(kind == SportItemKind.skill ? '+ Add Skill' : '+ Add Exercise'),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 10),
            PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(context, _draft)),
          ]),
        ),
      ),
    );
  }
}

/// Saved Sport Session Details. ⋮ → Edit | Export PDF | Delete.
class SportSessionDetailsScreen extends StatelessWidget {
  final String dogName;
  final String sessionId;
  const SportSessionDetailsScreen({super.key, required this.dogName, required this.sessionId});

  static TextStyle get _body => TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, height: 1.45);

  /// "Name · 3 reps · result" lines for one sport, split by kind.
  List<String> _lines(SportEntry e, SportItemKind kind) => [
        for (var k = 0; k < e.itemIds.length; k++)
          if ((SportStore.instance.item(dogName, e.itemIds[k])?.kind ?? SportItemKind.skill) == kind)
            [
              k < e.itemNames.length ? e.itemNames[k] : '',
              if (e.reps[e.itemIds[k]] != null) '${e.reps[e.itemIds[k]]} ${e.reps[e.itemIds[k]] == 1 ? 'rep' : 'reps'}',
              if ((e.results[e.itemIds[k]] ?? '').isNotEmpty) e.results[e.itemIds[k]]!,
            ].join(' · '),
      ];

  Future<void> _export(BuildContext context, SportSession s) async {
    final bytes = await buildRecordPdf(s.name, [
      ('Dog', dogName),
      ('Date', fmtDate(s.at)),
      if (s.at.hour != 0 || s.at.minute != 0) ('Time', fmtTime(s.at)),
      if (s.durationMinutes != null) ('Duration', sportDuration(s.durationMinutes!)),
      if (s.rating != null) ('Rating', s.rating!.label),
    ], [
      for (final e in s.entries)
        (
          e.minutes == null ? e.sportName : '${e.sportName} (${sportDuration(e.minutes!)})',
          [
            for (final l in _lines(e, SportItemKind.skill)) 'Skill: $l',
            for (final l in _lines(e, SportItemKind.exercise)) 'Exercise: $l',
          ],
        ),
      if (s.rewards.isNotEmpty) ('Rewards', [s.rewards.join(', ')]),
      if (s.equipment.isNotEmpty) ('Equipment', [s.equipment.join(', ')]),
      if (s.notes.isNotEmpty) ('Notes', [s.notes]),
    ]);
    if (!context.mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SessionPdfScreen(
                bytes: bytes, fileName: 'sport-session-${s.at.toIso8601String().substring(0, 10)}.pdf')));
  }

  @override
  Widget build(BuildContext context) {
    final store = SportStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.session(dogName, sessionId);
        if (s == null) return const HealthScaffold(title: 'Sport Session Details', body: SizedBox.shrink());

        Widget section(String title, Widget child) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SectionLabel(title), child]),
            );

        return HealthScaffold(
          title: 'Sport Session Details',
          nav: true,
          actions: [
            overflowButton(context, [
              MenuAction('Edit Session', Icons.edit_outlined, () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => SportRecordSessionScreen(dogName: dogName, session: s)));
              }),
              MenuAction('Export PDF / Share', Icons.ios_share_outlined, () => _export(context, s)),
              MenuAction('Delete Session', Icons.delete_outline, () async {
                final ok = await confirmDelete(context,
                    title: 'Delete session?',
                    message:
                        'This session will be permanently deleted and removed from every sport it was recorded under. This action cannot be undone.');
                if (!ok || !context.mounted) return;
                MediaStore.instance.unlinkRecord(dogName, 'sport:${s.id}');
                store.deleteSession(dogName, s.id);
                AppSnackbar.show(context, message: 'Session deleted', type: SnackbarType.success);
                Navigator.pop(context);
              }, destructive: true),
            ]),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              UText(s.name,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              UText(s.at.hour == 0 && s.at.minute == 0 ? fmtDate(s.at) : '${fmtDate(s.at)} · ${fmtTime(s.at)}',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
              if (s.durationMinutes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: UText('Duration: ${sportDuration(s.durationMinutes!)}',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                ),
              const SizedBox(height: 22),
              for (final e in s.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: HealthCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: UText(e.sportName,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                        if (e.minutes != null)
                          UText(sportDuration(e.minutes!),
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                      ]),
                      for (final kind in SportItemKind.values)
                        if (_lines(e, kind).isNotEmpty) ...[
                          const SizedBox(height: 10),
                          UText(kind == SportItemKind.skill ? 'Skills' : 'Exercises',
                              style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5)),
                          for (final l in _lines(e, kind))
                            Padding(padding: const EdgeInsets.only(top: 3), child: UText(l, style: _body)),
                        ],
                    ]),
                  ),
                ),
              if (s.rewards.isNotEmpty)
                section(SessionItemKind.rewards.usedTitle, UText(s.rewards.join(', '), style: _body)),
              if (s.equipment.isNotEmpty)
                section(SessionItemKind.equipment.usedTitle, UText(s.equipment.join(', '), style: _body)),
              if (s.notes.isNotEmpty) section('Notes', UText(s.notes, style: _body)),
              ListenableBuilder(
                listenable: MediaStore.instance,
                builder: (context, _) {
                  final linkedNames = [
                    for (final m in MediaStore.instance.items(dogName))
                      if (m.links.any((l) => l.key == 'sport:${s.id}')) m.name,
                  ];
                  final mergedMedia = <String>[
                    ...s.media,
                    for (final n in linkedNames)
                      if (!s.media.contains(n)) n,
                  ];
                  if (mergedMedia.isEmpty) return const SizedBox.shrink();
                  return section(
                    'Photos and Videos',
                    RecordMedia(dog: dogName, names: mergedMedia, linkKey: 'sport:${s.id}'),
                  );
                },
              ),
              if (s.rating != null) section('Session Rating', SessionRatingBadge(rating: s.rating)),
            ],
          ),
        );
      },
    );
  }
}

/// Sport Sessions History: all of the dog's sport sessions, or only those
/// involving one sport. Search by name, date range, newest/oldest.
class SportSessionsHistoryScreen extends StatefulWidget {
  final String dogName;
  final String? sportId;
  const SportSessionsHistoryScreen({super.key, required this.dogName, this.sportId});

  @override
  State<SportSessionsHistoryScreen> createState() => _SportSessionsHistoryScreenState();
}

class _SportSessionsHistoryScreenState extends State<SportSessionsHistoryScreen> {
  final _store = SportStore.instance;
  final _search = TextEditingController();
  String _period = 'Lifetime';
  bool _newest = true;
  String? _sportFilter; // global history only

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

  void _record() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SportRecordSessionScreen(dogName: widget.dogName, sportId: widget.sportId)),
      );

  @override
  Widget build(BuildContext context) {
    final all = _store.sessions(widget.dogName, sportId: widget.sportId);
    final q = _search.text.trim().toLowerCase();
    final from = periodStart(_period);
    bool matches(SportSession s) =>
        q.isEmpty ||
        [
          s.name,
          widget.dogName,
          for (final e in s.entries) ...[e.sportName, ...e.itemNames]
        ].any((t) => t.toLowerCase().contains(q));
    final sports = {
      for (final s in all)
        for (final e in s.entries) e.sportId: e.sportName
    };
    final list = all
        .where((s) =>
            matches(s) && (from == null || !s.at.isBefore(from)) && (_sportFilter == null || s.involves(_sportFilter!)))
        .toList();
    final hasDraft = _store.draft(widget.dogName) != null;
    if (!_newest) list.sort((a, b) => a.at.compareTo(b.at));

    return HealthScaffold(
      title: 'Sport Sessions',
      nav: true,
      bottom: all.isEmpty
          ? null
          : PrimaryButton(label: 'Record Sport Session', icon: UlvenikIcons.recordSession, onPressed: _record),
      body: all.isEmpty
          ? Center(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                if (hasDraft)
                  HealthCard(
                    onTap: _record,
                    child: Row(children: [
                      Expanded(
                        child: UText('Unfinished session. Tap to resume.',
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
                      ),
                      UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                    ]),
                  ),
                EmptyState(
                  icon: Icons.history,
                  title: 'No Sport Sessions Yet',
                  message: 'Start recording your dog’s sport training journey.',
                  actionLabel: hasDraft ? null : 'Record Sport Session',
                  onAction: _record,
                ),
              ]),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (hasDraft) ...[
                  HealthCard(
                    onTap: _record,
                    child: Row(children: [
                      Expanded(
                        child: UText('Unfinished session. Tap to resume.',
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
                      ),
                      UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _search,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Search sessions...').copyWith(
                    prefixIcon: Padding(
                      padding: EdgeInsets.all(12),
                      child: UlvenikIcon(UlvenikIcons.search, size: 20, color: AppColors.secondaryTextStoneGrey),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 4,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () async {
                        final p = await showPeriodSheet(context, _period);
                        if (p != null) setState(() => _period = p);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.cardsCarbon,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _period == 'Lifetime' ? AppColors.cardBorder : AppColors.primaryForestGreen),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          UlvenikIcon(UlvenikIcons.calendar, size: 15, color: AppColors.secondaryTextStoneGrey),
                          const SizedBox(width: 6),
                          Flexible(
                            child: UText('Date Range · $_period',
                                style: TextStyle(
                                    color: AppColors.primaryTextOffWhite, fontSize: 13, fontWeight: FontWeight.w500)),
                          ),
                        ]),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _newest = !_newest),
                      icon: AnimatedRotation(
                        turns: _newest ? 0 : 0.5,
                        duration: const Duration(milliseconds: 250),
                        child: UlvenikIcon(UlvenikIcons.sort, size: 16, color: AppColors.secondaryTextStoneGrey),
                      ),
                      label: UText(_newest ? 'Newest First' : 'Oldest First',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                    ),
                  ],
                ),
                if (widget.sportId == null && sports.length > 1) ...[
                  const SizedBox(height: 4),
                  ChoiceRow(
                    options: ['All Sports', ...sports.values],
                    value: sports[_sportFilter] ?? 'All Sports',
                    onChanged: (n) => setState(
                        () => _sportFilter = sports.entries.where((e) => e.value == n).map((e) => e.key).firstOrNull),
                  ),
                ],
                const SizedBox(height: 8),
                if (q.isNotEmpty) const SectionLabel('Search Results'),
                if (list.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: UText('No matching sessions.',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                    ),
                  ),
                for (final s in list) ...[
                  HealthCard(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => SportSessionDetailsScreen(dogName: widget.dogName, sessionId: s.id)),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          UText(s.name,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          UText(
                            fmtDate(s.at) + (s.durationMinutes == null ? '' : ' · ${sportDuration(s.durationMinutes!)}'),
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5),
                          ),
                          const SizedBox(height: 2),
                          UText(s.entries.map((e) => e.sportName).join(' · '),
                              style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5)),
                        ]),
                      ),
                      UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                    ]),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}
