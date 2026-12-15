import 'package:flutter/material.dart';
import '../data/sample_data.dart';
import '../data/goals_store.dart';
import '../data/sc_store.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/animated_progress_bar.dart';
import '../widgets/custom_snackbar.dart';
import '../theme/app_colors.dart';
import 'create_goal_screen.dart';
import 'sc_session_details_screen.dart';
import 'training_screen.dart';
import 'training_session_screen.dart';
import '../l10n/app_strings.dart';

/// Goal Details (Dogs & Goals handover, section 06).
///
/// Shows category, priority (only if chosen), name, status, Automatic /
/// Manual, progress, due date and description/notes only when provided.
/// Three-dot menu: Edit Goal, Mark as Completed, Archive Goal, Delete Goal.
/// Automatic goals offer View Linked Sessions; manual goals Update Progress.
/// Archive / Delete have no approved icon yet, so they are text-only.
class GoalDetailsScreen extends StatefulWidget {
  final GoalInfo goal;

  GoalDetailsScreen({
    super.key,
    String title = 'Complete 20 Recall Sessions',
    String category = 'Training',
    String targetText = 'Sessions',
    int current = 14,
    int total = 20,
    bool isAutomatic = true,
    String? priority,
  }) : goal = GoalInfo(
          id: 'preview',
          dogName: 'Murphy',
          title: title,
          category: _titleCase(category),
          tracking: isAutomatic ? GoalTracking.automatic : GoalTracking.manual,
          targetUnit: total > 0 ? targetText : null,
          targetValue: total > 0 ? total : null,
          current: current,
          priority: priority,
        );

  const GoalDetailsScreen.fromGoal(this.goal, {super.key});

  static String _titleCase(String s) {
    if (s.toUpperCase() == 'S&C') return 'S&C';
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  @override
  State<GoalDetailsScreen> createState() => _GoalDetailsScreenState();
}

class _GoalDetailsScreenState extends State<GoalDetailsScreen> {
  GoalStatus get _status => widget.goal.status;
  num get _current => widget.goal.current;
  final List<String> _updates = [];

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  GoalInfo get g => widget.goal;
  bool get _automatic => g.tracking == GoalTracking.automatic;
  double? get _progress => g.isMeasurable ? (_current / g.targetValue!).clamp(0, 1).toDouble() : null;
  String _fmt(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  // ── Menu actions ────────────────────────────────────────────────────────
  void _openMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.edit, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Edit Goal', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => CreateGoalScreen(editGoal: g)));
              },
            ),
            if (_status != GoalStatus.completed)
              ListTile(
                leading: UlvenikIcon(UlvenikIcons.completed, size: 22, color: AppColors.primaryTextOffWhite),
                title: UText('Mark as Completed', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => GoalsStore.instance.setStatus(g, GoalStatus.completed));
                  AppSnackbar.show(context, message: 'Goal marked as completed', type: SnackbarType.success);
                },
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const SizedBox(width: 22),
              title: UText('Archive Goal', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                _confirm(
                  title: 'Archive Goal?',
                  message: '"${g.title}" will be removed from your active goals. Its history is kept and you can restore it later.',
                  action: 'Archive Goal',
                  destructive: false,
                  onConfirm: () {
                    GoalsStore.instance.setArchived(g, true);
                    AppSnackbar.show(context, message: 'Goal archived', type: SnackbarType.success);
                    Navigator.pop(context);
                  },
                );
              },
            ),
            ListTile(
              leading: const SizedBox(width: 22),
              title: UText('Delete Goal', style: TextStyle(color: AppColors.destructiveText)),
              onTap: () {
                Navigator.pop(ctx);
                _confirm(
                  title: 'Delete Goal?',
                  message:
                      '"${g.title}" and its progress history will be permanently deleted. Linked training sessions and their records are not affected. This cannot be undone.',
                  action: 'Delete Goal',
                  destructive: true,
                  onConfirm: () {
                    GoalsStore.instance.delete(g.id);
                    AppSnackbar.show(context, message: 'Goal deleted', type: SnackbarType.success);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _confirm({
    required String title,
    required String message,
    required String action,
    required bool destructive,
    required VoidCallback onConfirm,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            UText(title,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            UText(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45)),
            const SizedBox(height: 22),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onConfirm();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: destructive ? const Color(0xD98B3A3A) : AppColors.primaryForestGreen,
                  foregroundColor: AppColors.primaryTextOffWhite,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: UText(action, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const UText('Cancel'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Automatic: linked sessions ──────────────────────────────────────────
  void _openTrackingModeSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(
                'Progress Tracking',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              UText(
                'Choose how progress is updated for "${g.title}".',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              for (final opt in const [
                (
                  GoalTracking.automatic,
                  'Automatic',
                  'Progress updates automatically from qualifying linked sessions and activities.',
                ),
                (
                  GoalTracking.manual,
                  'Manual',
                  'Track and update your progress manually.',
                ),
              ]) ...[
                Material(
                  color: g.tracking == opt.$1
                      ? AppColors.primaryForestGreen.withValues(alpha: 0.16)
                      : AppColors.backgroundObsidian,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (g.tracking == opt.$1) return;
                      setState(() => g.tracking = opt.$1);
                      if (GoalsStore.instance.byId(g.id) != null) {
                        GoalsStore.instance.save(g);
                      }
                      AppSnackbar.show(
                        context,
                        message: 'Tracking switched to ${opt.$2}',
                        type: SnackbarType.success,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: g.tracking == opt.$1
                              ? AppColors.primaryForestGreen
                              : AppColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                UText(
                                  opt.$2,
                                  style: TextStyle(
                                    color: AppColors.primaryTextOffWhite,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                UText(
                                  opt.$3,
                                  style: TextStyle(
                                    color: AppColors.secondaryTextStoneGrey,
                                    fontSize: 12.5,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (g.tracking == opt.$1)
                            Icon(
                              Icons.check_circle,
                              color: AppColors.primaryForestGreen,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (_automatic)
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openLinkedSessions();
                    },
                    icon: UlvenikIcon(
                      UlvenikIcons.history,
                      size: 18,
                      color: AppColors.primaryTextOffWhite,
                    ),
                    label: const UText('View Linked Sessions'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTextOffWhite,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLinkedSessions() {
    final now = DateTime.now();
    final isSC = g.category.toUpperCase() == 'S&C';
    final realSc = isSC
        ? SCStore.instance.sessions(g.dogName)
        : const <SCSession>[];
    final realTraining = !isSC
        ? TrainingSessionStore.sessionsNotifier.value
            .where((s) =>
                s.dogName == g.dogName && s.status == SessionStatus.completed)
            .toList()
        : const <TrainingSession>[];

    final entries = <({String title, DateTime date, VoidCallback onOpen})>[];
    if (isSC && realSc.isNotEmpty) {
      for (final s in realSc.take(10)) {
        entries.add((
          title: s.name,
          date: s.at,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SCSessionDetailsScreen(
                dogName: g.dogName,
                sessionId: s.id,
              ),
            ),
          ),
        ));
      }
    } else if (!isSC && realTraining.isNotEmpty) {
      for (final s in realTraining.take(10)) {
        entries.add((
          title: s.title,
          date: s.date,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TrainingSessionScreen(session: s),
            ),
          ),
        ));
      }
    } else {
      final count =
          _automatic && g.isMeasurable ? _current.floor().clamp(0, 5) : 0;
      final baseSkill = g.linkedRecords.isNotEmpty
          ? g.linkedRecords.first.split(' (').first
          : g.category;
      for (var i = 0; i < count; i++) {
        final d = now.subtract(Duration(days: i * 3 + 1));
        final title = '$baseSkill session';
        final session = TrainingSession(
          id: 'linked_${g.id}_$i',
          dogName: g.dogName,
          dogInitial: g.dogName.isNotEmpty ? g.dogName[0].toUpperCase() : 'D',
          title: title,
          dateLabel: _date(d),
          date: d,
          recordedDurationMinutes: 20,
          status: SessionStatus.completed,
          recordedSkills: [
            RecordedSkillEntry(
              id: 'sk_linked_${g.id}_$i',
              skillName: baseSkill,
            ),
          ],
          dogColor: AppColors.primaryForestGreen,
        );
        entries.add((
          title: title,
          date: d,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TrainingSessionScreen(session: session),
            ),
          ),
        ));
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              UText('Linked Sessions',
                  style: TextStyle(
                      color: AppColors.primaryTextOffWhite,
                      fontSize: 18,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              UText('Only qualifying recorded sessions count towards this goal.',
                  style: TextStyle(
                      color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
              if (g.linkedRecords.isNotEmpty) ...[
                const SizedBox(height: 12),
                UText('Linked to: ${g.linkedRecords.join(', ')}',
                    style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 12.5)),
              ],
              const SizedBox(height: 12),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: UText('No qualifying sessions recorded yet.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: AppColors.secondaryTextStoneGrey)),
                )
              else
                for (final e in entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UlvenikIcon(UlvenikIcons.recordSession,
                        size: 22, color: AppColors.secondarySage),
                    title: UText(e.title,
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 14)),
                    subtitle: UText(_date(e.date),
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12.5)),
                    trailing: Icon(Icons.chevron_right,
                        color: AppColors.secondaryTextStoneGrey, size: 20),
                    onTap: () {
                      Navigator.pop(ctx);
                      e.onOpen();
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Manual: update progress ─────────────────────────────────────────────
  Future<void> _openUpdateProgress() async {
    final res = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UpdateProgressSheet(
        goal: g,
        initialText: g.isMeasurable ? _fmt(_current) : '',
        targetText: g.isMeasurable ? _fmt(g.targetValue!) : '',
      ),
    );
    if (!mounted || res == null) return;
    if (res is num) {
      setState(() => GoalsStore.instance.setCurrent(g, res));
    } else if (res is String) {
      setState(() => _updates.insert(0, res));
    }
    AppSnackbar.show(
      context,
      message: 'Progress updated',
      type: SnackbarType.success,
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: AppStrings.tr('Back'),
          icon: UlvenikIcon(UlvenikIcons.back, size: 22, color: AppColors.primaryTextOffWhite),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: UText('Goal Details',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: AppStrings.tr('More actions'),
            icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
            onPressed: _openMenu,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: UText(g.category,
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              if (g.priority != null) _pill('${g.priority} priority', filled: false),
            ]),
            const SizedBox(height: 12),
            UText(g.title,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 22, fontWeight: FontWeight.w600, height: 1.25)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _pill(switch (_status) {
                GoalStatus.active => 'Active',
                GoalStatus.completed => 'Completed',
                GoalStatus.overdue => 'Overdue',
              }, filled: true),
              _pill(
                _automatic ? 'Automatic' : 'Manual',
                filled: false,
                onTap: _openTrackingModeSheet,
              ),
            ]),
            if (g.description != null && g.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              UText(g.description!, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45)),
            ],
          ])),
          const SizedBox(height: 12),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            UText('Progress', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            if (g.isMeasurable) ...[
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(
                        text: _fmt(_current),
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 28, fontWeight: FontWeight.w700)),
                    TextSpan(
                        text: AppStrings.tr('  / ${_fmt(g.targetValue!)} ${g.targetUnit}'),
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 15, fontWeight: FontWeight.w500)),
                  ])),
                ),
                UText('${(_progress! * 100).round()}%',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 12),
              AnimatedProgressBar(
                value: _progress!,
                height: 6,
                backgroundColor: AppColors.surfaceElevated,
                color: AppColors.primaryForestGreen,
              ),
            ] else
              UText(
                _status == GoalStatus.completed ? 'Completed' : 'Open-ended goal · no numerical target',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15),
              ),
            if (g.dueDate != null) ...[
              const SizedBox(height: 16),
              Divider(color: AppColors.cardBorder, height: 1),
              const SizedBox(height: 14),
              Row(children: [
                UlvenikIcon(UlvenikIcons.calendar, color: AppColors.secondaryTextStoneGrey, size: 18),
                const SizedBox(width: 8),
                Expanded(child: UText('Due date', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13))),
                UText(_date(g.dueDate!), style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
              ]),
            ],
            if (_status != GoalStatus.completed) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _automatic ? _openLinkedSessions : _openUpdateProgress,
                  icon: UlvenikIcon(_automatic ? UlvenikIcons.history : UlvenikIcons.edit,
                      size: 18, color: AppColors.primaryTextOffWhite),
                  label: UText(_automatic ? 'View Linked Sessions' : 'Update Progress'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryTextOffWhite,
                    side: BorderSide(color: AppColors.cardBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ])),
          if (_updates.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText('Progress notes',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
              for (final u in _updates)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: UText(u, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14)),
                ),
            ])),
          ],
          if (g.notes != null && g.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText('Notes', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 6),
              UText(g.notes!, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, height: 1.45)),
            ])),
          ],
        ],
      ),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );

  Widget _pill(String text, {required bool filled, VoidCallback? onTap}) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? AppColors.primaryForestGreen : Colors.transparent,
        border: Border.all(
            color: filled ? AppColors.primaryForestGreen : AppColors.cardBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: UText(text,
          style: TextStyle(
              color: AppColors.primaryTextOffWhite,
              fontSize: 12.5,
              fontWeight: FontWeight.w500)),
    );
    if (onTap == null) return pill;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: pill,
      ),
    );
  }
}

class _UpdateProgressSheet extends StatefulWidget {
  final GoalInfo goal;
  final String initialText;
  final String targetText;

  const _UpdateProgressSheet({
    required this.goal,
    required this.initialText,
    required this.targetText,
  });

  @override
  State<_UpdateProgressSheet> createState() => _UpdateProgressSheetState();
}

class _UpdateProgressSheetState extends State<_UpdateProgressSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.goal;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UText(
                'Update Progress',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              UText(
                g.isMeasurable
                    ? 'Enter your current progress towards ${widget.targetText} ${g.targetUnit}.'
                    : 'Add a note about progress on this open-ended goal.',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                keyboardType: g.isMeasurable
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.multiline,
                maxLines: g.isMeasurable ? 1 : 3,
                style: TextStyle(color: AppColors.primaryTextOffWhite),
                decoration: InputDecoration(
                  hintText:
                      g.isMeasurable ? 'Current progress' : 'What has changed?',
                  suffixText: g.isMeasurable ? g.targetUnit : null,
                  filled: true,
                  fillColor: AppColors.backgroundObsidian,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    if (g.isMeasurable) {
                      final v = num.tryParse(_ctrl.text.trim());
                      if (v == null || v < 0) return;
                      Navigator.pop(context, v);
                    } else {
                      final note = _ctrl.text.trim();
                      if (note.isEmpty) return;
                      Navigator.pop(context, note);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const UText(
                    'Save Progress',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
