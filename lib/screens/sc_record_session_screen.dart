import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/media_store.dart';
import '../data/sc_store.dart';
import '../theme/app_colors.dart';
import '../widgets/action_menu.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/media_thumb.dart';
import '../widgets/session_items_picker.dart';
import '../widgets/session_rating.dart';
import '../widgets/ulvenik_icon.dart';
import 'media_links.dart';
import 'sc_activity_form_screen.dart';
import 'session_templates_new.dart';
import 'sc_session_details_screen.dart';
import '../l10n/app_strings.dart';

String scDefaultName(DateTime d) => 'S&C Session · ${fmtDate(d)}';

/// Record S&C Session (also used to edit one). Several activities can go in
/// one session; each shows its own optional measurement fields. One session is
/// saved, never one per activity.
class SCRecordSessionScreen extends StatefulWidget {
  final String dogName;
  final String? activityId; // preselected
  final List<String>? presetActivityIds; // from a template
  final List<String>? presetRewards;
  final List<String>? presetEquipment;
  final String? presetTitle;
  final int? presetTargetMinutes;
  final String? templateId;
  final String? planNote; // template plan, shown apart from Notes
  final SCSession? session; // when editing
  const SCRecordSessionScreen({
    super.key,
    required this.dogName,
    this.activityId,
    this.session,
    this.presetActivityIds,
    this.presetRewards,
    this.presetEquipment,
    this.presetTitle,
    this.presetTargetMinutes,
    this.templateId,
    this.planNote,
  });

  @override
  State<SCRecordSessionScreen> createState() => _SCRecordSessionScreenState();
}

class _EntryDraft {
  final String activityId;
  final String name;
  final Map<SCMeasure, TextEditingController> ctrls;
  final Map<SCMeasure, String> units;
  _EntryDraft(this.activityId, this.name, this.ctrls, this.units);
}

class _SCRecordSessionScreenState extends State<SCRecordSessionScreen> {
  final _store = SCStore.instance;
  late final _name = TextEditingController(text: widget.session?.name ?? widget.presetTitle ?? '');
  late final _notes = TextEditingController(text: widget.session?.notes ?? '');
  final _hours = TextEditingController();
  final _minutes = TextEditingController();
  final _secs = TextEditingController();
  late DateTime _at = widget.session?.at ?? DateTime.now();
  late List<String> _rewards = [...?widget.session?.rewards];
  late List<String> _equipment = [...?widget.session?.equipment];
  late List<String> _media = [...?widget.session?.media];
  final Map<String, MediaFile> _mediaFiles = {};
  late SessionRating? _rating = widget.session?.rating;
  final List<_EntryDraft> _entries = [];
  String? _error;
  bool _saving = false;

  Timer? _timer;
  int _seconds = 0;
  bool _timing = false; // running or paused

  int? get _enteredSeconds {
    int read(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
    final total = read(_hours) * 3600 + read(_minutes) * 60 + read(_secs);
    return total > 0 ? total : null;
  }

  void _setDuration(int? total) {
    final t = total ?? 0;
    _hours.text = t >= 3600 ? '${t ~/ 3600}' : '';
    _minutes.text = t >= 60 ? '${t % 3600 ~/ 60}' : '';
    _secs.text = t % 60 > 0 ? '${t % 60}' : '';
  }

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    _setDuration(s?.durationSeconds);
    if (s != null) {
      for (final e in s.entries) {
        _entries.add(_EntryDraft(
          e.activityId,
          e.activityName,
          {for (final en in e.values.entries) en.key: TextEditingController(text: _num(en.value.value))},
          {for (final en in e.values.entries) en.key: en.value.unit},
        ));
        // measurements the activity tracks now but this session didn't record
        final a = _store.activity(widget.dogName, e.activityId);
        for (final m in a?.measures ?? <SCMeasure>{}) {
          _entries.last.ctrls.putIfAbsent(m, () => TextEditingController());
          _entries.last.units.putIfAbsent(m, () => a!.units[m] ?? '');
        }
      }
    } else if (widget.presetActivityIds != null) {
      for (final id in widget.presetActivityIds!) {
        final a = _store.activity(widget.dogName, id);
        if (a != null && !a.archived && !a.deleted) _entries.add(_draftFor(a));
      }
      _rewards = [...?widget.presetRewards];
      _equipment = [...?widget.presetEquipment];
    } else if (widget.activityId != null) {
      final a = _store.activity(widget.dogName, widget.activityId!);
      if (a != null) _entries.add(_draftFor(a));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _notes.dispose();
    _hours.dispose();
    _minutes.dispose();
    _secs.dispose();
    for (final e in _entries) {
      for (final c in e.ctrls.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  _EntryDraft _draftFor(SCActivity a) => _EntryDraft(
        a.id,
        a.name,
        {for (final m in a.measures) m: TextEditingController()},
        {for (final m in a.measures) m: a.units[m] ?? ''},
      );

  Future<void> _pickActivities() async {
    final all = _store.activities(widget.dogName);
    if (all.isEmpty) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => SCActivityFormScreen(dogName: widget.dogName)));
      return;
    }
    final chosen = {for (final e in _entries) e.activityId};
    // Kept outside the builder: a redraw must not reset the choice.
    final draft = {...chosen};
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
                UText('Select Activities',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final a in all)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.primaryForestGreen,
                    checkColor: AppColors.primaryTextOffWhite,
                    title: UText(a.name, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                    value: draft.contains(a.id),
                    onChanged: (v) => setSheet(() => v == true ? draft.add(a.id) : draft.remove(a.id)),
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
      _entries.removeWhere((e) {
        final drop = !result.contains(e.activityId);
        if (drop) {
          for (final c in e.ctrls.values) {
            c.dispose();
          }
        }
        return drop;
      });
      for (final id in result) {
        if (_entries.any((e) => e.activityId == id)) continue;
        final a = _store.activity(widget.dogName, id);
        if (a != null) _entries.add(_draftFor(a));
      }
      _error = null;
    });
  }

  void _tick() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _seconds++));
  }

  void _startTimer() {
    _seconds = 0;
    _tick();
    setState(() => _timing = true);
  }

  void _pauseOrResume() {
    if (_timer != null) {
      _timer!.cancel();
      _timer = null;
    } else {
      _tick();
    }
    setState(() {});
  }

  /// Leaves whatever duration was already entered untouched.
  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    setState(() => _timing = false);
  }

  Future<void> _stopTimer() async {
    final elapsed = _seconds;
    _cancelTimer();
    if (elapsed == 0) return;
    final entered = _enteredSeconds;
    if (entered != null && entered != elapsed) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardsCarbon,
          title: UText('Replace duration?', style: TextStyle(color: AppColors.primaryTextOffWhite)),
          content: UText(
              'You entered ${scDurationSeconds(entered)}. The timer recorded ${scDurationSeconds(elapsed)}.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const UText('Keep entered')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const UText('Use timer')),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() => _setDuration(elapsed));
  }

  Future<void> _pickTime() async {
    final t = await pickTime24(context, TimeOfDay.fromDateTime(_at));
    if (t != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
  }

  Future<void> _captureDirect({required bool video}) async {
    try {
      final picker = ImagePicker();
      final f = video
          ? await picker.pickVideo(source: ImageSource.camera)
          : await picker.pickImage(source: ImageSource.camera);
      if (f == null || !mounted) return;
      await _attachPickedMedia([MediaFile(f.name, f.path, await f.length())]);
    } catch (_) {
      if (mounted) {
        AppSnackbar.show(context,
            message: 'Camera isn’t available', type: SnackbarType.error);
      }
    }
  }

  /// Choose existing photos or videos from the gallery.
  Future<void> _addMedia() async {
    var r = <MediaFile>[];
    try {
      r = await pickMediaFiles(type: FileType.media);
    } catch (_) {
      if (mounted) {
        AppSnackbar.show(context,
            message: 'Couldn’t add that file', type: SnackbarType.error);
      }
      return;
    }
    await _attachPickedMedia(r);
  }

  Future<void> _attachPickedMedia(List<MediaFile> r) async {
    if (r.isEmpty) return;
    var rejected = 0;
    final kept = <MediaFile>[];
    for (final f in r) {
      if (await isPhotoOrVideo(f)) {
        kept.add(await keepMediaFile(f));
      } else {
        rejected++;
      }
    }
    if (!mounted) return;
    if (rejected > 0) {
      AppSnackbar.show(context,
          message: 'Only photos and videos can be attached', type: SnackbarType.error);
    }
    setState(() {
      for (final f in kept) {
        _mediaFiles[f.name] = f;
      }
      _media = {..._media, ...kept.map((f) => f.name)}.toList();
    });
  }

  /// Thumbnail for an attachment, whether just picked or already saved.
  Widget _thumb(String name) {
    final picked = _mediaFiles[name];
    final saved = MediaStore.instance.items(widget.dogName).where((i) => i.name == name).firstOrNull;
    return MediaThumb(
      type: saved?.type ?? mediaTypeFor(name),
      path: picked?.path ?? saved?.path,
      url: saved?.remoteUrl,
      size: 28,
    );
  }

  void _save() {
    if (_saving) return;
    if (_entries.isEmpty) {
      setState(() => _error = 'Add at least one activity.');
      return;
    }
    _timer?.cancel();
    _saving = true;
    final entries = <SCEntry>[];
    for (final e in _entries) {
      final values = <SCMeasure, SCValue>{};
      e.ctrls.forEach((m, c) {
        final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
        if (v != null) values[m] = SCValue(v, e.units[m] ?? '');
      });
      entries.add(SCEntry(e.activityId, e.name, values));
    }
    final name = _name.text.trim().isEmpty ? scDefaultName(_at) : _name.text.trim();
    // Saving while the timer runs keeps a typed duration, else the elapsed time.
    final dur = _enteredSeconds ?? (_timing && _seconds > 0 ? _seconds : null);
    final removed = [...?widget.session?.media].where((n) => !_media.contains(n)).toList();
    final s = widget.session ?? SCSession(id: _store.newId(), name: name, at: _at);
    s
      ..name = name
      ..at = _at
      ..durationSeconds = dur
      ..entries = entries
      ..rewards = _rewards
      ..equipment = _equipment
      ..notes = _notes.text.trim()
      ..media = _media
      ..rating = _rating;
    _store.saveSession(widget.dogName, s);
    for (final item in MediaStore.instance.items(widget.dogName)) {
      if (removed.contains(item.name)) MediaStore.instance.unlink(item, 'sc:${s.id}');
    }
    if (widget.templateId != null && widget.session == null) TemplateStore.instance.markUsed(widget.templateId!);
    MediaStore.instance.attach(widget.dogName,
        [for (final n in _media) if (_mediaFiles[n] != null) _mediaFiles[n]!], MediaLinks.sc(widget.dogName, s.id),
        mediaDate: _at);
    AppSnackbar.show(context, message: 'S&C session saved', type: SnackbarType.success);
    if (widget.session != null) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SCSessionDetailsScreen(dogName: widget.dogName, sessionId: s.id)),
      );
    }
  }

  Widget _durationField(TextEditingController c, String unit) => Expanded(
        child: TextField(
          key: ValueKey('duration-$unit'),
          controller: c,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
          // suffixIcon stays visible on an empty field; suffixText does not.
          decoration: healthDecoration('0').copyWith(
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: UText(unit, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
            ),
            suffixIconConstraints: const BoxConstraints(),
          ),
        ),
      );

  Widget _timerButton(String label, VoidCallback onPressed) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryTextOffWhite,
          side: BorderSide(color: AppColors.cardBorder),
          minimumSize: const Size(0, 44),
        ),
        child: UText(label),
      );

  Widget _numberField(_EntryDraft e, SCMeasure m) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: UText('${context.tr(m.label)} (${context.tr('optional')})',
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
      ),
      TextField(
        controller: e.ctrls[m],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
        decoration: healthDecoration('Enter ${m.label.toLowerCase()}', suffix: (e.units[m] ?? '').isEmpty ? null : e.units[m]),
      ),
      if (m.units.isNotEmpty) ...[
        const SizedBox(height: 8),
        ChoiceRow(
          options: m.units,
          value: (e.units[m] ?? '').isEmpty ? null : e.units[m],
          onChanged: (u) => setState(() => e.units[m] = u),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final timerText =
        '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
    return HealthScaffold(
      title: widget.session == null ? 'Record S&C Session' : 'Edit Session',
      bottom: PrimaryButton(label: widget.session == null ? 'Save S&C Session' : 'Save Changes', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if ((widget.planNote ?? '').trim().isNotEmpty || widget.presetTargetMinutes != null) ...[
            HealthCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.presetTargetMinutes != null) ...[
                  UText('Target duration: ${widget.presetTargetMinutes} min',
                      style: TextStyle(color: AppColors.secondarySage, fontSize: 13, fontWeight: FontWeight.w600)),
                  if ((widget.planNote ?? '').trim().isNotEmpty) const SizedBox(height: 6),
                ],
                if ((widget.planNote ?? '').trim().isNotEmpty) ...[
                  UText('Session plan', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  UText(widget.planNote!, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, height: 1.4)),
                ],
              ]),
            ),
            const SizedBox(height: 6),
          ],
          const FieldLabel('Session Name'),
          TextField(
            controller: _name,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration(scDefaultName(_at)),
          ),
          const FieldLabel('Date', required: true),
          DateField(value: _at, onChanged: (d) => setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute))),
          const FieldLabel('Time'),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _pickTime,
            child: InputDecorator(
              decoration: healthDecoration('Select time').copyWith(
                suffixIcon: Icon(Icons.access_time, size: 18, color: AppColors.secondaryTextStoneGrey),
              ),
              child: UText(fmtTime(_at),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
            ),
          ),
          const FieldLabel('Session Duration'),
          Row(children: [
            _durationField(_hours, 'h'),
            const SizedBox(width: 8),
            _durationField(_minutes, 'min'),
            const SizedBox(width: 8),
            _durationField(_secs, 'sec'),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (!_timing)
              _timerButton('Start Timer', _startTimer)
            else ...[
              UText(timerText,
                  style: TextStyle(
                      color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              _timerButton(_timer != null ? 'Pause' : 'Resume', _pauseOrResume),
              _timerButton('Stop', _stopTimer),
              _timerButton('Cancel Timer', _cancelTimer),
            ],
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _captureDirect(video: true),
                icon: const Icon(Icons.videocam_outlined, size: 18),
                label: const UText('Record Video'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _captureDirect(video: false),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const UText('Take Photo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 22),
          const SectionLabel('Activities'),
          if (_entries.isEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: UText('Choose the activities you did in this session.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
            ),
          for (final e in _entries) ...[
            HealthCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText(e.name,
                    style: TextStyle(
                        color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                for (final m in SCMeasure.values)
                  if (e.ctrls.containsKey(m)) _numberField(e, m),
                if (e.ctrls.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: UText('No measurements set for this activity.',
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            onPressed: _pickActivities,
            icon: const UlvenikIcon(UlvenikIcons.add, size: 18),
            label: UText(_entries.isEmpty ? 'Add Activities' : 'Add / Change Activities'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryTextOffWhite,
              side: BorderSide(color: AppColors.cardBorder),
              minimumSize: const Size(0, 46),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(_error!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
          const SizedBox(height: 22),
          SessionItemsField(kind: SessionItemKind.rewards, selected: _rewards, onChanged: (v) => setState(() => _rewards = v)),
          const SizedBox(height: 10),
          SessionItemsField(kind: SessionItemKind.equipment, selected: _equipment, onChanged: (v) => setState(() => _equipment = v)),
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
                    avatar: _thumb(n),
                    label: UText(
                      mediaTypeFor(n) == MediaType.video ? 'Video' : 'Photo',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5),
                    ),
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
    );
  }
}
