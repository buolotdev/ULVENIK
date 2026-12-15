import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/goals_store.dart';
import 'package:ulvenik/data/health_store.dart';
import 'package:ulvenik/data/item_library.dart';
import 'package:ulvenik/data/sc_store.dart';
import 'package:ulvenik/data/sport_store.dart';
import 'package:ulvenik/data/timeline_store.dart';
import 'package:ulvenik/data/trainer_store.dart';
import 'package:ulvenik/screens/notifications_inbox_screen.dart';
import 'package:ulvenik/services/api_client.dart';
import 'package:ulvenik/services/auth_session_store.dart';
import 'package:ulvenik/services/sync_engine.dart';
import 'package:ulvenik/services/sync_helpers.dart';
import 'package:ulvenik/services/sync_outbox_queue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('UlvenikApiClient rotates refresh token automatically on 401 and retries', () async {
    final session = AuthSessionStore();
    await session.saveAuthResponse({
      'access_token': 'expired-access',
      'refresh_token': 'valid-refresh',
      'device_id': 'dev-1',
      'entitlements': ['CORE'],
    });

    var meCalls = 0;
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/users/me')) {
        meCalls++;
        if (request.headers['Authorization'] == 'Bearer expired-access') {
          return http.Response(
            jsonEncode({
              'success': false,
              'error_code': 'AUTH_TOKEN_INVALID',
              'message': 'Expired',
              'developer_error_id': 'err-1',
              'timestamp': '2026-12-01T12:00:00.000Z',
            }),
            401,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'id': 'u-1', 'email': 'handler@ulvenik.com'},
            'timestamp': '2026-12-01T12:00:01.000Z',
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/auth/refresh')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'access_token': 'fresh-access',
              'refresh_token': 'fresh-refresh',
              'device_id': 'dev-1',
              'entitlements': ['CORE', 'TRAINER_PACK'],
            },
            'timestamp': '2026-12-01T12:00:00.500Z',
          }),
          200,
        );
      }

      return http.Response('{}', 404);
    });

    final client = UlvenikApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      httpClient: mockHttp,
      sessionStore: session,
    );

    final me = await client.get('/users/me') as Map<String, dynamic>;
    expect(meCalls, 2);
    expect(me['email'], 'handler@ulvenik.com');
    expect(session.accessToken, 'fresh-access');
    expect(session.hasEntitlement('TRAINER_PACK'), isTrue);
  });

  test('SyncEngine pushes priority-ordered outbox, handles conflicts, and pulls deltas', () async {
    final session = AuthSessionStore();
    await session.saveAuthResponse({
      'access_token': 'live-access',
      'refresh_token': 'live-refresh',
      'device_id': 'dev-1',
      'entitlements': ['CORE'],
    });

    final pushedOrder = <String>[];
    final appliedDeltas = <Map<String, dynamic>>[];

    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/sync/push')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final ops = (body['operations'] as List).cast<Map<String, dynamic>>();
        for (final op in ops) {
          pushedOrder.add(op['entityType'] as String);
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'server_time': '2026-12-01T12:05:00.000Z',
              'results': [
                for (final op in ops)
                  {
                    'operation_id': op['operationId'],
                    'entity_type': op['entityType'],
                    'record_id': op['recordId'],
                    'status': 'APPLIED',
                    'record_version': 1,
                  },
              ],
            },
            'timestamp': '2026-12-01T12:05:00.000Z',
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/sync/pull')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'changes': [
                {
                  'entity_type': 'dog',
                  'record_id': 'dog-cloud-1',
                  'record_version': 2,
                  'is_deleted': false,
                  'updated_at': '2026-12-01T12:05:01.000Z',
                  'record': {'id': 'dog-cloud-1', 'name': 'Murphy'},
                },
              ],
              'next_cursor': '2026-12-01T12:05:01.000Z',
              'has_more': false,
              'open_conflicts_count': 0,
              'entitlements': ['CORE', 'SPORT_PACK'],
              'server_time': '2026-12-01T12:05:02.000Z',
            },
            'timestamp': '2026-12-01T12:05:02.000Z',
          }),
          200,
        );
      }

      return http.Response('{}', 404);
    });

    final client = UlvenikApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      httpClient: mockHttp,
      sessionStore: session,
    );
    final outbox = SyncOutboxQueue(storageKey: 'test.sync.outbox');
    final engine = SyncEngine(
      apiClient: client,
      sessionStore: session,
      outbox: outbox,
      onApplyDeltas: (changes) async => appliedDeltas.addAll(changes),
    );

    // Enqueue Media (Priority 3) before Dog (Priority 1)
    await engine.enqueueMutation(
      entityType: 'media',
      recordId: 'media-1',
      actionType: 'CREATE',
      baseVersion: 0,
      payload: {'title': 'Clip'},
      triggerSync: false,
    );
    await engine.enqueueMutation(
      entityType: 'dog',
      recordId: 'dog-1',
      actionType: 'CREATE',
      baseVersion: 0,
      payload: {'name': 'Murphy'},
      triggerSync: false,
    );

    expect(engine.pendingCount, 2);

    final ok = await engine.syncNow();
    expect(ok, isTrue);
    // Dog (Priority 1) MUST be pushed before Media (Priority 3)
    expect(pushedOrder, ['dog', 'media']);
    expect(engine.pendingCount, 0);
    expect(engine.cursor, '2026-12-01T12:05:01.000Z');
    expect(engine.state, SyncVisualState.synced);
    expect(appliedDeltas, hasLength(1));
    expect(session.hasEntitlement('SPORT_PACK'), isTrue);
  });

  test('SyncOutboxQueue keeps local records intact and applies exponential backoff on offline error', () async {
    final session = AuthSessionStore();
    await session.saveAuthResponse({
      'access_token': 'live-access',
      'refresh_token': 'live-refresh',
      'device_id': 'dev-1',
    });

    final offlineHttp = MockClient((_) async => throw Exception('No internet'));
    final client = UlvenikApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      httpClient: offlineHttp,
      sessionStore: session,
    );
    final outbox = SyncOutboxQueue(storageKey: 'test.sync.offline');
    final engine = SyncEngine(
      apiClient: client,
      sessionStore: session,
      outbox: outbox,
    );

    await engine.enqueueMutation(
      entityType: 'session',
      recordId: 'sess-1',
      actionType: 'CREATE',
      baseVersion: 0,
      payload: {'name': 'Offline Session'},
      triggerSync: false,
    );

    final ok = await engine.syncNow();
    expect(ok, isFalse);
    expect(engine.state, SyncVisualState.offline);
    // Record is NEVER deleted on failed sync
    expect(engine.pendingCount, 1);
    expect(outbox.all.first.retryCount, 1);
    expect(outbox.all.first.nextRetryAt, isNotNull);
  });

  test('All domain stores generate UUIDv4 IDs and apply cloud deltas cleanly', () {
    final dog = DogsStore.instance.create(
      name: 'Koda',
      breed: 'Malinois',
      age: '2 yrs',
      sex: 'Male',
    );
    expect(isValidUuid(dog.id), isTrue);
    expect(DogsStore.instance.dogIdForName('Koda'), dog.id);

    // Goal delta
    final goalId = GoalsStore.instance.newId();
    expect(isValidUuid(goalId), isTrue);
    GoalsStore.instance.applyCloudDelta({
      'entity_type': 'goal',
      'record_id': goalId,
      'record_version': 2,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'title': 'Cloud Recall Goal',
        'category': 'Training',
        'trackingMode': 'AUTOMATIC',
        'targetUnit': 'Sessions',
        'targetValue': '10.000',
        'currentValue': '4.000',
        'status': 'ACTIVE',
      },
    });
    final syncedGoal = GoalsStore.instance.byId(goalId);
    expect(syncedGoal?.title, 'Cloud Recall Goal');
    expect(syncedGoal?.dogName, 'Koda');
    expect(syncedGoal?.targetValue, 10.0);
    expect(syncedGoal?.current, 4.0);
    expect(syncedGoal?.recordVersion, 2);

    // Health weight delta
    final weightId = HealthStore.instance.newId();
    expect(isValidUuid(weightId), isTrue);
    HealthStore.instance.applyHealthRecordDelta({
      'entity_type': 'health_record',
      'record_id': weightId,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'category': 'WEIGHT',
        'recordedAt': '2026-12-01T10:00:00.000Z',
        'numericValue': '28.5',
        'unit': 'kg',
      },
    });
    expect(HealthStore.instance.weights('Koda').any((w) => w.id == weightId && w.value == 28.5), isTrue);

    // Library item delta
    final libId = ItemLibraryStore.instance.newId();
    expect(isValidUuid(libId), isTrue);
    ItemLibraryStore.instance.applyCloudDelta({
      'entity_type': 'library_item',
      'record_id': libId,
      'record_version': 1,
      'is_deleted': false,
      'record': {'kind': 'REWARD', 'name': 'Cheese Cubes', 'category': 'Food'},
    });
    expect(ItemLibraryStore.instance.names(LibraryKind.rewards), contains('Cheese Cubes'));

    // S&C activity delta
    final scId = SCStore.instance.newId();
    expect(isValidUuid(scId), isTrue);
    SCStore.instance.applyActivityDelta({
      'entity_type': 'sc_activity',
      'record_id': scId,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'name': 'Cavaletti',
        'measures': ['reps', 'sets'],
      },
    });
    expect(SCStore.instance.activity('Koda', scId)?.name, 'Cavaletti');

    // Sport delta
    final sportId = SportStore.instance.newId();
    expect(isValidUuid(sportId), isTrue);
    SportStore.instance.applySportDelta({
      'entity_type': 'sport',
      'record_id': sportId,
      'record_version': 1,
      'is_deleted': false,
      'record': {'name': 'IGP', 'settings': {'dogName': 'Koda'}},
    });
    expect(SportStore.instance.sport('Koda', sportId)?.name, 'IGP');

    // Timeline milestone delta
    final msId = TimelineStore.instance.newId();
    expect(isValidUuid(msId), isTrue);
    TimelineStore.instance.applyMilestoneDelta({
      'entity_type': 'milestone',
      'record_id': msId,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'title': 'Passed BH',
        'milestoneDate': '2026-12-01T00:00:00.000Z',
      },
    });
    expect(TimelineStore.instance.milestone(msId)?.title, 'Passed BH');

    // Trainer client delta
    final clientId = TrainerStore.instance.newId();
    expect(isValidUuid(clientId), isTrue);
    TrainerStore.instance.applyClientDelta({
      'entity_type': 'trainer_client',
      'record_id': clientId,
      'record_version': 1,
      'is_deleted': false,
      'record': {'name': 'Sarah Jones', 'email': 'sarah@example.com'},
    });
    expect(TrainerStore.instance.client(clientId)?.name, 'Sarah Jones');

    // Dog cloud cover heroMediaId update clears stale local path
    dog.localPhotoPath = '/tmp/old_local_cover.jpg';
    const remoteHeroId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
    DogsStore.instance.applyCloudDelta({
      'entity_type': 'dog',
      'record_id': dog.id,
      'record_version': 2,
      'is_deleted': false,
      'record': {
        'name': 'Koda',
        'breed': 'Malinois',
        'ageLabel': '2 yrs',
        'sex': 'Male',
        'heroMediaId': remoteHeroId,
      },
    });
    expect(dog.heroMediaId, remoteHeroId);
    expect(dog.localPhotoPath, isNull);

    // Health reminder delta deduplication across dogs & 7-day client dog inbox
    final clientDog = DogsStore.instance.create(
      name: 'FuzTest',
      breed: 'German shepherd',
      age: '2 yrs',
      sex: 'Male',
      isClient: true,
    );
    const remId1 = 'ed3e3e8e-8857-4a0d-bc68-98303b88ea34';
    const remId2 = 'fbd4a01d-8cbd-48a8-af71-69c01acd76cb';
    const remIdFuture = '8c800b52-28b0-4570-a5ba-2b1fd41fac06';
    // Simulate earlier fallback copy stored under Koda, then resolved under clientDog
    HealthStore.instance.applyHealthReminderDelta({
      'entity_type': 'health_reminder',
      'record_id': remId1,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'title': 'yshdh',
        'category': 'VET_APPOINTMENT',
        'dueAt': '2026-12-09T17:58:00.000Z',
        'hasTime': true,
        'isCompleted': false,
      },
    });
    HealthStore.instance.applyHealthReminderDelta({
      'entity_type': 'health_reminder',
      'record_id': remId1,
      'record_version': 2,
      'is_deleted': false,
      'record': {
        'dogId': clientDog.id,
        'title': 'yshdh',
        'category': 'VET_APPOINTMENT',
        'dueAt': '2026-12-09T17:58:00.000Z',
        'hasTime': true,
        'isCompleted': false,
      },
    });
    HealthStore.instance.applyHealthReminderDelta({
      'entity_type': 'health_reminder',
      'record_id': remId2,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': clientDog.id,
        'title': 'gcxf',
        'category': 'MEDICATION',
        'dueAt': '2026-12-12T09:00:00.000Z',
        'hasTime': true,
        'isCompleted': false,
      },
    });
    HealthStore.instance.applyHealthReminderDelta({
      'entity_type': 'health_reminder',
      'record_id': remIdFuture,
      'record_version': 1,
      'is_deleted': false,
      'record': {
        'dogId': dog.id,
        'title': 'bssb',
        'category': 'PARASITE',
        'dueAt': '2026-12-27T19:00:00.000Z',
        'hasTime': false,
        'isCompleted': false,
      },
    });
    expect(HealthStore.instance.reminders('Koda').where((r) => r.id == remId1), isEmpty);
    final inboxNow = DateTime.utc(2026, 12, 12, 4, 30);
    final inbox = InboxState.buildInboxItems(inboxNow);
    expect(inbox.map((i) => i.title), containsAll(['gcxf', 'yshdh']));
    expect(inbox.where((i) => i.title == 'yshdh').length, 1);
    expect(inbox.map((i) => i.title), isNot(contains('bssb')));
  });
}
