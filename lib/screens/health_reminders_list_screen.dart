import 'package:flutter/material.dart';
import '../data/health_store.dart';
import '../theme/app_colors.dart';
import '../widgets/action_menu.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/reminder_schedule_fields.dart';
import '../widgets/ulvenik_icon.dart';
import '../l10n/app_strings.dart';

String reminderWhen(HealthReminder r) {
  if (r.reminderTimes.isNotEmpty) {
    return '${fmtDate(r.due)} · ${r.reminderTimes.join(', ')}';
  }
  return fmtDate(r.due) + (r.hasTime ? ' · ${fmtTime(r.due)}' : '');
}

Widget reminderIcon(HealthReminder r, {double size = 20}) => r.type == ReminderType.vetAppointment
    ? Icon(Icons.medical_services_outlined, size: size, color: kHealthGreen)
    : UlvenikIcon(UlvenikIcons.notifications, size: size, color: kHealthGreen);

Future<void> openReminder(BuildContext context, String dogName, HealthReminder r) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HealthReminderDetailsScreen(dogName: dogName, reminderId: r.id)),
    );

/// Health Reminders for one dog: upcoming (soonest first), overdue and
/// completed history, with Add Reminder.
class HealthRemindersListScreen extends StatelessWidget {
  final String dogName;
  const HealthRemindersListScreen({super.key, required this.dogName});

  @override
  Widget build(BuildContext context) {
    final store = HealthStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final up = store.upcoming(dogName);
        final over = store.overdue(dogName);
        final done = store.completed(dogName);
        final empty = up.isEmpty && over.isEmpty && done.isEmpty;

        Widget tile(HealthReminder r, {bool muted = false}) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HealthCard(
                onTap: () => openReminder(context, dogName, r),
                child: Row(children: [
                  reminderIcon(r, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(r.title,
                          style: TextStyle(
                              color: muted ? AppColors.secondaryTextStoneGrey : AppColors.primaryTextOffWhite,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              decoration: r.completed ? TextDecoration.lineThrough : null)),
                      const SizedBox(height: 2),
                      UText('${r.type.label} · ${reminderWhen(r)}${r.repeat == 'None' ? '' : ' · ${r.repeat}'}',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                    ]),
                  ),
                  UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                ]),
              ),
            );

        return HealthScaffold(
          title: 'Health Reminders',
          nav: true,
          bottom: empty
              ? null
              : PrimaryButton(
                  label: 'Add Reminder',
                  icon: UlvenikIcons.add,
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => HealthReminderForm(dogName: dogName))),
                ),
          body: empty
              ? Center(
                  child: EmptyState(
                    icon: Icons.notifications_none,
                    title: 'No Health Reminders Yet',
                    message: 'Add a reminder for an appointment, treatment or dose.',
                    actionLabel: 'Add Reminder',
                    onAction: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => HealthReminderForm(dogName: dogName))),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    const SectionLabel('Upcoming Reminders'),
                    if (up.isEmpty)
                      Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: UText('Nothing upcoming.',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                      ),
                    for (final r in up) tile(r),
                    if (over.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const SectionLabel('Overdue'),
                      for (final r in over) tile(r),
                    ],
                    if (done.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const SectionLabel('Completed Reminders'),
                      for (final r in done) tile(r, muted: true),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// Dedicated detail view for a single [HealthReminder], with overdue / next-due
/// context, linked health record, notification lead time, and actions.
class HealthReminderDetailsScreen extends StatelessWidget {
  final String dogName;
  final String reminderId;
  const HealthReminderDetailsScreen({super.key, required this.dogName, required this.reminderId});

  String _statusLabel(HealthReminder r) {
    if (r.completed) return 'Completed';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(r.due.year, r.due.month, r.due.day);
    final isOverdue = r.hasTime ? r.due.isBefore(now) : dueDay.isBefore(today);
    if (isOverdue) return 'Overdue';
    if (dueDay == today) return 'Due Today';
    return 'Upcoming';
  }

  Color _statusColor(String status) => switch (status) {
        'Overdue' => Colors.redAccent,
        'Due Today' => Colors.amber,
        'Completed' => AppColors.secondaryTextStoneGrey,
        _ => kHealthGreen,
      };

  @override
  Widget build(BuildContext context) {
    final store = HealthStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final r = store.reminders(dogName).where((x) => x.id == reminderId).firstOrNull;
        if (r == null) {
          return HealthScaffold(
            title: 'Reminder Details',
            nav: true,
            body: Center(
              child: UText('Reminder not found.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14.5)),
            ),
          );
        }
        final status = _statusLabel(r);
        final statusColor = _statusColor(status);
        final linkedLog = r.linkedRecordId == null
            ? null
            : store.allLogs(dogName).where((l) => l.id == r.linkedRecordId).firstOrNull;
        final linkedLabel = linkedLog != null
            ? '${linkedLog.title.isEmpty ? linkedLog.area : linkedLog.title} (${linkedLog.area} · ${fmtDate(linkedLog.date)})'
            : (r.linkedRecord ?? 'None');

        return HealthScaffold(
          title: 'Reminder Details',
          nav: true,
          actions: [
            PopupMenuButton<String>(
              color: AppColors.cardsCarbon,
              icon: Icon(Icons.more_vert, color: AppColors.primaryTextOffWhite),
              onSelected: (v) async {
                if (v == 'edit') {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => HealthReminderForm(dogName: dogName, entry: r)),
                  );
                } else if (v == 'toggle') {
                  r.completed = !r.completed;
                  store.saveReminder(dogName, r);
                  AppSnackbar.show(context,
                      message: r.completed ? 'Reminder marked as completed' : 'Reminder marked as upcoming',
                      type: SnackbarType.success);
                } else if (v == 'delete') {
                  final ok = await confirmDelete(context,
                      title: 'Delete reminder?', message: 'This reminder will be permanently deleted.');
                  if (!ok || !context.mounted) return;
                  store.deleteReminder(dogName, r.id);
                  AppSnackbar.show(context, message: 'Reminder deleted', type: SnackbarType.success);
                  Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'edit',
                    child: UText('Edit Reminder', style: TextStyle(color: AppColors.primaryTextOffWhite))),
                PopupMenuItem(
                    value: 'toggle',
                    child: UText(r.completed ? 'Mark as Upcoming' : 'Mark as Completed',
                        style: TextStyle(color: AppColors.primaryTextOffWhite))),
                PopupMenuItem(
                    value: 'delete',
                    child: UText('Delete Reminder', style: TextStyle(color: AppColors.destructiveText))),
              ],
            ),
          ],
          bottom: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    r.completed = !r.completed;
                    store.saveReminder(dogName, r);
                    AppSnackbar.show(context,
                        message: r.completed ? 'Reminder marked as completed' : 'Reminder restored',
                        type: SnackbarType.success);
                  },
                  icon: Icon(r.completed ? Icons.refresh : Icons.check_circle_outline, color: kHealthGreen),
                  label: UText(r.completed ? 'Mark Upcoming' : 'Mark Completed',
                      style: TextStyle(color: kHealthGreen, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: kHealthGreen),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  label: 'Edit Reminder',
                  icon: UlvenikIcons.edit,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => HealthReminderForm(dogName: dogName, entry: r)),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              HealthCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        reminderIcon(r, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: UText(r.title,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w700)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                          ),
                          child: UText(status,
                              style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _detailRow('Category', r.type.label),
                    _detailRow('Next Due', reminderWhen(r)),
                    _detailRow('Schedule', r.scheduleSummary),
                    _detailRow('Notifications', r.notifyDisplayLabel),
                    _detailRow('Linked Record', linkedLabel),
                    if (r.notes.isNotEmpty) _detailRow('Notes', r.notes),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: UText(label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
            ),
            Expanded(
              child: UText(value, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14)),
            ),
          ],
        ),
      );
}

class HealthReminderForm extends StatefulWidget {
  final String dogName;
  final HealthReminder? entry;
  const HealthReminderForm({super.key, required this.dogName, this.entry});

  @override
  State<HealthReminderForm> createState() => _HealthReminderFormState();
}

class _HealthReminderFormState extends State<HealthReminderForm> {
  late final _title = TextEditingController(text: widget.entry?.title ?? '');
  late final _notes = TextEditingController(text: widget.entry?.notes ?? '');
  late DateTime? _date = widget.entry?.due;
  late List<String> _times = List<String>.from(widget.entry?.reminderTimes ?? const []);
  late ReminderType _type = widget.entry?.type ?? ReminderType.other;
  late String _repeat = widget.entry?.repeat ?? 'None';
  late int _customInterval = widget.entry?.customInterval ?? 1;
  late String _customUnit = widget.entry?.customUnit ?? 'Days';
  late List<int> _customWeekdays = List<int>.from(widget.entry?.customWeekdays ?? const []);
  late DateTime? _endDate = widget.entry?.repeatEndDate;
  late String? _linkedId = widget.entry?.linkedRecordId;
  late String? _linkedLabel = widget.entry?.linkedRecord;
  late bool _notifyOn = widget.entry?.notify != null;
  late String _notify = widget.entry?.notify ?? 'At Scheduled Time';
  late int _customNotifyAmount = widget.entry?.customNotifyAmount ?? 15;
  late String _customNotifyUnit = widget.entry?.customNotifyUnit ?? 'Minutes';
  String? _titleError;
  String? _dateError;
  String? _endDateError;
  String? _customNotifyError;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickLinkedRecord() async {
    final store = HealthStore.instance;
    final logs = store.allLogs(widget.dogName);
    final queryCtrl = TextEditingController();
    final picked = await showModalBottomSheet<({String? id, String? label})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = queryCtrl.text.trim().toLowerCase();
          final filtered = logs.where((l) {
            if (q.isEmpty) return true;
            return l.title.toLowerCase().contains(q) || l.area.toLowerCase().contains(q);
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UText('Select Linked Health Record',
                      style: TextStyle(
                          color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: queryCtrl,
                    onChanged: (_) => setSheet(() {}),
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                    decoration: healthDecoration('Search records by name or category...'),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: UText('None (Unlinked)',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
                          onTap: () => Navigator.pop(ctx, (id: null, label: null)),
                        ),
                        for (final l in filtered)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: UText(l.title.isEmpty ? l.area : l.title,
                                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
                            subtitle: UText('${l.area} · ${fmtDate(l.date)}',
                                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                            trailing: _linkedId == l.id ? Icon(Icons.check, color: kHealthGreen) : null,
                            onTap: () => Navigator.pop(
                              ctx,
                              (id: l.id, label: '${l.title.isEmpty ? l.area : l.title} (${l.area} · ${fmtDate(l.date)})'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    queryCtrl.dispose();
    if (picked != null && mounted) {
      setState(() {
        _linkedId = picked.id;
        _linkedLabel = picked.label;
      });
    }
  }

  void _save() {
    if (_saving) return;
    final startDay = _date == null ? null : DateTime(_date!.year, _date!.month, _date!.day);
    final endDay = _endDate == null ? null : DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Please enter a reminder title.' : null;
      _dateError = _date == null ? 'Please choose a date.' : null;
      _endDateError = (_repeat != 'None' && startDay != null && endDay != null && endDay.isBefore(startDay))
          ? 'End date cannot be earlier than the start date.'
          : null;
      _customNotifyError = (_notifyOn && _notify == 'Custom' && _customNotifyAmount <= 0)
          ? 'Enter > 0'
          : null;
    });
    if (_titleError != null || _dateError != null || _endDateError != null || _customNotifyError != null) return;
    _saving = true;
    final d = _date!;
    DateTime due = d;
    bool hasTime = false;
    if (_times.isNotEmpty) {
      final parts = _times.first.split(':');
      final hh = int.tryParse(parts[0]) ?? 0;
      final mm = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      due = DateTime(d.year, d.month, d.day, hh, mm);
      hasTime = true;
    }
    final store = HealthStore.instance;
    store.saveReminder(
      widget.dogName,
      HealthReminder(
        id: widget.entry?.id ?? store.newId(),
        title: _title.text.trim(),
        due: due,
        hasTime: hasTime,
        reminderTimes: _times,
        type: _type,
        repeat: _repeat,
        repeatEndDate: _repeat == 'None' ? null : _endDate,
        customInterval: _customInterval,
        customUnit: _customUnit,
        customWeekdays: _customWeekdays,
        linkedRecord: _linkedLabel,
        linkedRecordId: _linkedId,
        notes: _notes.text.trim(),
        notify: _notifyOn ? _notify : null,
        customNotifyAmount: (_notifyOn && _notify == 'Custom') ? _customNotifyAmount : null,
        customNotifyUnit: (_notifyOn && _notify == 'Custom') ? _customNotifyUnit : null,
        completed: widget.entry?.completed ?? false,
      ),
    );
    AppSnackbar.show(context, message: 'Reminder saved', type: SnackbarType.success);
    Navigator.pop(context);
  }

  Future<void> _complete() async {
    final e = widget.entry!;
    e.completed = !e.completed;
    HealthStore.instance.saveReminder(widget.dogName, e);
    AppSnackbar.show(context,
        message: e.completed ? 'Reminder marked as completed' : 'Reminder restored', type: SnackbarType.success);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context,
        title: 'Delete reminder?', message: 'This reminder will be permanently deleted.');
    if (!ok || !mounted) return;
    HealthStore.instance.deleteReminder(widget.dogName, widget.entry!.id);
    AppSnackbar.show(context, message: 'Reminder deleted', type: SnackbarType.success);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.entry != null;
    return HealthScaffold(
      title: editing ? 'Edit Reminder' : 'Add Reminder',
      actions: [
        if (editing)
          PopupMenuButton<String>(
            color: AppColors.cardsCarbon,
            icon: Icon(Icons.more_vert, color: AppColors.primaryTextOffWhite),
            onSelected: (v) => v == 'done' ? _complete() : _delete(),
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'done',
                  child: UText(widget.entry!.completed ? 'Mark as Upcoming' : 'Mark as Completed',
                      style: TextStyle(color: AppColors.primaryTextOffWhite))),
              PopupMenuItem(
                  value: 'delete', child: UText('Delete Reminder', style: TextStyle(color: AppColors.destructiveText))),
            ],
          ),
      ],
      bottom: PrimaryButton(label: 'Save', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const FieldLabel('Reminder Title', required: true),
          TextField(
            controller: _title,
            onChanged: (_) => _titleError == null ? null : setState(() => _titleError = null),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('e.g. Booster vaccination', error: _titleError),
          ),
          const FieldLabel('Date', required: true),
          DateField(
            value: _date,
            error: _dateError,
            onChanged: (d) => setState(() {
              _date = d;
              _dateError = null;
              _endDateError = null;
            }),
          ),
          const FieldLabel('Type', required: true),
          ChoiceRow(
            options: [for (final t in ReminderType.values) t.label],
            value: _type.label,
            onChanged: (v) => setState(() => _type = ReminderType.values.firstWhere((t) => t.label == v)),
          ),
          ReminderScheduleFields(
            startDate: _date,
            times: _times,
            onTimesChanged: (v) => setState(() => _times = v),
            repeat: _repeat,
            onRepeatChanged: (v) => setState(() {
              _repeat = v;
              if (v == 'None') _endDateError = null;
            }),
            customInterval: _customInterval,
            onCustomIntervalChanged: (v) => setState(() => _customInterval = v),
            customUnit: _customUnit,
            onCustomUnitChanged: (v) => setState(() => _customUnit = v),
            customWeekdays: _customWeekdays,
            onCustomWeekdaysChanged: (v) => setState(() => _customWeekdays = v),
            endDate: _endDate,
            onEndDateChanged: (d) => setState(() {
              _endDate = d;
              _endDateError = null;
            }),
            endDateError: _endDateError,
            notifyOn: _notifyOn,
            onNotifyOnChanged: (v) => setState(() => _notifyOn = v),
            notifyChoice: _notify,
            onNotifyChoiceChanged: (v) => setState(() {
              _notify = v;
              _customNotifyError = null;
            }),
            customNotifyAmount: _customNotifyAmount,
            onCustomNotifyAmountChanged: (v) => setState(() {
              _customNotifyAmount = v;
              _customNotifyError = null;
            }),
            customNotifyUnit: _customNotifyUnit,
            onCustomNotifyUnitChanged: (v) => setState(() => _customNotifyUnit = v),
            customNotifyError: _customNotifyError,
          ),
          const FieldLabel('Linked Health Record'),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _pickLinkedRecord,
            child: InputDecorator(
              decoration: healthDecoration('Select linked health record (optional)'),
              child: Row(
                children: [
                  Expanded(
                    child: UText(
                      _linkedLabel ?? 'None (Tap to link a health record)',
                      style: TextStyle(
                        color: _linkedLabel == null
                            ? AppColors.secondaryTextStoneGrey
                            : AppColors.primaryTextOffWhite,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  if (_linkedLabel != null)
                    GestureDetector(
                      onTap: () => setState(() {
                        _linkedId = null;
                        _linkedLabel = null;
                      }),
                      child: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                    )
                  else
                    Icon(Icons.chevron_right, size: 20, color: AppColors.secondaryTextStoneGrey),
                ],
              ),
            ),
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
    );
  }
}
