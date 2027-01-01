import 'package:flutter/foundation.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';
import 'persist.dart';

/// In-memory Health data, kept per dog so one dog's records never appear on
/// another dog's profile. Synchronised offline-first with `/api/v1/sync`.
class WeightEntry {
  final String id;
  DateTime date;
  double value;
  String unit; // 'kg' | 'lb' — the unit the record was entered in
  String? time;
  String notes;
  int recordVersion;
  WeightEntry({
    required this.id,
    required this.date,
    required this.value,
    this.unit = 'kg',
    this.time,
    this.notes = '',
    this.recordVersion = 1,
  });
  double get kg => unit == 'lb' ? value * 0.45359237 : value;
}

class BcsEntry {
  final String id;
  DateTime date;
  int score; // 1..9
  String notes;
  int recordVersion;
  BcsEntry({
    required this.id,
    required this.date,
    required this.score,
    this.notes = '',
    this.recordVersion = 1,
  });
}

enum ReminderType {
  medication,
  supplement,
  vaccination,
  titreTest,
  parasite,
  vetAppointment,
  rehabAppointment,
  reproductiveHealth,
  other,
}

extension ReminderTypeLabel on ReminderType {
  String get label => switch (this) {
        ReminderType.medication => 'Medication',
        ReminderType.supplement => 'Supplement',
        ReminderType.vaccination => 'Vaccination',
        ReminderType.titreTest => 'Titre Test',
        ReminderType.parasite => 'Parasite Prevention',
        ReminderType.vetAppointment => 'Vet Appointment',
        ReminderType.rehabAppointment => 'Rehabilitation Appointment',
        ReminderType.reproductiveHealth => 'Reproductive Health',
        ReminderType.other => 'Other',
      };
}

class HealthReminder {
  final String id;
  String title;
  DateTime due; // date (+ primary time when [hasTime])
  bool hasTime;
  List<String> reminderTimes; // e.g. ['08:00', '20:00']
  ReminderType type;
  String repeat; // None | Daily | Weekly | Monthly | Custom
  DateTime? repeatEndDate; // inclusive end date, null = ongoing
  int customInterval; // e.g. every N days/weeks/months
  String customUnit; // Days | Weeks | Months
  List<int> customWeekdays; // ISO weekdays 1..7 (Mon..Sun)
  String? linkedRecord; // display title or legacy label
  String? linkedRecordId; // actual HealthLog / Weight / BCS ID
  String notes;
  String? notify; // null = notifications off
  int? customNotifyAmount;
  String? customNotifyUnit; // Minutes | Hours | Days
  bool completed;
  int recordVersion;
  HealthReminder({
    required this.id,
    required this.title,
    required this.due,
    this.hasTime = false,
    List<String>? reminderTimes,
    this.type = ReminderType.other,
    this.repeat = 'None',
    this.repeatEndDate,
    this.customInterval = 1,
    this.customUnit = 'Days',
    List<int>? customWeekdays,
    this.linkedRecord,
    this.linkedRecordId,
    this.notes = '',
    this.notify,
    this.customNotifyAmount,
    this.customNotifyUnit,
    this.completed = false,
    this.recordVersion = 1,
  })  : reminderTimes = reminderTimes ??
            (hasTime
                ? [
                    '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}',
                  ]
                : []),
        customWeekdays = customWeekdays ?? const [];

  /// Returns all scheduled dates within [rangeStart..rangeEnd] inclusive,
  /// respecting [repeatEndDate] inclusive.
  List<DateTime> occurrencesInRange(DateTime rangeStart, DateTime rangeEnd) {
    final start = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
    final endCap = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
    final effectiveEnd = repeatEndDate == null
        ? endCap
        : (DateTime(repeatEndDate!.year, repeatEndDate!.month, repeatEndDate!.day).isBefore(endCap)
            ? DateTime(repeatEndDate!.year, repeatEndDate!.month, repeatEndDate!.day)
            : endCap);
    final anchor = DateTime(due.year, due.month, due.day);
    if (anchor.isAfter(effectiveEnd)) return const [];

    if (completed || repeat == 'None') {
      if (!anchor.isBefore(start) && !anchor.isAfter(effectiveEnd)) {
        return [anchor];
      }
      return const [];
    }

    final out = <DateTime>[];
    if (repeat == 'Daily' || (repeat == 'Custom' && customUnit == 'Days')) {
      final stepDays = repeat == 'Custom' ? (customInterval < 1 ? 1 : customInterval) : 1;
      var cur = anchor;
      if (cur.isBefore(start)) {
        final diff = start.difference(cur).inDays;
        final hops = (diff / stepDays).ceil();
        cur = cur.add(Duration(days: hops * stepDays));
      }
      while (!cur.isAfter(effectiveEnd)) {
        out.add(cur);
        cur = cur.add(Duration(days: stepDays));
      }
      return out;
    }

    if (repeat == 'Weekly') {
      var cur = anchor;
      if (cur.isBefore(start)) {
        final diff = start.difference(cur).inDays;
        final hops = (diff / 7).ceil();
        cur = cur.add(Duration(days: hops * 7));
      }
      while (!cur.isAfter(effectiveEnd)) {
        out.add(cur);
        cur = cur.add(const Duration(days: 7));
      }
      return out;
    }

    if (repeat == 'Custom' && customUnit == 'Weeks') {
      final intervalWeeks = customInterval < 1 ? 1 : customInterval;
      final daysSet = customWeekdays.isEmpty ? {anchor.weekday} : customWeekdays.toSet();
      final anchorWeekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
      var cur = start.isAfter(anchor) ? start : anchor;
      while (!cur.isAfter(effectiveEnd)) {
        if (daysSet.contains(cur.weekday)) {
          final curWeekStart = cur.subtract(Duration(days: cur.weekday - 1));
          final weeksDiff = curWeekStart.difference(anchorWeekStart).inDays ~/ 7;
          if (weeksDiff >= 0 && weeksDiff % intervalWeeks == 0) {
            out.add(cur);
          }
        }
        cur = cur.add(const Duration(days: 1));
      }
      return out;
    }

    if (repeat == 'Monthly' || (repeat == 'Custom' && customUnit == 'Months')) {
      final stepMonths = repeat == 'Custom' ? (customInterval < 1 ? 1 : customInterval) : 1;
      var m = 0;
      while (true) {
        final targetMonth = anchor.month + m * stepMonths;
        final yr = anchor.year + ((targetMonth - 1) ~/ 12);
        final mo = ((targetMonth - 1) % 12) + 1;
        final maxDay = DateTime(yr, mo + 1, 0).day;
        final cur = DateTime(yr, mo, anchor.day > maxDay ? maxDay : anchor.day);
        if (cur.isAfter(effectiveEnd)) break;
        if (!cur.isBefore(start)) out.add(cur);
        m++;
        if (m > 240) break;
      }
      return out;
    }

    return [if (!anchor.isBefore(start) && !anchor.isAfter(effectiveEnd)) anchor];
  }

  /// Human-readable notification offset label.
  String get notifyDisplayLabel {
    if (notify == null) return 'Off';
    if (notify == 'Custom' && customNotifyAmount != null && customNotifyUnit != null) {
      final unit = customNotifyAmount == 1
          ? customNotifyUnit!.replaceAll(RegExp(r's$'), '')
          : customNotifyUnit!;
      return '$customNotifyAmount $unit before';
    }
    return notify!;
  }

  /// Human-readable schedule summary for display in details and forms.
  String get scheduleSummary {
    final parts = <String>[];
    if (repeat == 'None') {
      parts.add('One-time');
    } else if (repeat == 'Custom') {
      final u = customInterval == 1
          ? customUnit.toLowerCase().replaceAll(RegExp(r's$'), '')
          : customUnit.toLowerCase();
      var base = customInterval == 1 ? 'Every $u' : 'Every $customInterval $u';
      if (customUnit == 'Weeks' && customWeekdays.isNotEmpty) {
        const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
        final sorted = List<int>.from(customWeekdays)..sort();
        base += ' (${sorted.map((d) => names[d] ?? '').join(', ')})';
      }
      parts.add(base);
    } else {
      parts.add(repeat);
    }
    if (reminderTimes.isNotEmpty) {
      parts.add('at ${reminderTimes.join(', ')}');
    }
    if (repeat != 'None') {
      if (repeatEndDate != null) {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        parts.add('until ${repeatEndDate!.day} ${months[repeatEndDate!.month - 1]} ${repeatEndDate!.year}');
      } else {
        parts.add('Ongoing');
      }
    }
    return parts.join(' · ');
  }
}

/// A generic dated record in a Health category (Parasite Prevention,
/// Reproductive Health areas, …). [fields] holds the category-specific values.
class HealthLog {
  final String id;
  final String area;
  String title;
  DateTime date;
  Map<String, String> fields;
  String notes;
  int recordVersion;
  HealthLog({
    required this.id,
    required this.area,
    required this.title,
    required this.date,
    Map<String, String>? fields,
    this.notes = '',
    this.recordVersion = 1,
  }) : fields = fields ?? {};
}

class HealthStore extends ChangeNotifier {
  HealthStore._();
  static final HealthStore instance = HealthStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _weights.clear();
    _bcs.clear();
    _reminders.clear();
    _logs.clear();
    notifyListeners();
  }

  final Map<String, List<WeightEntry>> _weights = {};
  final Map<String, List<BcsEntry>> _bcs = {};
  final Map<String, List<HealthReminder>> _reminders = {};
  final Map<String, List<HealthLog>> _logs = {};
  String newId() => newSyncUuid();

  // ── Weight ──────────────────────────────────────────────────────────────
  List<WeightEntry> weights(String dog) {
    final l = List<WeightEntry>.from(_weights[dog] ?? const []);
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  void saveWeight(String dog, WeightEntry e) {
    final l = _weights.putIfAbsent(dog, () => []);
    final i = l.indexWhere((x) => x.id == e.id);
    final existed = i >= 0;
    if (existed) {
      l[i] = e;
    } else {
      l.add(e);
    }
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(e.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: e.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? e.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'category': 'WEIGHT',
          'area': 'Weight',
          'title': '${e.value} ${e.unit}',
          'recordedAt': e.date.toUtc().toIso8601String(),
          'recordedTimeLabel': e.time,
          'numericValue': e.value,
          'unit': e.unit,
          'notes': e.notes,
        },
      );
    }
  }

  void deleteWeight(String dog, String id) {
    final existing = _weights[dog]?.where((e) => e.id == id).firstOrNull;
    _weights[dog]?.removeWhere((e) => e.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  // ── Body condition ──────────────────────────────────────────────────────
  List<BcsEntry> bcs(String dog) {
    final l = List<BcsEntry>.from(_bcs[dog] ?? const []);
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  void saveBcs(String dog, BcsEntry e) {
    final l = _bcs.putIfAbsent(dog, () => []);
    final i = l.indexWhere((x) => x.id == e.id);
    final existed = i >= 0;
    if (existed) {
      l[i] = e;
    } else {
      l.add(e);
    }
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(e.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: e.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? e.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'category': 'BCS',
          'area': 'Body Condition',
          'title': 'BCS ${e.score}/9',
          'recordedAt': e.date.toUtc().toIso8601String(),
          'numericValue': e.score,
          'unit': 'score',
          'notes': e.notes,
        },
      );
    }
  }

  void deleteBcs(String dog, String id) {
    final existing = _bcs[dog]?.where((e) => e.id == id).firstOrNull;
    _bcs[dog]?.removeWhere((e) => e.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  // ── Reminders / appointments ────────────────────────────────────────────
  List<HealthReminder> reminders(String dog) => List.of(_reminders[dog] ?? const []);

  /// Future, not-completed items, soonest first.
  List<HealthReminder> upcoming(String dog) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final l = reminders(dog).where((r) {
      if (r.completed) return false;
      return r.hasTime ? !r.due.isBefore(now) : !r.due.isBefore(today);
    }).toList();
    l.sort((a, b) => a.due.compareTo(b.due));
    return l;
  }

  List<HealthReminder> completed(String dog) {
    final l = reminders(dog).where((r) => r.completed).toList();
    l.sort((a, b) => b.due.compareTo(a.due));
    return l;
  }

  /// Not completed and already past.
  List<HealthReminder> overdue(String dog) {
    final up = upcoming(dog).map((e) => e.id).toSet();
    final l = reminders(dog).where((r) => !r.completed && !up.contains(r.id)).toList();
    l.sort((a, b) => b.due.compareTo(a.due));
    return l;
  }

  void saveReminder(String dog, HealthReminder r) {
    final l = _reminders.putIfAbsent(dog, () => []);
    final i = l.indexWhere((x) => x.id == r.id);
    final existed = i >= 0;
    if (existed) {
      l[i] = r;
    } else {
      l.add(r);
    }
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(r.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_reminder',
        recordId: r.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? r.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'title': r.title,
          'category': _reminderTypeToApi(r.type),
          'dueAt': r.due.toUtc().toIso8601String(),
          'hasTime': r.hasTime,
          'repeatRule': r.repeat,
          if (isValidUuid(r.linkedRecord)) 'linkedRecordId': r.linkedRecord,
          'notifyOffset': r.notify,
          'notes': r.notes,
          'isCompleted': r.completed,
          if (r.completed) 'completedAt': DateTime.now().toUtc().toIso8601String(),
        },
      );
    }
  }

  void deleteReminder(String dog, String id) {
    final existing = _reminders[dog]?.where((r) => r.id == id).firstOrNull;
    _reminders[dog]?.removeWhere((r) => r.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_reminder',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  void touch() => notifyListeners();

  // ── Generic logs ────────────────────────────────────────────────────────
  List<HealthLog> logs(String dog, String area) {
    final l = (_logs[dog] ?? const <HealthLog>[]).where((x) => x.area == area).toList();
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  List<HealthLog> allLogs(String dog) => List.of(_logs[dog] ?? const []);

  void saveLog(String dog, HealthLog e) {
    final l = _logs.putIfAbsent(dog, () => []);
    final i = l.indexWhere((x) => x.id == e.id);
    final existed = i >= 0;
    if (existed) {
      l[i] = e;
    } else {
      l.add(e);
    }
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(e.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: e.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? e.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'category': _areaToHealthCategory(e.area),
          'area': e.area,
          'title': e.title,
          'recordedAt': e.date.toUtc().toIso8601String(),
          'fields': e.fields,
          'notes': e.notes,
        },
      );
    }
  }

  void deleteLog(String dog, String id) {
    final existing = _logs[dog]?.where((e) => e.id == id).firstOrNull;
    _logs[dog]?.removeWhere((e) => e.id == id);
    for (final other in _logs[dog] ?? const <HealthLog>[]) {
      final removeKeys = <String>[];
      for (final entry in other.fields.entries) {
        if (entry.key.startsWith('_')) continue;
        if (entry.value == id) {
          removeKeys.add(entry.key);
        } else if (entry.value.contains('|')) {
          final kept = entry.value.split('|').where((v) => v.isNotEmpty && v != id).toList();
          if (kept.isEmpty) {
            removeKeys.add(entry.key);
          } else if (kept.length != entry.value.split('|').length) {
            other.fields[entry.key] = kept.join('|');
          }
        }
      }
      for (final k in removeKeys) {
        other.fields.remove(k);
      }
    }
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'health_record',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  /// Applies a cloud delta for `health_record` (weight, BCS, or category log).
  void applyHealthRecordDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _weights.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      for (final l in _bcs.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      for (final l in _logs.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final cat = '${rec['category'] ?? 'OTHER'}'.toUpperCase();
    final recordedAt = parseSyncDate(rec['recordedAt']) ?? DateTime.now();

    if (cat == 'WEIGHT') {
      for (final l in _weights.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      final list = _weights.putIfAbsent(dog, () => []);
      final entry = WeightEntry(
        id: recordId,
        date: recordedAt,
        value: parseSyncDouble(rec['numericValue']) ?? 0,
        unit: (rec['unit'] as String?) ?? 'kg',
        time: rec['recordedTimeLabel'] as String?,
        notes: (rec['notes'] as String?) ?? '',
        recordVersion: version,
      );
      list.add(entry);
    } else if (cat == 'BCS') {
      for (final l in _bcs.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      final list = _bcs.putIfAbsent(dog, () => []);
      final entry = BcsEntry(
        id: recordId,
        date: recordedAt,
        score: (parseSyncDouble(rec['numericValue'])?.round() ?? 5).clamp(1, 9),
        notes: (rec['notes'] as String?) ?? '',
        recordVersion: version,
      );
      list.add(entry);
    } else {
      for (final l in _logs.values) {
        l.removeWhere((e) => e.id == recordId);
      }
      final list = _logs.putIfAbsent(dog, () => []);
      final rawFields = rec['fields'] is Map ? rec['fields'] as Map : const {};
      final entry = HealthLog(
        id: recordId,
        area: _normalizeHealthArea(rec['area'] as String?, cat),
        title: (rec['title'] as String?) ?? '',
        date: recordedAt,
        fields: _extractSyncFields(rawFields),
        notes: (rec['notes'] as String?) ?? '',
        recordVersion: version,
      );
      list.add(entry);
    }
    notifyListeners();
  }

  /// Applies a cloud delta for `health_reminder`.
  void applyHealthReminderDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _reminders.values) {
        l.removeWhere((r) => r.id == recordId);
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    // Ensure each reminder ID exists under only its owning dog bucket.
    for (final l in _reminders.values) {
      l.removeWhere((r) => r.id == recordId);
    }
    final list = _reminders.putIfAbsent(dog, () => []);
    final item = HealthReminder(
      id: recordId,
      title: (rec['title'] as String?) ?? 'Reminder',
      due: parseSyncDate(rec['dueAt']) ?? DateTime.now(),
      hasTime: (rec['hasTime'] as bool?) ?? false,
      type: _apiToReminderType('${rec['category'] ?? 'OTHER'}'),
      repeat: (rec['repeatRule'] as String?) ?? 'None',
      linkedRecord: rec['linkedRecordId'] as String?,
      notes: (rec['notes'] as String?) ?? '',
      notify: rec['notifyOffset'] as String?,
      completed: (rec['isCompleted'] as bool?) ?? false,
      recordVersion: version,
    );
    list.add(item);
    notifyListeners();
  }

  static String _reminderTypeToApi(ReminderType t) => switch (t) {
        ReminderType.medication => 'MEDICATION',
        ReminderType.supplement => 'SUPPLEMENT',
        ReminderType.vaccination => 'VACCINATION',
        ReminderType.titreTest => 'TITRE_TEST',
        ReminderType.parasite => 'PARASITE',
        ReminderType.vetAppointment => 'VET_APPOINTMENT',
        ReminderType.rehabAppointment => 'REHAB_APPOINTMENT',
        ReminderType.reproductiveHealth => 'REPRODUCTIVE_HEALTH',
        ReminderType.other => 'OTHER',
      };

  static ReminderType _apiToReminderType(String raw) => switch (raw.toUpperCase()) {
        'MEDICATION' => ReminderType.medication,
        'SUPPLEMENT' => ReminderType.supplement,
        'VACCINATION' => ReminderType.vaccination,
        'TITRE_TEST' => ReminderType.titreTest,
        'PARASITE' => ReminderType.parasite,
        'VET_APPOINTMENT' => ReminderType.vetAppointment,
        'REHAB_APPOINTMENT' => ReminderType.rehabAppointment,
        'REPRODUCTIVE_HEALTH' => ReminderType.reproductiveHealth,
        _ => ReminderType.other,
      };

  static const Set<String> _knownAreas = {
    'parasite',
    'medication',
    'supplement',
    'vaccination',
    'titre',
    'vet',
    'allergy',
    'injury',
    'rehab',
    'document',
    'heat',
    'mating',
    'pregnancy',
    'whelping',
    'male',
    'spayneuter',
    'other',
  };

  static String _normalizeHealthArea(String? rawArea, [String category = 'OTHER']) {
    final trimmed = (rawArea ?? '').trim().toLowerCase();
    if (_knownAreas.contains(trimmed)) return trimmed;
    final probe = trimmed.isNotEmpty ? trimmed : category.trim().toLowerCase();
    if (probe.contains('supplem')) return 'supplement';
    if (probe.contains('medic')) return 'medication';
    if (probe.contains('vaccin')) return 'vaccination';
    if (probe.contains('titre')) return 'titre';
    if (probe.contains('parasite') || probe.contains('flea') || probe.contains('worm')) return 'parasite';
    if (probe.contains('vet')) return 'vet';
    if (probe.contains('allerg')) return 'allergy';
    if (probe.contains('rehab') || probe.contains('treat')) return 'rehab';
    if (probe.contains('injur')) return 'injury';
    if (probe.contains('doc')) return 'document';
    if (probe.contains('spay') || probe.contains('neuter')) return 'spayneuter';
    if (probe.contains('whelping') || probe.contains('litter')) return 'whelping';
    if (probe.contains('pregnan')) return 'pregnancy';
    if (probe.contains('mating')) return 'mating';
    if (probe.contains('male')) return 'male';
    if (probe.contains('heat') || probe.contains('season') || probe.contains('reprod')) return 'heat';
    return 'other';
  }

  static Map<String, String> _extractSyncFields(Map rawFields) {
    final out = <String, String>{};
    for (final e in rawFields.entries) {
      final k = '${e.key}';
      final v = e.value;
      if (v == null || k == 'webCategory' || k == 'mediaIds') continue;
      if (k == 'details' && v is Map) {
        for (final d in v.entries) {
          if (d.value != null && '${d.value}'.trim().isNotEmpty) {
            out['${d.key}'] = '${d.value}';
          }
        }
        continue;
      }
      if (k == 'prescribedBy' && '$v'.trim().isNotEmpty) {
        out['Prescribed By'] = '$v';
      } else if (k == 'administrationMethod' && '$v'.trim().isNotEmpty) {
        out['Administration Method'] = '$v';
      } else if (k == 'isActiveTreatment' && v is bool) {
        out['Status'] = v ? 'Active' : 'Completed';
      } else if (v is! Map && v is! List && '$v'.trim().isNotEmpty) {
        out[k] = '$v';
      }
    }
    return out;
  }

  static String _areaToHealthCategory(String area) {
    final lower = area.toLowerCase();
    if (lower.contains('weight')) return 'WEIGHT';
    if (lower.contains('bcs') || lower.contains('body condition')) return 'BCS';
    if (lower.contains('medic')) return 'MEDICATION';
    if (lower.contains('vaccin')) return 'VACCINATION';
    if (lower.contains('parasite') || lower.contains('flea') || lower.contains('worm')) return 'PARASITE';
    if (lower.contains('injur')) return 'INJURY';
    if (lower.contains('vet')) return 'VET_VISIT';
    if (lower.contains('treat')) return 'TREATMENT';
    if (lower.contains('supplem')) return 'SUPPLEMENT';
    if (lower.contains('allerg')) return 'ALLERGY';
    if (lower.contains('reprod') || lower.contains('season') || lower.contains('heat') || lower.contains('litter')) {
      return 'REPRODUCTIVE';
    }
    return 'OTHER';
  }

  /// Records held by this store for [dog] (weights, BCS and category logs).
  int recordCount(String dog) =>
      (_weights[dog]?.length ?? 0) + (_bcs[dog]?.length ?? 0) + (_logs[dog]?.length ?? 0);


  // ── Persistence ─────────────────────────────────────────────────────────
  bool _loading = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_loading) _save();
  }

  void _save() => Persist.write('store.health', {
        'weights': {for (final e in _weights.entries) e.key: [for (final w in e.value) {'id': w.id, 'date': w.date.toIso8601String(), 'value': w.value, 'unit': w.unit, 'time': w.time, 'notes': w.notes, 'recordVersion': w.recordVersion}]},
        'bcs': {for (final e in _bcs.entries) e.key: [for (final b in e.value) {'id': b.id, 'date': b.date.toIso8601String(), 'score': b.score, 'notes': b.notes, 'recordVersion': b.recordVersion}]},
        'reminders': {
          for (final e in _reminders.entries)
            e.key: [
              for (final r in e.value)
                {
                  'id': r.id,
                  'title': r.title,
                  'due': r.due.toIso8601String(),
                  'hasTime': r.hasTime,
                  'reminderTimes': r.reminderTimes,
                  'type': r.type.name,
                  'repeat': r.repeat,
                  if (r.repeatEndDate != null) 'repeatEndDate': r.repeatEndDate!.toIso8601String(),
                  'customInterval': r.customInterval,
                  'customUnit': r.customUnit,
                  'customWeekdays': r.customWeekdays,
                  'linked': r.linkedRecord,
                  if (r.linkedRecordId != null) 'linkedId': r.linkedRecordId,
                  'notes': r.notes,
                  'notify': r.notify,
                  if (r.customNotifyAmount != null) 'customNotifyAmount': r.customNotifyAmount,
                  if (r.customNotifyUnit != null) 'customNotifyUnit': r.customNotifyUnit,
                  'completed': r.completed,
                  'recordVersion': r.recordVersion,
                }
            ]
        },
        'logs': {for (final e in _logs.entries) e.key: [for (final l in e.value) {'id': l.id, 'area': l.area, 'title': l.title, 'date': l.date.toIso8601String(), 'fields': l.fields, 'notes': l.notes, 'recordVersion': l.recordVersion}]},
      });

  Future<void> load() async {
    final j = await Persist.read('store.health');
    if (j is! Map) return;
    _loading = true;
    try {
      List<Map> L(Object? v) => [for (final x in (v as List? ?? [])) x as Map];
      Map<String, List<T>> M<T>(Object? v, T Function(Map) f) =>
          {for (final e in ((v as Map?) ?? {}).entries) e.key as String: [for (final x in L(e.value)) f(x)]};
      _weights
        ..clear()
        ..addAll(M(j['weights'], (m) => WeightEntry(id: m['id'], date: DateTime.parse(m['date']), value: (m['value'] as num).toDouble(), unit: m['unit'] ?? 'kg', time: m['time'], notes: m['notes'] ?? '', recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1)));
      _bcs
        ..clear()
        ..addAll(M(j['bcs'], (m) => BcsEntry(id: m['id'], date: DateTime.parse(m['date']), score: m['score'], notes: m['notes'] ?? '', recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1)));
      _reminders
        ..clear()
        ..addAll(M(
            j['reminders'],
            (m) => HealthReminder(
                  id: m['id'],
                  title: m['title'],
                  due: DateTime.parse(m['due']),
                  hasTime: m['hasTime'] ?? false,
                  reminderTimes: [for (final t in (m['reminderTimes'] as List? ?? const [])) '$t'],
                  type: ReminderType.values.firstWhere((t) => t.name == m['type'], orElse: () => ReminderType.other),
                  repeat: m['repeat'] ?? 'None',
                  repeatEndDate: m['repeatEndDate'] != null ? DateTime.tryParse('${m['repeatEndDate']}') : null,
                  customInterval: (m['customInterval'] as num?)?.toInt() ?? 1,
                  customUnit: m['customUnit'] ?? 'Days',
                  customWeekdays: [for (final w in (m['customWeekdays'] as List? ?? const [])) (w as num).toInt()],
                  linkedRecord: m['linked'],
                  linkedRecordId: m['linkedId'],
                  notes: m['notes'] ?? '',
                  notify: m['notify'],
                  customNotifyAmount: (m['customNotifyAmount'] as num?)?.toInt(),
                  customNotifyUnit: m['customNotifyUnit'],
                  completed: m['completed'] ?? false,
                  recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
                )));
      _dedupeMapById(_reminders, (r) => r.id);
      _logs
        ..clear()
        ..addAll(M(j['logs'], (m) => HealthLog(id: m['id'], area: _normalizeHealthArea(m['area'] as String?), title: m['title'] ?? '', date: DateTime.parse(m['date']), fields: {for (final e in ((m['fields'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'}, notes: m['notes'] ?? '', recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1)));
      _dedupeMapById(_logs, (l) => l.id);
    } catch (_) {
    } finally {
      _loading = false;
      super.notifyListeners();
    }
  }

  /// Keeps only the most recently synced copy of any record ID across dog buckets
  /// (repairs older cross-dog fallback duplicates stored before all dogs synced).
  static void _dedupeMapById<T>(Map<String, List<T>> map, String Function(T) idOf) {
    final seen = <String>{};
    for (final list in map.values.toList().reversed) {
      list.removeWhere((item) => !seen.add(idOf(item)));
    }
  }

}
