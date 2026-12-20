import '../services/plan.dart';
import 'home_widgets.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../data/app_settings.dart';
import '../data/dogs_store.dart';
import '../data/health_store.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../l10n/app_strings.dart';
import '../services/auth_session_store.dart';
import '../widgets/ulvenik_logo.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import 'dog_profile_screen.dart';
import 'health_reminders_list_screen.dart';
import 'sc_session_details_screen.dart';
import 'training_screen.dart';
import 'record_session_screen.dart';
import 'global_calendar_screen.dart';
import 'timeline_statistics_screen.dart';
import 'profile_page_screen.dart';

/// Rotating Home greetings (Frontend Review v07, Screen 02 — approved).
///
/// A different greeting is chosen each time the app is opened or the user
/// logs in, cycling through all 15 in shuffled order before repeating.
class HomeGreetings {
  HomeGreetings._();

  static const List<String> all = [
    'Ready to work, {Name}?',
    "Let's get to work, {Name}.",
    'Every session counts, {Name}.',
    'The work continues, {Name}.',
    'Back at it, {Name}?',
    'Progress is earned.',
    'Another day. Another session.',
    'Keep building, {Name}.',
    'Consistency builds progress.',
    'Time to put the work in.',
    'Strong foundations. Lasting progress.',
    "Let's make progress, {Name}.",
    'The journey continues, {Name}.',
    'Make today count, {Name}.',
    'Built through consistency.',
  ];

  static final Random _random = Random();
  static List<int> _queue = [];
  static int? _current;

  /// Moves to the next greeting. Call on app open and after logging in.
  static void advance() {
    if (_queue.isEmpty) {
      _queue = List<int>.generate(all.length, (i) => i)..shuffle(_random);
      // Avoid showing the same greeting twice in a row across cycles.
      if (_current != null && _queue.first == _current && _queue.length > 1) {
        _queue.add(_queue.removeAt(0));
      }
    }
    _current = _queue.removeAt(0);
  }

  /// The greeting for this app session. Uses [firstName] when available,
  /// otherwise natural name-free wording ("Ready to work?").
  static String current({String? firstName, BuildContext? context}) {
    if (_current == null) advance();
    final template = all[_current!];
    final name = firstName?.trim() ?? '';
    final key = name.isNotEmpty ? template : template.replaceAll(', {Name}', '');
    final localized = AppStrings.tr(key, context: context);
    return name.isNotEmpty ? localized.replaceAll('{Name}', name) : localized;
  }
}

enum _SessionKind { training, sc, sport, reminder }

class _HomeSession {
  final String? id;
  final String dog;
  final String title;
  final _SessionKind kind;
  final DateTime when;
  final Duration? duration;
  final bool completed;
  final HealthReminder? reminder;

  const _HomeSession({
    this.id,
    required this.dog,
    required this.title,
    required this.kind,
    required this.when,
    this.duration,
    this.completed = false,
    this.reminder,
  });

  String get kindLabel => switch (kind) {
        _SessionKind.training => 'Training',
        _SessionKind.sc => 'S&C',
        _SessionKind.sport => 'Sport',
        _SessionKind.reminder => 'Reminder',
      };
}

class _UpcomingItem {
  final String? id;
  final String title;
  final String category; // Training / S&C / Reminder / Competition
  final String? dog;
  final DateTime when;
  final HealthReminder? reminder;
  const _UpcomingItem({
    this.id,
    required this.title,
    required this.category,
    required this.when,
    this.dog,
    this.reminder,
  });
}

class HomepageScreen extends StatefulWidget {
  /// Sport choices only appear for users with an active Sport Pack.
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;

  const HomepageScreen({super.key, bool? hasSportPack}) : _hasSportPack = hasSportPack;

  @override
  State<HomepageScreen> createState() => _HomepageScreenState();
}

class _HomepageScreenState extends State<HomepageScreen> {
  final List<_UpcomingItem> _scheduledExtras = [];

  String get _firstName {
    final user = AuthSessionStore.instance.user;
    final fn = (user?['first_name'] ?? user?['firstName'] ?? '').toString().trim();
    if (fn.isNotEmpty) return fn;
    final dn = (user?['display_name'] ?? user?['displayName'] ?? AppSettings.instance.displayName)
        .toString()
        .trim();
    if (dn.isNotEmpty) return dn.split(RegExp(r'\s+')).first;
    final email = (user?['email'] ?? '').toString().trim();
    if (email.contains('@')) {
      final local = email.split('@').first;
      if (local.isNotEmpty) {
        return local[0].toUpperCase() + local.substring(1);
      }
    }
    return 'Handler';
  }

  String get _initials {
    final user = AuthSessionStore.instance.user;
    final fn = (user?['first_name'] ?? user?['firstName'] ?? '').toString().trim();
    final ln = (user?['last_name'] ?? user?['lastName'] ?? '').toString().trim();
    if (fn.isNotEmpty && ln.isNotEmpty) {
      return '${fn[0]}${ln[0]}'.toUpperCase();
    }
    final dn = (user?['display_name'] ?? user?['displayName'] ?? AppSettings.instance.displayName)
        .toString()
        .trim();
    if (dn.isNotEmpty) {
      final parts = dn.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      if (parts.isNotEmpty) return parts[0][0].toUpperCase();
    }
    final first = _firstName;
    return first.isNotEmpty ? first[0].toUpperCase() : 'U';
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  DateTime get _now => DateTime.now();
  DateTime get _today => DateTime(_now.year, _now.month, _now.day);
  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  List<_HomeSession> _liveTodayItems(DateTime now) {
    final activeDogNames = {for (final d in DogsStore.instance.all) d.name};
    final out = <_HomeSession>[];
    final seen = <String>{};

    for (final s in TrainingSessionStore.sessionsNotifier.value) {
      if (s.status == SessionStatus.draft) continue;
      if (activeDogNames.isNotEmpty && !activeDogNames.contains(s.dogName)) continue;
      final when = DateTime(s.date.year, s.date.month, s.date.day, s.startTime.hour, s.startTime.minute);
      if (!_sameDay(when, now)) continue;
      if (!seen.add('tr:${s.id}')) continue;
      out.add(_HomeSession(
        id: s.id,
        dog: s.dogName,
        title: s.title,
        kind: _SessionKind.training,
        when: when,
        duration: s.durationMinutes != null ? Duration(minutes: s.durationMinutes!) : null,
        completed: true,
      ));
    }

    for (final dog in DogsStore.instance.all) {
      for (final s in SCStore.instance.sessions(dog.name)) {
        if (!_sameDay(s.at, now)) continue;
        if (!seen.add('sc:${s.id}')) continue;
        out.add(_HomeSession(
          id: s.id,
          dog: dog.name,
          title: s.name,
          kind: _SessionKind.sc,
          when: s.at,
          duration: s.durationSeconds != null ? Duration(seconds: s.durationSeconds!) : null,
          completed: true,
        ));
      }
      for (final s in SportStore.instance.sessions(dog.name)) {
        if (!_sameDay(s.at, now)) continue;
        if (!seen.add('sp:${s.id}')) continue;
        out.add(_HomeSession(
          id: s.id,
          dog: dog.name,
          title: s.name,
          kind: _SessionKind.sport,
          when: s.at,
          duration: s.durationMinutes != null ? Duration(minutes: s.durationMinutes!) : null,
          completed: true,
        ));
      }
      for (final r in HealthStore.instance.reminders(dog.name)) {
        if (!_sameDay(r.due, now)) continue;
        if (!seen.add('rem:${r.id}')) continue;
        out.add(_HomeSession(
          id: r.id,
          dog: dog.name,
          title: r.title,
          kind: _SessionKind.reminder,
          when: r.due,
          completed: r.completed,
          reminder: r,
        ));
      }
    }

    out.sort((a, b) => a.when.compareTo(b.when));
    return out;
  }

  List<_UpcomingItem> _liveUpcomingItems(DateTime now) {
    final today = _dayOnly(now);
    final out = <_UpcomingItem>[];
    final seen = <String>{};

    for (final dog in DogsStore.instance.all) {
      for (final r in HealthStore.instance.reminders(dog.name)) {
        if (r.completed || !_dayOnly(r.due).isAfter(today)) continue;
        if (!seen.add('rem:${r.id}')) continue;
        out.add(_UpcomingItem(
          id: r.id,
          title: r.title,
          category: 'Reminder',
          dog: dog.name,
          when: r.due,
          reminder: r,
        ));
      }
      for (final c in SportStore.instance.competitions(dog.name)) {
        if (!c.isUpcoming || !_dayOnly(c.date).isAfter(today)) continue;
        if (!seen.add('comp:${c.id}')) continue;
        out.add(_UpcomingItem(
          id: c.id,
          title: c.name,
          category: 'Competition',
          dog: dog.name,
          when: c.date,
        ));
      }
    }

    for (final u in _scheduledExtras) {
      if (u.when.isAfter(now)) out.add(u);
    }

    out.sort((a, b) => a.when.compareTo(b.when));
    return out;
  }

  List<_HomeSession> _liveCompletedSessions() {
    final activeDogNames = {for (final d in DogsStore.instance.all) d.name};
    final out = <_HomeSession>[];
    final seen = <String>{};

    for (final s in TrainingSessionStore.sessionsNotifier.value) {
      if (s.status == SessionStatus.draft) continue;
      if (activeDogNames.isNotEmpty && !activeDogNames.contains(s.dogName)) continue;
      if (!seen.add('tr:${s.id}')) continue;
      final when = DateTime(s.date.year, s.date.month, s.date.day, s.startTime.hour, s.startTime.minute);
      out.add(_HomeSession(
        id: s.id,
        dog: s.dogName,
        title: s.title,
        kind: _SessionKind.training,
        when: when,
        duration: s.durationMinutes != null ? Duration(minutes: s.durationMinutes!) : null,
        completed: true,
      ));
    }

    for (final dog in DogsStore.instance.all) {
      for (final s in SCStore.instance.sessions(dog.name)) {
        if (!seen.add('sc:${s.id}')) continue;
        out.add(_HomeSession(
          id: s.id,
          dog: dog.name,
          title: s.name,
          kind: _SessionKind.sc,
          when: s.at,
          duration: s.durationSeconds != null ? Duration(seconds: s.durationSeconds!) : null,
          completed: true,
        ));
      }
      for (final s in SportStore.instance.sessions(dog.name)) {
        if (!seen.add('sp:${s.id}')) continue;
        out.add(_HomeSession(
          id: s.id,
          dog: dog.name,
          title: s.name,
          kind: _SessionKind.sport,
          when: s.at,
          duration: s.durationMinutes != null ? Duration(minutes: s.durationMinutes!) : null,
          completed: true,
        ));
      }
    }

    out.sort((a, b) => b.when.compareTo(a.when));
    return out;
  }

  // ── Helpers ─────────────────────────────────────────────────────────────
  String _two(int n) => n.toString().padLeft(2, '0');
  String _time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
  String _longDate(DateTime d) =>
      '${AppStrings.weekdayLong(d.weekday, context)}, ${d.day} ${AppStrings.monthLong(d.month, context)}';

  String _relativeDay(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(_today).inDays;
    if (diff == 0) return context.tr('Today');
    if (diff == 1) return context.tr('Tomorrow');
    if (diff == -1) return context.tr('Yesterday');
    return '${d.day} ${AppStrings.monthShort(d.month, context)}';
  }

  String _duration(Duration d) => scDurationSeconds(d.inSeconds);

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  // ── Actions ─────────────────────────────────────────────────────────────
  Future<void> _openSessionChooser({required bool quickLog}) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                UText(
                  quickLog ? ctx.tr('Quick Log') : ctx.tr('Start Session'),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                UText(
                  quickLog
                      ? ctx.tr('Record a session you have already completed. No timer needed.')
                      : ctx.tr('Choose the type of session to record.'),
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                _SheetOption(
                  icon: UlvenikIcons.training,
                  title: 'Training',
                  subtitle: 'Your skills and exercises',
                  onTap: () => Navigator.pop(ctx, 'training'),
                ),
                _SheetOption(
                  icon: UlvenikIcons.strengthConditioning,
                  title: 'Strength & Conditioning',
                  subtitle: 'Your S&C activities',
                  onTap: () => Navigator.pop(ctx, 'sc'),
                ),
                if (widget.hasSportPack)
                  _SheetOption(
                    icon: UlvenikIcons.goals,
                    title: 'Sport',
                    subtitle: 'Your sports, skills and exercises',
                    onTap: () => Navigator.pop(ctx, 'sport'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    if (chosen == 'sc') {
      _push(const RecordSessionScreen(startWithActivity: false));
    } else {
      openNewTrainingSession(context);
    }
  }

  Future<void> _openAddToSchedule() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                Text(ctx.tr('Add to Schedule'),
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(ctx.tr('Plan a session or set a reminder.'),
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                const SizedBox(height: 12),
                for (final opt in const [
                  (UlvenikIcons.training, 'Training', 'Schedule your skills and exercises'),
                  (UlvenikIcons.strengthConditioning, 'S&C', 'Schedule your S&C activities'),
                  (UlvenikIcons.notifications, 'Custom Reminder', 'Anything else you want to remember'),
                ])
                  _SheetOption(
                    icon: opt.$1,
                    title: opt.$2,
                    subtitle: opt.$3,
                    onTap: () => Navigator.pop(
                      ctx,
                      opt.$2 == 'Custom Reminder' ? 'Reminder' : opt.$2,
                    ),
                  ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, '__calendar__'),
                    child: Text(
                      ctx.tr('Open Full Calendar'),
                      style: TextStyle(color: AppColors.accentMint, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    if (chosen == '__calendar__') {
      _push(GlobalCalendarScreen(hasSportPack: widget.hasSportPack));
      return;
    }
    await _openScheduleEntrySheet(chosen);
  }

  Future<void> _openScheduleEntrySheet(String defaultCategory) async {
    final dogs = [for (final d in DogsStore.instance.all) d.name];
    final item = await showModalBottomSheet<_UpcomingItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _ScheduleEntrySheet(
        defaultCategory: defaultCategory,
        dogs: dogs,
        today: _today,
        months: _months,
      ),
    );
    if (!mounted || item == null) return;
    if (item.category == 'Reminder' && item.dog != null && item.dog!.isNotEmpty) {
      final rem = HealthReminder(
        id: HealthStore.instance.newId(),
        title: item.title,
        due: item.when,
        hasTime: true,
        type: ReminderType.other,
      );
      HealthStore.instance.saveReminder(item.dog!, rem);
    } else {
      setState(() {
        _scheduledExtras.add(item);
        _scheduledExtras.sort((a, b) => a.when.compareTo(b.when));
      });
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AuthSessionStore.instance,
        AppSettings.instance,
        DogsStore.instance,
        TrainingSessionStore.sessionsNotifier,
        SCStore.instance,
        SportStore.instance,
        HealthStore.instance,
      ]),
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.backgroundObsidian,
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      _buildGreeting(),
                      const SizedBox(height: 24),
                      _buildActions(),
                      const SizedBox(height: 32),
                      _buildToday(),
                      const SizedBox(height: 32),
                      _buildUpcoming(),
                      const SizedBox(height: 32),
                      _buildRecentActivity(),
                      const SizedBox(height: 32),
                      _buildInsights(),
                      const SizedBox(height: 24),
                      const HomeWidgetsSection(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const UlvenikLogo.wordmark(height: 19),
          Positioned(
            right: 16,
            child: Semantics(
              button: true,
              label: 'Account',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _push(const ProfilePageScreen()),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryForestGreen.withValues(alpha: 0.25),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: UText(
                    _initials,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UText(
          _longDate(_now),
          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 6),
        Text(
          HomeGreetings.current(firstName: _firstName, context: context),
          style: TextStyle(
            color: AppColors.primaryTextOffWhite,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildActions() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ActionCard(
              icon: UlvenikIcons.recordSession,
              title: 'Start Session',
              onTap: () => _openSessionChooser(quickLog: false),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionCard(
              icon: UlvenikIcons.add,
              title: 'Quick Log',
              onTap: () => _openSessionChooser(quickLog: true),
            ),
          ),
        ],
      ),
    );
  }

  // ── Today ───────────────────────────────────────────────────────────────
  Widget _buildToday() {
    final items = _liveTodayItems(_now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeader(title: 'Today'),
        if (items.isEmpty)
          const _EmptyCard(
            icon: UlvenikIcons.calendar,
            message: 'Nothing planned for today',
            submessage: 'Your schedule is clear. Ready to get started?',
          )
        else
          for (final s in items) ...[
            _ListCard(
              onTap: () {
                if (s.kind == _SessionKind.reminder && s.reminder != null) {
                  _push(HealthReminderForm(dogName: s.dog, entry: s.reminder!));
                } else if (s.kind == _SessionKind.sc && s.id != null) {
                  _push(SCSessionDetailsScreen(dogName: s.dog, sessionId: s.id!));
                } else if (s.kind == _SessionKind.sport) {
                  _push(DogProfileScreen(dogName: s.dog, initialTab: 'Sport'));
                } else {
                  _push(DogProfileScreen(dogName: s.dog, initialTab: 'Training'));
                }
              },
              leading: _IconBox(
                icon: switch (s.kind) {
                  _SessionKind.training => UlvenikIcons.training,
                  _SessionKind.sc => UlvenikIcons.strengthConditioning,
                  _SessionKind.sport => UlvenikIcons.goals,
                  _SessionKind.reminder => UlvenikIcons.health,
                },
              ),
              title: s.title,
              subtitle: '${s.dog} · ${context.tr(s.kindLabel)} · ${_time(s.when)}',
              trailing: s.completed
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      const UlvenikIcon(UlvenikIcons.completed, size: 18, color: Color(0xFF6FBF8E)),
                      const SizedBox(width: 6),
                      Text(context.tr('Completed'), style: const TextStyle(color: Color(0xFF6FBF8E), fontSize: 12, fontWeight: FontWeight.w600)),
                    ])
                  : (s.kind == _SessionKind.reminder && s.reminder != null
                      ? OutlinedButton(
                          onPressed: () {
                            final r = s.reminder!;
                            HealthStore.instance.saveReminder(
                              s.dog,
                              HealthReminder(
                                id: r.id,
                                title: r.title,
                                due: r.due,
                                hasTime: r.hasTime,
                                type: r.type,
                                repeat: r.repeat,
                                linkedRecord: r.linkedRecord,
                                notes: r.notes,
                                notify: r.notify,
                                completed: true,
                                recordVersion: r.recordVersion,
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF6FBF8E),
                            side: const BorderSide(color: Color(0xFF3E836B)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: const Size(0, 32),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text(context.tr('Done'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        )
                      : Text(context.tr('Planned'), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12))),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ── Upcoming ────────────────────────────────────────────────────────────
  Widget _buildUpcoming() {
    final items = _liveUpcomingItems(_now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Upcoming',
          trailing: IconButton(
            tooltip: context.tr('Add to Schedule'),
            onPressed: _openAddToSchedule,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: UlvenikIcon(UlvenikIcons.add, size: 22, color: AppColors.primaryTextOffWhite),
          ),
        ),
        if (items.isEmpty)
          const _EmptyCard(icon: UlvenikIcons.calendar, message: 'Nothing coming up')
        else
          for (final u in items) ...[
            _ListCard(
              onTap: () {
                if (u.reminder != null && u.dog != null) {
                  _push(HealthReminderForm(dogName: u.dog!, entry: u.reminder!));
                } else {
                  _push(GlobalCalendarScreen(hasSportPack: widget.hasSportPack));
                }
              },
              leading: _IconBox(
                icon: switch (u.category) {
                  'Training' => UlvenikIcons.training,
                  'S&C' => UlvenikIcons.strengthConditioning,
                  'Competition' => UlvenikIcons.goals,
                  _ => UlvenikIcons.notifications,
                },
              ),
              title: u.title,
              subtitle: [if (u.dog != null) u.dog!, context.tr(u.category)].join(' · '),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  UText(_relativeDay(u.when),
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  UText(_time(u.when), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ── Recent Activity ─────────────────────────────────────────────────────
  Widget _buildRecentActivity() {
    final completed = _liveCompletedSessions();
    final recent = completed.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Recent Activity',
          trailing: recent.isEmpty ? null : _TextAction(label: 'View All', onTap: () => _push(const TrainingScreen())),
        ),
        if (recent.isEmpty)
          const _EmptyCard(icon: UlvenikIcons.history, message: 'No recent activity', compact: true)
        else
          for (final s in recent) ...[
            _ListCard(
              onTap: () {
                if (s.kind == _SessionKind.sc && s.id != null) {
                  _push(SCSessionDetailsScreen(dogName: s.dog, sessionId: s.id!));
                } else if (s.kind == _SessionKind.sport) {
                  _push(DogProfileScreen(dogName: s.dog, initialTab: 'Sport'));
                } else {
                  _push(DogProfileScreen(dogName: s.dog, initialTab: 'Training'));
                }
              },
              leading: _DogThumb(dog: DogsStore.instance.dogNamed(s.dog)),
              title: s.title,
              subtitle: [
                s.dog,
                context.tr(s.kindLabel),
                _relativeDay(s.when),
                if (s.duration != null) _duration(s.duration!),
              ].join(' · '),
              trailing: UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ── Insights ────────────────────────────────────────────────────────────
  Widget _buildInsights() {
    // Current Monday–Sunday week.
    final now = _now;
    final today = _dayOnly(now);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final thisWeek = _liveCompletedSessions()
        .where((s) => !s.when.isBefore(weekStart) && s.when.isBefore(weekEnd))
        .toList();
    final activeDays = thisWeek.map((s) => DateTime(s.when.year, s.when.month, s.when.day)).toSet().length;
    final recorded = thisWeek.where((s) => s.duration != null).toList();
    final totalTime = recorded.fold<Duration>(Duration.zero, (a, s) => a + s.duration!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Insights',
          trailing: _TextAction(
            label: 'View Analytics',
            onTap: () => _push(TimelineStatisticsScreen(hasSportPack: widget.hasSportPack)),
          ),
        ),
        if (thisWeek.isEmpty)
          const _EmptyCard(
            icon: UlvenikIcons.progress,
            message: 'No sessions this week yet',
            submessage: 'Your weekly summary will appear after your first session.',
            compact: true,
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _StatTile(label: 'Sessions This Week', value: '${thisWeek.length}')),
                const SizedBox(width: 8),
                Expanded(child: _StatTile(label: 'Active Days', value: '$activeDays')),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    label: 'Training Time',
                    value: recorded.isEmpty ? '—' : _duration(totalTime),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ── Shared pieces ─────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(
              child: Text(context.tr(title),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _TextAction({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryTextOffWhite.withValues(alpha: 0.85),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(context.tr(label), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String icon;
  final String title;
  final VoidCallback onTap;
  const _ActionCard({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              UlvenikIcon(icon, size: 28, color: AppColors.primaryTextOffWhite),
              const SizedBox(height: 10),
              Text(context.tr(title),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String icon;
  final String message;
  final String? submessage;
  final bool compact;
  const _EmptyCard({required this.icon, required this.message, this.submessage, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 20 : 32, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          UlvenikIcon(icon, size: compact ? 26 : 32, color: AppColors.secondarySage),
          const SizedBox(height: 12),
          Text(context.tr(message),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w500)),
          if (submessage != null) ...[
            const SizedBox(height: 4),
            Text(context.tr(submessage!),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  const _ListCard({required this.leading, required this.title, required this.subtitle, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  final String icon;
  const _IconBox({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryForestGreen.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: UlvenikIcon(icon, size: 20, color: AppColors.primaryTextOffWhite),
    );
  }
}

class _DogThumb extends StatelessWidget {
  final DogInfo dog;
  const _DogThumb({required this.dog});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: AppColors.primaryForestGreen.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: UlvenikIcon(UlvenikIcons.dogs, size: 20, color: AppColors.secondarySage),
    );
    final provider = dog.photoProvider;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 44,
        height: 44,
        child: provider == null
            ? fallback
            : Image(image: provider, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(value,
              maxLines: 1,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(context.tr(label), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12, height: 1.25)),
        ],
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(2)),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _SheetOption({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _IconBox(icon: icon),
      title: Text(context.tr(title), style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
      subtitle: Text(context.tr(subtitle), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
      trailing: UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey),
      onTap: onTap,
    );
  }
}

class _ScheduleEntrySheet extends StatefulWidget {
  final String defaultCategory;
  final List<String> dogs;
  final DateTime today;
  final List<String> months;

  const _ScheduleEntrySheet({
    required this.defaultCategory,
    required this.dogs,
    required this.today,
    required this.months,
  });

  @override
  State<_ScheduleEntrySheet> createState() => _ScheduleEntrySheetState();
}

class _ScheduleEntrySheetState extends State<_ScheduleEntrySheet> {
  late final TextEditingController _titleCtrl;
  String? _selectedDog;
  late DateTime _pickedDate;
  TimeOfDay _pickedTime = const TimeOfDay(hour: 9, minute: 0);

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _selectedDog = widget.dogs.isNotEmpty ? widget.dogs.first : null;
    _pickedDate = widget.today.add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.8;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                UText(
                  'Schedule ${widget.defaultCategory}',
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleCtrl,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: InputDecoration(
                    hintText: widget.defaultCategory == 'Reminder'
                        ? 'e.g. Book annual check-up'
                        : 'e.g. Heelwork in distractions',
                    hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                    filled: true,
                    fillColor: AppColors.backgroundObsidian,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.cardBorder),
                    ),
                  ),
                ),
                if (widget.dogs.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final d in widget.dogs)
                        ChoiceChip(
                          label: UText(d),
                          selected: _selectedDog == d,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _selectedDog = d),
                          backgroundColor: AppColors.backgroundObsidian,
                          selectedColor: AppColors.primaryForestGreen,
                          labelStyle: TextStyle(
                            color: _selectedDog == d
                                ? AppColors.onForestGreen
                                : AppColors.secondaryTextStoneGrey,
                            fontSize: 12.5,
                          ),
                          side: BorderSide(color: AppColors.cardBorder),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: _pickedDate,
                            firstDate: widget.today,
                            lastDate: widget.today.add(const Duration(days: 365 * 2)),
                          );
                          if (d != null && mounted) setState(() => _pickedDate = d);
                        },
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: UText('${_pickedDate.day} ${widget.months[_pickedDate.month - 1]}'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryTextOffWhite,
                          side: BorderSide(color: AppColors.cardBorder),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(context: context, initialTime: _pickedTime);
                          if (t != null && mounted) setState(() => _pickedTime = t);
                        },
                        icon: const Icon(Icons.access_time, size: 16),
                        label: UText('${_two(_pickedTime.hour)}:${_two(_pickedTime.minute)}'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryTextOffWhite,
                          side: BorderSide(color: AppColors.cardBorder),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    final title = _titleCtrl.text.trim().isEmpty
                        ? (widget.defaultCategory == 'Reminder'
                            ? 'Custom Reminder'
                            : '${widget.defaultCategory} Session')
                        : _titleCtrl.text.trim();
                    final when = DateTime(
                      _pickedDate.year,
                      _pickedDate.month,
                      _pickedDate.day,
                      _pickedTime.hour,
                      _pickedTime.minute,
                    );
                    Navigator.pop(
                      context,
                      _UpcomingItem(
                        title: title,
                        category: widget.defaultCategory,
                        dog: _selectedDog,
                        when: when,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    minimumSize: const Size(double.infinity, 46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const UText('Save to Schedule', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
