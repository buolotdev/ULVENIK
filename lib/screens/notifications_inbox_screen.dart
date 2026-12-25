import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/goals_store.dart';
import '../data/health_store.dart';
import '../data/persist.dart';
import '../theme/app_colors.dart';
import '../widgets/health_ui.dart';
import 'goal_details_screen.dart';
import 'health_reminders_list_screen.dart';
import '../l10n/app_strings.dart';

/// Read / archived state for inbox items, saved on the device.
class InboxState extends ChangeNotifier {
  InboxState._();
  static final InboxState instance = InboxState._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    read.clear();
    archived.clear();
    notifyListeners();
  }
  final Set<String> read = {};
  final Set<String> archived = {};

  Future<void> load() async {
    final j = await Persist.read('store.inbox');
    if (j is! Map) return;
    read
      ..clear()
      ..addAll([for (final x in (j['read'] as List? ?? [])) '$x']);
    archived
      ..clear()
      ..addAll([for (final x in (j['archived'] as List? ?? [])) '$x']);
    notifyListeners();
  }

  void change(void Function() f) {
    f();
    Persist.write('store.inbox', {'read': read.toList(), 'archived': archived.toList()});
    notifyListeners();
  }

  /// Derives inbox items using the same window and categories as Web (`notifications.ts`):
  /// active Health Reminders due now or within the next 7 days across all dogs
  /// (including Client Dogs), plus overdue active goals.
  static List<InboxItem> buildInboxItems([DateTime? clockNow]) {
    final now = clockNow ?? DateTime.now();
    final horizon = now.add(const Duration(days: 7));
    final todayStart = DateTime(now.year, now.month, now.day);
    final out = <InboxItem>[];
    final seenReminderIds = <String>{};
    final seenGoalIds = <String>{};

    for (final dog in DogsStore.instance.all) {
      for (final r in HealthStore.instance.reminders(dog.name)) {
        if (r.completed || r.due.isAfter(horizon)) continue;
        if (!seenReminderIds.add(r.id)) continue;
        final isOverdue = r.due.isBefore(now);
        final statusLabel = isOverdue ? 'Overdue' : 'Scheduled';
        out.add(
          InboxItem(
            id: 'rem:${r.id}',
            title: r.title,
            subtitle: '${dog.name} · ${r.type.label} · $statusLabel',
            whenLabel: reminderWhen(r),
            at: r.due,
            isOverdue: isOverdue,
            open: (context) => HealthReminderForm(dogName: dog.name, entry: r),
          ),
        );
      }

      for (final g in GoalsStore.instance.goalsFor(dog.name)) {
        if (g.archived || g.status != GoalStatus.active || g.dueDate == null) {
          continue;
        }
        final dueLocal = g.dueDate!.toLocal();
        final dueDay = DateTime(dueLocal.year, dueLocal.month, dueLocal.day);
        if (!dueDay.isBefore(todayStart)) continue;
        if (!seenGoalIds.add(g.id)) continue;
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        final dateStr = '${dueLocal.day} ${months[dueLocal.month - 1]} ${dueLocal.year}';
        out.add(
          InboxItem(
            id: 'goal:${g.id}',
            title: g.title,
            subtitle: '${dog.name} · ${g.category} · Overdue Goal',
            whenLabel: dateStr,
            at: dueLocal,
            isOverdue: true,
            open: (_) => GoalDetailsScreen.fromGoal(g),
          ),
        );
      }
    }

    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  int unreadCount([DateTime? clockNow]) {
    final items = buildInboxItems(clockNow);
    return items.where((i) => !archived.contains(i.id) && !read.contains(i.id)).length;
  }
}

class InboxItem {
  final String id;
  final String title;
  final String subtitle;
  final String whenLabel;
  final DateTime at;
  final bool isOverdue;
  final Widget Function(BuildContext) open;

  const InboxItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.whenLabel,
    required this.at,
    required this.isOverdue,
    required this.open,
  });
}

/// Notifications Inbox: matches Web notifications for due/upcoming (7d) Health
/// Reminders and overdue Goals across all active dogs (My Dogs + Client Dogs).
/// Reading or archiving a notice never completes the reminder behind it.
class NotificationsInboxScreen extends StatefulWidget {
  const NotificationsInboxScreen({super.key});

  @override
  State<NotificationsInboxScreen> createState() => _NotificationsInboxScreenState();
}

class _NotificationsInboxScreenState extends State<NotificationsInboxScreen> {
  final _inbox = InboxState.instance;
  bool _unreadOnly = false;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _inbox.addListener(_r);
    HealthStore.instance.addListener(_r);
    DogsStore.instance.addListener(_r);
    GoalsStore.instance.addListener(_r);
  }

  @override
  void dispose() {
    _inbox.removeListener(_r);
    HealthStore.instance.removeListener(_r);
    DogsStore.instance.removeListener(_r);
    GoalsStore.instance.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Widget _buildItemCard(BuildContext context, InboxItem i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HealthCard(
        onTap: () {
          _inbox.change(() => _inbox.read.add(i.id));
          Navigator.push(context, MaterialPageRoute(builder: i.open));
        },
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(children: [
          if (!_inbox.read.contains(i.id))
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(color: AppColors.primaryForestGreen, shape: BoxShape.circle),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(i.title,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
              UText(i.subtitle,
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              UText(i.whenLabel,
                  style: TextStyle(
                    color: i.isOverdue ? AppColors.destructiveText : AppColors.secondaryTextStoneGrey,
                    fontSize: 12.5,
                  )),
            ]),
          ),
          PopupMenuButton<String>(
            color: AppColors.cardsCarbon,
            tooltip: AppStrings.tr('More'),
            onSelected: (v) {
              if (v == 'read') {
                _inbox.change(() {
                  _inbox.read.contains(i.id) ? _inbox.read.remove(i.id) : _inbox.read.add(i.id);
                });
              } else if (_inbox.archived.contains(i.id)) {
                _inbox.change(() => _inbox.archived.remove(i.id));
              } else {
                _inbox.change(() => _inbox.archived.add(i.id));
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.cardsCarbon,
                      behavior: SnackBarBehavior.floating,
                      content: UText(
                        'Notification archived',
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13),
                      ),
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: AppColors.primaryForestGreen,
                        onPressed: () => _inbox.change(() => _inbox.archived.remove(i.id)),
                      ),
                    ),
                  );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'read',
                  child: UText(_inbox.read.contains(i.id) ? 'Mark as unread' : 'Mark as read',
                      style: TextStyle(color: AppColors.primaryTextOffWhite))),
              PopupMenuItem(
                  value: 'archive',
                  child: UText(_inbox.archived.contains(i.id) ? 'Restore notification' : 'Archive notification',
                      style: TextStyle(color: AppColors.primaryTextOffWhite))),
            ],
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = InboxState.buildInboxItems();
    final active = all.where((i) => !_inbox.archived.contains(i.id)).toList();
    final archived = all.where((i) => _inbox.archived.contains(i.id)).toList();
    final unread = active.where((i) => !_inbox.read.contains(i.id)).length;
    var list = _showArchived ? archived : active;
    if (_unreadOnly && !_showArchived) list = list.where((i) => !_inbox.read.contains(i.id)).toList();

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final grouped = <String, List<InboxItem>>{
      'Today': [],
      'Yesterday': [],
      'Earlier': [],
    };
    for (final item in list) {
      final day = DateTime(item.at.year, item.at.month, item.at.day);
      if (!day.isBefore(todayStart)) {
        grouped['Today']!.add(item);
      } else if (day.isAtSameMomentAs(yesterdayStart)) {
        grouped['Yesterday']!.add(item);
      } else {
        grouped['Earlier']!.add(item);
      }
    }

    return HealthScaffold(
      title: 'Notifications Inbox',
      actions: [
        if (unread > 0 && !_showArchived)
          TextButton(
            onPressed: () => _inbox.change(() => _inbox.read.addAll(active.map((i) => i.id))),
            child: UText('Mark all as read', style: TextStyle(color: AppColors.primaryForestGreen, fontSize: 13)),
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          ChoiceRow(
            options: ['All', 'Unread ($unread)', 'Archived'],
            value: _showArchived ? 'Archived' : (_unreadOnly ? 'Unread ($unread)' : 'All'),
            onChanged: (v) => setState(() {
              _showArchived = v == 'Archived';
              _unreadOnly = v.startsWith('Unread');
            }),
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.notifications_none,
              title: _showArchived
                  ? 'No Archived Notifications'
                  : (_unreadOnly ? 'No Unread Notifications' : 'No Notifications Yet'),
              message: _showArchived
                  ? 'Notifications you archive will appear here.'
                  : (_unreadOnly ? 'You’re all caught up.' : 'Reminders will appear here once they come due.'),
            ),
          for (final label in const ['Today', 'Yesterday', 'Earlier'])
            if (grouped[label]!.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: UText(
                  label,
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final i in grouped[label]!) _buildItemCard(context, i),
            ],
        ],
      ),
    );
  }
}
