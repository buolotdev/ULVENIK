import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/sport_store.dart';

/// Device notifications for upcoming competitions. Every change to the sport
/// records re-plans them, so edits, cancellations, archiving, deletion and
/// restore need no separate handling.
class CompetitionReminders {
  CompetitionReminders._();
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _payload = 'competition';
  static Future<void> _queue = Future.value();

  static bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_ulvenik'),
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
    );
    _ready = true;
  }

  /// Asks the system for permission. False if refused or unavailable.
  static Future<bool> requestPermission() async {
    if (!_supported) return false;
    try {
      await _init();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (_) {
      return false;
    }
  }

  static void schedule(List<({String dog, Competition competition})> all) {
    if (!_supported) return;
    _queue = _queue.then((_) => _schedule(all)).catchError((Object _) {});
  }

  /// A stable notification id from the record id.
  static int _id(String s) => s.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0x7fffffff);

  static String _body(String dog, Competition c) =>
      '$dog · ${c.sportName}${c.location.isEmpty ? '' : ' · ${c.location}'}';

  /// Which pending notifications to cancel and which to (re)schedule.
  ///
  /// Android delivers inexact alarms a little late, so a reminder that is due
  /// but still pending must be left alone: cancelling it would lose it. It is
  /// only cancelled when its record no longer asks for exactly that reminder.
  @visibleForTesting
  static ({List<int> cancel, List<({int id, String payload, DateTime at, String title, String body})> add}) plan(
      List<({String dog, Competition competition})> all, List<({int id, String? payload})> pending, DateTime now) {
    final wanted = <int, ({int id, String payload, DateTime at, String title, String body})>{};
    for (final e in all) {
      final c = e.competition;
      final at = c.reminderAt;
      if (at == null) continue;
      final body = _body(e.dog, c);
      wanted[_id(c.id)] = (
        id: _id(c.id),
        payload: '$_payload|${at.millisecondsSinceEpoch}|${c.name}|$body',
        at: at,
        title: c.name,
        body: body,
      );
    }
    return (
      cancel: [
        for (final p in pending)
          if ((p.payload ?? '').split('|').first == _payload && wanted[p.id]?.payload != p.payload) p.id
      ],
      add: [
        for (final w in wanted.values)
          if (w.at.isAfter(now)) w
      ],
    );
  }

  static Future<void> _schedule(List<({String dog, Competition competition})> all) async {
    await _init();
    final pending = await _plugin.pendingNotificationRequests();
    final p = plan(all, [for (final x in pending) (id: x.id, payload: x.payload)], DateTime.now());
    for (final id in p.cancel) {
      await _plugin.cancel(id: id);
    }
    for (final w in p.add) {
      await _plugin.zonedSchedule(
        id: w.id,
        title: w.title,
        body: w.body,
        scheduledDate: tz.TZDateTime.from(w.at, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('competitions', 'Competition reminders',
              channelDescription: 'Reminders before competitions and trials',
              importance: Importance.high,
              priority: Priority.high),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: w.payload,
      );
    }
  }
}
