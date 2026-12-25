import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/app_settings.dart';
import '../data/persist.dart';
import 'api_client.dart';
import 'auth_session_store.dart';
import 'sync_outbox_queue.dart';

enum SyncVisualState {
  idle,
  syncing,
  synced,
  conflictDetected,
  offline,
  error,
}

typedef DeltaApplier = Future<void> Function(List<Map<String, dynamic>> changes);

/// Offline-first Synchronisation Engine for Flutter (Backend Part 3 & MORE Page 4).
/// Coordinates priority-ordered `/sync/push`, incremental cursor `/sync/pull`,
/// conflict tracking, and mobile-data sync preference.
class SyncEngine extends ChangeNotifier {
  SyncEngine({
    UlvenikApiClient? apiClient,
    AuthSessionStore? sessionStore,
    SyncOutboxQueue? outbox,
    this.onApplyDeltas,
  })  : _api = apiClient ?? UlvenikApiClient.instance,
        _session = sessionStore ?? AuthSessionStore.instance,
        outbox = outbox ?? SyncOutboxQueue();

  static final SyncEngine instance = SyncEngine();

  static const _kCursorKey = 'sync.cursor.v1';
  static const _kCursorSchemaKey = 'sync.cursor_schema.v1';
  static const _kCurrentCursorSchema = '3';
  static const _kLastSyncedKey = 'sync.last_synced_at.v1';
  static const _kMobileDataKey = 'sync.allow_mobile_data.v1';
  static const _kAutoSyncKey = 'sync.auto_sync.v1';

  final UlvenikApiClient _api;
  final AuthSessionStore _session;
  final SyncOutboxQueue outbox;
  DeltaApplier? onApplyDeltas;
  Future<void> Function()? onPostSync;

  SyncVisualState _state = SyncVisualState.idle;
  String? _cursor;
  DateTime? _lastSyncedAt;
  bool _allowMobileData = true;
  bool _autoSyncEnabled = true;
  int _openConflictsCount = 0;
  String? _lastError;
  bool _isRunning = false;
  Timer? _autoSyncTimer;

  bool get isRunning => _isRunning;

  /// Forgets the queue and position in memory, for a change of account.
  void reset() {
    outbox.clearMemory();
    _cursor = null;
    _lastSyncedAt = null;
    _openConflictsCount = 0;
    _lastError = null;
    _state = SyncVisualState.idle;
    notifyListeners();
  }

  SyncVisualState get state => _state;
  String? get cursor => _cursor;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get allowMobileData => _allowMobileData;
  bool get autoSyncEnabled => _autoSyncEnabled;
  int get openConflictsCount => _openConflictsCount;
  int get pendingCount => outbox.pendingCount;
  String? get lastError => _lastError;

  Future<void> load() async {
    await outbox.load();
    final schemaVer = await Persist.read(_kCursorSchemaKey);
    if (schemaVer != _kCurrentCursorSchema) {
      // One-time cursor reset after delta mapper upgrades so missed cloud
      // sports, skills, exercises, and competitions are re-pulled cleanly.
      _cursor = null;
      await Persist.write(_kCursorKey, '');
      await Persist.write(_kCursorSchemaKey, _kCurrentCursorSchema);
    } else {
      final savedCursor = await Persist.read(_kCursorKey);
      if (savedCursor is String && savedCursor.isNotEmpty) {
        _cursor = savedCursor;
      }
    }
    final savedLast = await Persist.read(_kLastSyncedKey);
    if (savedLast is String) {
      _lastSyncedAt = DateTime.tryParse(savedLast);
    }
    final savedMobile = await Persist.read(_kMobileDataKey);
    if (savedMobile is bool) {
      _allowMobileData = savedMobile;
    }
    final savedAutoSync = await Persist.read(_kAutoSyncKey);
    if (savedAutoSync is bool) {
      _autoSyncEnabled = savedAutoSync;
    }
    notifyListeners();
  }

  Future<void> setAllowMobileData(bool value) async {
    _allowMobileData = value;
    await Persist.write(_kMobileDataKey, value);
    notifyListeners();
  }

  Future<void> setAutoSyncEnabled(bool value) async {
    _autoSyncEnabled = value;
    await Persist.write(_kAutoSyncKey, value);
    if (value) {
      startAutoSync();
    } else {
      stopAutoSync();
    }
    notifyListeners();
  }

  /// Starts periodic background two-way sync so changes made on Web or other
  /// devices appear automatically on Mobile without manual reloads.
  void startAutoSync({Duration interval = const Duration(seconds: 15)}) {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(interval, (_) {
      if (_session.isAuthenticated && !_isRunning) {
        unawaited(syncNow());
      }
    });
  }

  void stopAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  /// Step 3 of the 8-step sync flow: enqueue local mutation immediately without blocking UI.
  Future<SyncQueuedOperation> enqueueMutation({
    required String entityType,
    required String recordId,
    required String actionType,
    required int baseVersion,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? baseSnapshot,
    bool triggerSync = true,
  }) async {
    final op = await outbox.enqueue(
      entityType: entityType,
      recordId: recordId,
      actionType: actionType,
      baseVersion: baseVersion,
      payload: payload,
      baseSnapshot: baseSnapshot,
    );
    notifyListeners();

    if (triggerSync && _session.isAuthenticated) {
      // Fire-and-forget background push so UI stays <16ms responsive
      syncNow();
    }
    return op;
  }

  /// Runs one full Push -> Pull delta cycle (manual "Sync Now", launch, or reconnect).
  Future<bool> syncNow() async {
    if (_isRunning || !_session.isAuthenticated) return false;
    _isRunning = true;
    _state = SyncVisualState.syncing;
    _lastError = null;
    notifyListeners();

    try {
      // 1. Push pending outbox batches in priority order
      while (true) {
        final batch = outbox.nextBatch(maxCount: 50);
        if (batch.isEmpty) break;

        final maxRetries = batch.fold<int>(
          0,
          (acc, op) => op.retryCount > acc ? op.retryCount : acc,
        );

        final pushResponse = await _api.post('/sync/push', body: {
          'operations': [for (final op in batch) op.toPushDto()],
          'retryCount': maxRetries,
        }) as Map<String, dynamic>;

        final results = (pushResponse['results'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

        final completedIds = <String>{};
        var sawConflict = false;

        for (final r in results) {
          final opId = r['operation_id'] as String?;
          final status = r['status'] as String?;
          if (opId == null) continue;

          if (status == 'APPLIED' ||
              status == 'AUTO_MERGED' ||
              status == 'DUPLICATE_IGNORED') {
            completedIds.add(opId);
          } else if (status == 'CONFLICT') {
            sawConflict = true;
            await outbox.markConflict(
              opId,
              'Conflict detected with cloud version',
            );
          } else {
            await outbox.scheduleRetryForBatch(
              [opId],
              (r['message'] as String?) ?? 'Operation rejected',
            );
          }
        }

        await outbox.removeByOperationIds(completedIds);
        if (sawConflict || completedIds.isEmpty) {
          break;
        }
      }

      // 2. Pull incremental cloud deltas since last cursor
      var hasMore = true;
      while (hasMore) {
        final pullRes = await _api.get(
          '/sync/pull',
          query: {
            'cursor': ?_cursor,
            'limit': '200',
          },
        ) as Map<String, dynamic>;

        final changes = (pullRes['changes'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

        if (changes.isNotEmpty && onApplyDeltas != null) {
          await onApplyDeltas!(changes);
        }

        final nextCursor = pullRes['next_cursor'] as String?;
        if (nextCursor != null && nextCursor.isNotEmpty) {
          _cursor = nextCursor;
          await Persist.write(_kCursorKey, nextCursor);
        }

        if (pullRes['entitlements'] is List) {
          await _session.updateEntitlements(pullRes['entitlements'] as List);
        }

        _openConflictsCount =
            (pullRes['open_conflicts_count'] as num?)?.toInt() ?? 0;
        hasMore = pullRes['has_more'] == true && changes.isNotEmpty;
      }

      // 3. Run post-sync hooks (cover photo uploads + media fetch) and push any
      // mutations they enqueued (e.g., dog heroMediaId updates) immediately.
      if (onPostSync != null) {
        try {
          await onPostSync!();
        } catch (_) {}
        final postBatch = outbox.nextBatch(maxCount: 20);
        if (postBatch.isNotEmpty) {
          final postRes = await _api.post('/sync/push', body: {
            'operations': [for (final op in postBatch) op.toPushDto()],
            'retryCount': 0,
          }) as Map<String, dynamic>;
          final postResults = (postRes['results'] as List? ?? [])
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
          final doneIds = <String>{
            for (final r in postResults)
              if (r['operation_id'] is String &&
                  (r['status'] == 'APPLIED' ||
                      r['status'] == 'AUTO_MERGED' ||
                      r['status'] == 'DUPLICATE_IGNORED'))
                r['operation_id'] as String,
          };
          await outbox.removeByOperationIds(doneIds);
        }
      }
      try {
        final s = AppSettings.instance;
        final pendingPush = await Persist.read('profile.pending_cloud_push') == true;
        if (pendingPush && (s.firstName.trim().isNotEmpty || s.displayNameRaw.trim().isNotEmpty)) {
          try {
            final patched = await _api.patch('/users/me', body: {
              if (s.firstName.trim().isNotEmpty) 'firstName': s.firstName.trim(),
              if (s.lastName.trim().isNotEmpty) 'lastName': s.lastName.trim(),
              if (s.displayNameRaw.trim().isNotEmpty) 'displayName': s.displayNameRaw.trim(),
            });
            if (patched is Map<String, dynamic>) {
              await _session.updateUser(patched);
            }
            await Persist.write('profile.pending_cloud_push', false);
          } catch (_) {}
        }
        final me = await _api.get('/users/me');
        if (me is Map<String, dynamic>) {
          await _session.updateUser(me);
          final dn = (me['display_name'] ?? me['displayName'] ?? '').toString().trim();
          final fn = (me['first_name'] ?? me['firstName'] ?? '').toString().trim();
          final ln = (me['last_name'] ?? me['lastName'] ?? '').toString().trim();
          final resolved = dn.isNotEmpty ? dn : '$fn $ln'.trim();
          if (fn != s.firstName || ln != s.lastName || resolved != s.displayNameRaw) {
            await s.saveProfile(
              first: fn.isNotEmpty ? fn : s.firstName,
              last: ln.isNotEmpty ? ln : s.lastName,
              display: resolved.isNotEmpty ? resolved : s.displayNameRaw,
              photo: s.photoPath,
            );
          }
        }
      } catch (_) {}

      _lastSyncedAt = DateTime.now().toUtc();
      await Persist.write(_kLastSyncedKey, _lastSyncedAt!.toIso8601String());

      _state = (_openConflictsCount > 0 || outbox.conflictCount > 0)
          ? SyncVisualState.conflictDetected
          : SyncVisualState.synced;
      return true;
    } on ApiException catch (e) {
      _lastError = e.message;
      if (e.isNetworkError) {
        _state = SyncVisualState.offline;
        await outbox.scheduleRetryForBatch(
          outbox.nextBatch(maxCount: 50).map((o) => o.operationId),
          e.message,
        );
      } else {
        _state = SyncVisualState.error;
      }
      return false;
    } catch (e) {
      _lastError = e.toString();
      _state = SyncVisualState.error;
      return false;
    } finally {
      _isRunning = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> resolveConflict({
    required String conflictId,
    required String strategy, // KEEP_LOCAL | KEEP_CLOUD | MERGE_MANUAL
    Map<String, dynamic>? mergedPayload,
  }) async {
    final res = await _api.post('/sync/conflicts/$conflictId/resolve', body: {
      'strategy': strategy,
      'mergedPayload': ?mergedPayload,
    }) as Map<String, dynamic>;

    await syncNow();
    return res;
  }
}
