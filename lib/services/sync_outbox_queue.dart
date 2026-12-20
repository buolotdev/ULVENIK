import 'package:uuid/uuid.dart';
import '../data/persist.dart';

/// Priority tiers matching Backend Part 3 pp. 7-8:
///  1 = Highest (Dogs, Sessions, Health, Goals)
///  2 = Medium  (Timeline, Libraries, Skills, S&C, Trainer/Sport Packs)
///  3 = Lower   (Media Metadata)
int syncPriorityForEntity(String entityType) {
  return switch (entityType) {
    'dog' ||
    'session' ||
    'health_record' ||
    'health_reminder' ||
    'goal' =>
      1,
    'media' || 'media_collection' => 3,
    _ => 2,
  };
}

class SyncQueuedOperation {
  final String operationId;
  final String entityType;
  final String recordId;
  final String actionType; // CREATE | UPDATE | ARCHIVE | DELETE
  final int baseVersion;
  final DateTime clientTimestamp;
  final Map<String, dynamic>? payload;
  final Map<String, dynamic>? baseSnapshot;
  String status; // WAITING_TO_SYNC | SYNCING | RETRY_PENDING | CONFLICT_DETECTED | FAILED
  int retryCount;
  DateTime? nextRetryAt;
  String? lastError;

  SyncQueuedOperation({
    required this.operationId,
    required this.entityType,
    required this.recordId,
    required this.actionType,
    required this.baseVersion,
    required this.clientTimestamp,
    this.payload,
    this.baseSnapshot,
    this.status = 'WAITING_TO_SYNC',
    this.retryCount = 0,
    this.nextRetryAt,
    this.lastError,
  });

  int get priority => syncPriorityForEntity(entityType);

  bool isEligibleForRetry(DateTime now) {
    if (status == 'CONFLICT_DETECTED') return false;
    if (nextRetryAt == null) return true;
    return !now.isBefore(nextRetryAt!);
  }

  /// Exponential backoff: 5s, 10s, 20s, 40s, 80s ... capped at 15 minutes.
  void scheduleRetry(String error, {DateTime? now}) {
    final base = now ?? DateTime.now().toUtc();
    retryCount += 1;
    status = 'RETRY_PENDING';
    lastError = error;
    final shift = retryCount > 8 ? 8 : retryCount;
    final delaySeconds = (5 * (1 << (shift - 1))).clamp(5, 900);
    nextRetryAt = base.add(Duration(seconds: delaySeconds));
  }

  Map<String, dynamic> toPushDto() => {
        'operationId': operationId,
        'entityType': entityType,
        'recordId': recordId,
        'actionType': actionType,
        'baseVersion': baseVersion,
        'clientTimestamp': clientTimestamp.toUtc().toIso8601String(),
        if (payload != null) 'payload': payload,
        if (baseSnapshot != null) 'baseSnapshot': baseSnapshot,
      };

  Map<String, dynamic> toJson() => {
        'operationId': operationId,
        'entityType': entityType,
        'recordId': recordId,
        'actionType': actionType,
        'baseVersion': baseVersion,
        'clientTimestamp': clientTimestamp.toUtc().toIso8601String(),
        'payload': payload,
        'baseSnapshot': baseSnapshot,
        'status': status,
        'retryCount': retryCount,
        'nextRetryAt': nextRetryAt?.toUtc().toIso8601String(),
        'lastError': lastError,
      };

  factory SyncQueuedOperation.fromJson(Map<String, dynamic> j) =>
      SyncQueuedOperation(
        operationId: j['operationId'] as String,
        entityType: j['entityType'] as String,
        recordId: j['recordId'] as String,
        actionType: j['actionType'] as String,
        baseVersion: (j['baseVersion'] as num?)?.toInt() ?? 0,
        clientTimestamp:
            DateTime.tryParse('${j['clientTimestamp'] ?? ''}') ??
                DateTime.now().toUtc(),
        payload: j['payload'] is Map
            ? Map<String, dynamic>.from(j['payload'] as Map)
            : null,
        baseSnapshot: j['baseSnapshot'] is Map
            ? Map<String, dynamic>.from(j['baseSnapshot'] as Map)
            : null,
        status: (j['status'] as String?) ?? 'WAITING_TO_SYNC',
        retryCount: (j['retryCount'] as num?)?.toInt() ?? 0,
        nextRetryAt: DateTime.tryParse('${j['nextRetryAt'] ?? ''}'),
        lastError: j['lastError'] as String?,
      );
}

/// Persistent offline outbox queue (Backend Part 3 p. 2 & p. 6).
/// Failed syncs NEVER delete local unsynchronised records.
class SyncOutboxQueue {
  SyncOutboxQueue({this.storageKey = 'sync.outbox.v1'});

  static const _uuid = Uuid();
  final String storageKey;
  final List<SyncQueuedOperation> _items = [];

  List<SyncQueuedOperation> get all => List.unmodifiable(_items);
  int get pendingCount =>
      _items.where((op) => op.status != 'CONFLICT_DETECTED').length;
  int get conflictCount =>
      _items.where((op) => op.status == 'CONFLICT_DETECTED').length;

  Future<void> load() async {
    final raw = await Persist.read(storageKey);
    if (raw is List) {
      _items
        ..clear()
        ..addAll([
          for (final m in raw.whereType<Map>())
            SyncQueuedOperation.fromJson(Map<String, dynamic>.from(m)),
        ]);
    }
  }

  Future<void> save() =>
      Persist.write(storageKey, [for (final op in _items) op.toJson()]);

  Future<SyncQueuedOperation> enqueue({
    required String entityType,
    required String recordId,
    required String actionType,
    required int baseVersion,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? baseSnapshot,
  }) async {
    final op = SyncQueuedOperation(
      operationId: _uuid.v4(),
      entityType: entityType,
      recordId: recordId,
      actionType: actionType,
      baseVersion: baseVersion,
      clientTimestamp: DateTime.now().toUtc(),
      payload: payload,
      baseSnapshot: baseSnapshot,
    );
    _items.add(op);
    await save();
    return op;
  }

  /// Returns eligible operations sorted by Priority (1 -> 2 -> 3) then timestamp.
  List<SyncQueuedOperation> nextBatch({int maxCount = 50, DateTime? now}) {
    final ref = now ?? DateTime.now().toUtc();
    final eligible = _items.where((op) => op.isEligibleForRetry(ref)).toList()
      ..sort((a, b) {
        final p = a.priority.compareTo(b.priority);
        if (p != 0) return p;
        return a.clientTimestamp.compareTo(b.clientTimestamp);
      });
    return eligible.take(maxCount).toList();
  }

  Future<void> removeByOperationIds(Set<String> operationIds) async {
    if (operationIds.isEmpty) return;
    _items.removeWhere((op) => operationIds.contains(op.operationId));
    await save();
  }

  Future<void> markConflict(String operationId, String message) async {
    for (final op in _items) {
      if (op.operationId == operationId) {
        op.status = 'CONFLICT_DETECTED';
        op.lastError = message;
      }
    }
    await save();
  }

  Future<void> scheduleRetryForBatch(
    Iterable<String> operationIds,
    String error,
  ) async {
    final ids = operationIds.toSet();
    for (final op in _items) {
      if (ids.contains(op.operationId)) {
        op.scheduleRetry(error);
      }
    }
    await save();
  }
}
