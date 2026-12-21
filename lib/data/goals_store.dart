import 'package:flutter/foundation.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';
import 'persist.dart';

/// Goals: real saved records per dog, not fixed demo data. Edits, completion,
/// archive and delete all change the one saved goal and persist to the
/// device, so they survive navigating away or restarting the app.
enum GoalStatus { active, completed, overdue }

enum GoalTracking { automatic, manual }

class GoalInfo {
  final String id;
  String dogName;
  String title;
  String category; // Training, S&C, Health, Sport
  GoalTracking tracking;

  /// Sessions, Repetitions, Duration, Distance or a custom unit.
  /// Null means an open-ended goal with no numerical target.
  String? targetUnit;
  num? targetValue;
  num current;
  GoalStatus status;
  String? priority; // Low / Medium / High, optional
  DateTime? dueDate;
  String? description;
  String? notes;
  List<String> linkedRecords;
  bool archived;
  DateTime? completedAt; // set when status becomes completed; never invented
  int recordVersion;

  GoalInfo({
    required this.id,
    required this.dogName,
    required this.title,
    required this.category,
    required this.tracking,
    this.targetUnit,
    this.targetValue,
    this.current = 0,
    this.status = GoalStatus.active,
    this.priority,
    this.dueDate,
    this.description,
    this.notes,
    List<String>? linkedRecords,
    this.archived = false,
    this.completedAt,
    this.recordVersion = 1,
  }) : linkedRecords = linkedRecords ?? [];

  bool get isMeasurable => targetUnit != null && targetValue != null && targetValue! > 0;

  /// 0..1 for measurable goals, null for open-ended goals (never invented).
  double? get progress => isMeasurable ? (current / targetValue!).clamp(0, 1).toDouble() : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dogName': dogName,
        'title': title,
        'category': category,
        'tracking': tracking.name,
        'targetUnit': targetUnit,
        'targetValue': targetValue,
        'current': current,
        'status': status.name,
        'priority': priority,
        'dueDate': dueDate?.toIso8601String(),
        'description': description,
        'notes': notes,
        'linkedRecords': linkedRecords,
        'archived': archived,
        'completedAt': completedAt?.toIso8601String(),
        'recordVersion': recordVersion,
      };

  factory GoalInfo.fromJson(Map m) => GoalInfo(
        id: m['id'],
        dogName: m['dogName'],
        title: m['title'],
        category: m['category'],
        tracking: GoalTracking.values.firstWhere((t) => t.name == m['tracking'], orElse: () => GoalTracking.manual),
        targetUnit: m['targetUnit'],
        targetValue: m['targetValue'],
        current: m['current'] ?? 0,
        status: GoalStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => GoalStatus.active),
        priority: m['priority'],
        dueDate: DateTime.tryParse('${m['dueDate'] ?? ''}'),
        description: m['description'],
        notes: m['notes'],
        linkedRecords: [for (final x in (m['linkedRecords'] as List? ?? [])) '$x'],
        archived: m['archived'] ?? false,
        completedAt: DateTime.tryParse('${m['completedAt'] ?? ''}'),
        recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
      );
}

class GoalsStore extends ChangeNotifier {
  GoalsStore._();
  static final GoalsStore instance = GoalsStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _goals.clear();
    notifyListeners();
  }

  final List<GoalInfo> _goals = [];
  int get activeCount => _goals.where((g) => !g.archived).length;
  String newId() => newSyncUuid();

  Future<void> load() async {
    final j = await Persist.read('store.goals');
    if (j is List && j.isNotEmpty) {
      _goals
        ..clear()
        ..addAll([for (final m in j.cast<Map>()) GoalInfo.fromJson(m)]);
      final hadDummy = _goals.any(_isIllustrativeSeedGoal);
      if (hadDummy) {
        _goals.removeWhere(_isIllustrativeSeedGoal);
        _save();
      }
    } else {
      _goals.clear();
    }
    notifyListeners();
  }

  static bool _isIllustrativeSeedGoal(GoalInfo g) {
    if (g.archived || g.recordVersion != 1) return false;
    return switch (g.title) {
      'Complete 20 Recall Sessions' => g.dogName == 'Murphy' && g.targetValue == 20,
      'Improve confidence around livestock' => g.dogName == 'Murphy' && g.tracking == GoalTracking.manual,
      'Swim 2 km in total' => g.dogName == 'Murphy' && g.targetUnit == 'Distance (km)',
      'Record weight every month' => g.dogName == 'Murphy' && g.category == 'Health',
      'Pass BH' => g.dogName == 'Murphy' && g.status == GoalStatus.completed,
      '50 heelwork sessions' => g.dogName == 'Bella' && g.targetValue == 50,
      _ => false,
    };
  }

  void _save() => Persist.write('store.goals', [for (final g in _goals) g.toJson()]);

  List<GoalInfo> goalsFor(String dogName, {bool archived = false}) =>
      _goals.where((g) => g.dogName == dogName && g.archived == archived).toList();

  GoalInfo? byId(String id) => _goals.where((g) => g.id == id).firstOrNull;

  void save(GoalInfo g) {
    final existed = _goals.any((x) => x.id == g.id);
    if (!existed) _goals.add(g);
    _touch();
    final dogId = DogsStore.instance.dogIdForName(g.dogName);
    if (isValidUuid(g.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'goal',
        recordId: g.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? g.recordVersion : 0,
        payload: _toSyncPayload(g, dogId),
      );
    }
  }

  void setStatus(GoalInfo g, GoalStatus s) {
    final prevStatus = g.status.name.toUpperCase();
    g.status = s;
    if (s == GoalStatus.completed) g.completedAt ??= DateTime.now();
    _touch();
    if (isValidUuid(g.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'goal',
        recordId: g.id,
        actionType: 'UPDATE',
        baseVersion: g.recordVersion,
        payload: {
          'status': g.status.name.toUpperCase(),
          'completedAt': g.completedAt?.toUtc().toIso8601String(),
        },
        baseSnapshot: {'status': prevStatus},
      );
    }
  }

  void setCurrent(GoalInfo g, num v) {
    final prev = g.current;
    g.current = v;
    _touch();
    if (isValidUuid(g.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'goal',
        recordId: g.id,
        actionType: 'UPDATE',
        baseVersion: g.recordVersion,
        payload: {'currentValue': v},
        baseSnapshot: {'currentValue': prev},
      );
    }
  }

  void setArchived(GoalInfo g, bool v) {
    final prev = g.archived;
    g.archived = v;
    _touch();
    if (isValidUuid(g.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'goal',
        recordId: g.id,
        actionType: 'ARCHIVE',
        baseVersion: g.recordVersion,
        payload: {'isArchived': v},
        baseSnapshot: {'isArchived': prev},
      );
    }
  }

  void delete(String id) {
    final existing = byId(id);
    _goals.removeWhere((g) => g.id == id);
    _touch();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'goal',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  void applyCloudDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      _goals.removeWhere((g) => g.id == recordId);
      _touch();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;

    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final dogName = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final trackingStr = '${rec['trackingMode'] ?? 'MANUAL'}'.toLowerCase();
    final statusStr = '${rec['status'] ?? 'ACTIVE'}'.toLowerCase();
    final tracking = GoalTracking.values.firstWhere(
      (t) => t.name == trackingStr,
      orElse: () => GoalTracking.manual,
    );
    final status = GoalStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => GoalStatus.active,
    );
    final rawLinked = rec['linkedRecordIds'];
    final linked = [
      for (final x in (rawLinked is List ? rawLinked : const [])) '$x',
    ];

    final idx = _goals.indexWhere((g) => g.id == recordId);
    if (idx >= 0) {
      final g = _goals[idx];
      g.dogName = dogName;
      g.title = (rec['title'] as String?) ?? g.title;
      g.category = (rec['category'] as String?) ?? g.category;
      g.tracking = tracking;
      g.targetUnit = rec['targetUnit'] as String?;
      g.targetValue = parseSyncDouble(rec['targetValue']);
      g.current = parseSyncDouble(rec['currentValue']) ?? g.current;
      g.status = status;
      g.priority = rec['priority'] as String?;
      g.dueDate = parseSyncDate(rec['dueDate']);
      g.description = rec['description'] as String?;
      g.notes = rec['notes'] as String?;
      g.linkedRecords = linked;
      g.archived = (rec['isArchived'] as bool?) ?? g.archived;
      g.completedAt = parseSyncDate(rec['completedAt']);
      g.recordVersion = version;
    } else {
      _goals.add(
        GoalInfo(
          id: recordId,
          dogName: dogName,
          title: (rec['title'] as String?) ?? 'Goal',
          category: (rec['category'] as String?) ?? 'Training',
          tracking: tracking,
          targetUnit: rec['targetUnit'] as String?,
          targetValue: parseSyncDouble(rec['targetValue']),
          current: parseSyncDouble(rec['currentValue']) ?? 0,
          status: status,
          priority: rec['priority'] as String?,
          dueDate: parseSyncDate(rec['dueDate']),
          description: rec['description'] as String?,
          notes: rec['notes'] as String?,
          linkedRecords: linked,
          archived: (rec['isArchived'] as bool?) ?? false,
          completedAt: parseSyncDate(rec['completedAt']),
          recordVersion: version,
        ),
      );
    }
    _touch();
  }

  Map<String, dynamic> _toSyncPayload(GoalInfo g, String dogId) => {
        'dogId': dogId,
        'title': g.title,
        'category': g.category,
        'trackingMode': g.tracking.name.toUpperCase(),
        'targetUnit': g.targetUnit,
        'targetValue': g.targetValue,
        'currentValue': g.current,
        'status': g.status.name.toUpperCase(),
        'priority': g.priority,
        'dueDate': g.dueDate?.toUtc().toIso8601String(),
        'description': g.description,
        'notes': g.notes,
        'linkedRecordIds': g.linkedRecords,
        'completedAt': g.completedAt?.toUtc().toIso8601String(),
        'isArchived': g.archived,
      };

  void _touch() {
    _save();
    notifyListeners();
  }
}
