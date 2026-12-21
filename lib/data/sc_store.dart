import 'package:flutter/foundation.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';
import 'persist.dart';
import '../widgets/session_rating.dart';

/// Strength & Conditioning data, kept per dog. No preloaded activities:
/// everything here is created by the user. In-memory until a backend exists.
enum SCMeasure { reps, sets, duration, distance, weight }

extension SCMeasureX on SCMeasure {
  String get label => switch (this) {
        SCMeasure.reps => 'Repetitions',
        SCMeasure.sets => 'Sets',
        SCMeasure.duration => 'Duration',
        SCMeasure.distance => 'Distance',
        SCMeasure.weight => 'Resistance / Weight',
      };

  /// Units the user can choose from. Repetitions and Sets are simple counts.
  List<String> get units => switch (this) {
        SCMeasure.reps || SCMeasure.sets => const [],
        SCMeasure.duration => const ['sec', 'min', 'hr'],
        SCMeasure.distance => const ['m', 'km', 'ft', 'yd', 'mi'],
        SCMeasure.weight => const ['kg', 'lb'],
      };
}

const _unitSize = <String, (String, double)>{
  'sec': ('time', 1), 'min': ('time', 60), 'hr': ('time', 3600),
  'm': ('length', 1), 'km': ('length', 1000), 'ft': ('length', 0.3048),
  'yd': ('length', 0.9144), 'mi': ('length', 1609.344),
  'kg': ('mass', 1), 'lb': ('mass', 0.45359237),
};

/// [v] expressed in [unit], or null when the two can't be compared.
double? scConvert(SCValue v, String unit) {
  if (v.unit == unit) return v.value;
  final a = _unitSize[v.unit], b = _unitSize[unit];
  if (a == null || b == null || a.$1 != b.$1) return null;
  return double.parse((v.value * a.$2 / b.$2).toStringAsFixed(4));
}

class SCActivity {
  final String id;
  String name;
  String description;
  Set<SCMeasure> measures;
  Map<SCMeasure, String> units; // user-selected unit per measure
  bool archived;
  bool deleted; // removed from the library; history keeps the name
  int recordVersion;
  SCActivity({
    required this.id,
    required this.name,
    this.description = '',
    Set<SCMeasure>? measures,
    Map<SCMeasure, String>? units,
    this.archived = false,
    this.deleted = false,
    this.recordVersion = 1,
  })  : measures = measures ?? {},
        units = units ?? {};
}

class SCValue {
  final double value;
  final String unit; // '' for counts
  const SCValue(this.value, this.unit);
}

/// One activity inside a session, with the values entered for it. Values keep
/// their own unit and the activity name so history stays accurate even if the
/// activity is later edited or deleted.
class SCEntry {
  final String activityId;
  final String activityName;
  final Map<SCMeasure, SCValue> values;
  const SCEntry(this.activityId, this.activityName, this.values);
}

class SCSession {
  final String id;
  String name;
  DateTime at;
  int? durationSeconds; // exact total session duration, only when recorded
  int? get durationMinutes => durationSeconds == null ? null : durationSeconds! ~/ 60;
  List<SCEntry> entries;
  List<String> rewards;
  List<String> equipment;
  String notes;
  List<String> media;
  SessionRating? rating;
  int recordVersion;
  SCSession({
    required this.id,
    required this.name,
    required this.at,
    int? durationMinutes,
    int? durationSeconds,
    List<SCEntry>? entries,
    List<String>? rewards,
    List<String>? equipment,
    this.notes = '',
    List<String>? media,
    this.rating,
    this.recordVersion = 1,
  })  : durationSeconds = durationSeconds ?? (durationMinutes == null ? null : durationMinutes * 60),
        entries = entries ?? [],
        rewards = rewards ?? [],
        equipment = equipment ?? [],
        media = media ?? [];
}

class SCStore extends ChangeNotifier {
  SCStore._();
  static final SCStore instance = SCStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _activities.clear();
    _sessions.clear();
    notifyListeners();
  }

  final Map<String, List<SCActivity>> _activities = {};
  final Map<String, List<SCSession>> _sessions = {};
  String newId() => newSyncUuid();

  // ── Activities ──────────────────────────────────────────────────────────
  List<SCActivity> activities(String dog, {bool archived = false}) =>
      (_activities[dog] ?? const <SCActivity>[]).where((a) => !a.deleted && a.archived == archived).toList();

  SCActivity? activity(String dog, String id) {
    for (final a in _activities[dog] ?? const <SCActivity>[]) {
      if (a.id == id) return a;
    }
    return null;
  }

  void saveActivity(String dog, SCActivity a) {
    final l = _activities.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == a.id);
    if (!existed) l.add(a);
    notifyListeners();
    if (isValidUuid(a.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sc_activity',
        recordId: a.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? a.recordVersion : 0,
        payload: {
          'dogId': DogsStore.instance.dogIdForName(dog),
          'name': a.name,
          'description': a.description,
          'measures': [for (final m in a.measures) m.name],
          'measureUnits': {for (final u in a.units.entries) u.key.name: u.value},
          'isArchived': a.archived,
        },
      );
    }
  }

  void setArchived(String dog, String id, bool v) {
    final a = activity(dog, id);
    if (a == null) return;
    final prev = a.archived;
    a.archived = v;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sc_activity',
        recordId: id,
        actionType: 'ARCHIVE',
        baseVersion: a.recordVersion,
        payload: {'isArchived': v},
        baseSnapshot: {'isArchived': prev},
      );
    }
  }

  /// Removes the activity from the library only; sessions keep their records.
  void deleteActivity(String dog, String id) {
    final a = activity(dog, id);
    if (a == null) return;
    a.deleted = true;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sc_activity',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: a.recordVersion,
      );
    }
  }

  // ── Sessions ────────────────────────────────────────────────────────────
  List<SCSession> sessions(String dog) {
    final l = List<SCSession>.from(_sessions[dog] ?? const []);
    l.sort((a, b) => b.at.compareTo(a.at));
    return l;
  }

  SCSession? session(String dog, String id) {
    for (final s in _sessions[dog] ?? const <SCSession>[]) {
      if (s.id == id) return s;
    }
    return null;
  }

  void saveSession(String dog, SCSession s) {
    final l = _sessions.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == s.id);
    if (!existed) l.add(s);
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(s.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'session',
        recordId: s.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? s.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'sessionType': 'SC',
          'name': s.name,
          'sessionDate': s.at.toUtc().toIso8601String(),
          'durationMinutes': s.durationMinutes,
          'rating': s.rating != null ? {'value': s.rating!.name} : null,
          'notes': s.notes,
          'structuredEntries': [
            for (final (i, en) in s.entries.indexed)
              {
                if (i == 0)
                  'session': {
                    'seconds': s.durationSeconds,
                    'rewards': s.rewards,
                    'equipment': s.equipment,
                    'media': s.media,
                  },
                'id': en.activityId,
                'name': en.activityName,
                'values': {
                  for (final v in en.values.entries)
                    v.key.name: {'v': v.value.value, 'u': v.value.unit},
                },
              },
          ],
        },
      );
    }
  }

  void deleteSession(String dog, String id) {
    final existing = session(dog, id);
    _sessions[dog]?.removeWhere((s) => s.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'session',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  void applyActivityDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _activities.values) {
        for (final a in l) {
          if (a.id == recordId) a.deleted = true;
        }
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    SCMeasure? tryMeas(String n) =>
        SCMeasure.values.where((m) => m.name == n).firstOrNull;
    final rawMeasures = rec['measures'];
    final measures = <SCMeasure>{
      for (final x in (rawMeasures is List ? rawMeasures : const []))
        if (tryMeas('$x') != null) tryMeas('$x')!,
    };
    final units = <SCMeasure, String>{
      for (final u in ((rec['measureUnits'] as Map?) ?? {}).entries)
        if (tryMeas('${u.key}') != null) tryMeas('${u.key}')!: '${u.value}',
    };
    final list = _activities.putIfAbsent(dog, () => []);
    final idx = list.indexWhere((a) => a.id == recordId);
    final item = SCActivity(
      id: recordId,
      name: (rec['name'] as String?) ?? 'Activity',
      description: (rec['description'] as String?) ?? '',
      measures: measures,
      units: units,
      archived: (rec['isArchived'] as bool?) ?? false,
      recordVersion: version,
    );
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    notifyListeners();
  }

  void applySessionDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _sessions.values) {
        l.removeWhere((s) => s.id == recordId);
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null || '${rec['sessionType'] ?? ''}'.toUpperCase() != 'SC') return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    SCMeasure? tryMeas(String n) =>
        SCMeasure.values.where((m) => m.name == n).firstOrNull;
    final rawEntries = rec['structuredEntries'];
    final entryList = rawEntries is List
        ? rawEntries.whereType<Map>()
        : const Iterable<Map>.empty();
    final entries = <SCEntry>[
      for (final en in entryList)
        SCEntry(
          '${en['id'] ?? ''}',
          '${en['name'] ?? ''}',
          {
            for (final v in ((en['values'] is Map ? en['values'] as Map : const {})).entries)
              if (tryMeas('${v.key}') != null && v.value is Map)
                tryMeas('${v.key}')!: SCValue(
                  parseSyncDouble((v.value as Map)['v']) ?? 0,
                  '${(v.value as Map)['u'] ?? ''}',
                ),
          },
        ),
    ];
    final ratingMap = rec['rating'] is Map ? rec['rating'] as Map : null;
    final ratingName = ratingMap?['value'] as String?;
    final rating = ratingName == null
        ? null
        : SessionRating.values.where((r) => r.name == ratingName).firstOrNull;
    final list = _sessions.putIfAbsent(dog, () => []);
    final idx = list.indexWhere((s) => s.id == recordId);
    // Never drop what was saved on this device when the reply omits it.
    final existing = idx >= 0 ? list[idx] : null;
    final first = entryList.isEmpty ? null : entryList.first['session'];
    final meta = first is Map ? first : null;
    List<String> names(String key, List<String>? local) => meta?[key] is List
        ? [for (final x in meta![key] as List) '$x']
        : [...?local];
    final minutes = (rec['durationMinutes'] as num?)?.toInt();
    final exact = (meta?['seconds'] as num?)?.toInt() ?? existing?.durationSeconds;
    final seconds = exact != null && exact ~/ 60 == (minutes ?? 0)
        ? exact
        : (minutes == null ? null : minutes * 60);
    final item = SCSession(
      id: recordId,
      name: (rec['name'] as String?) ?? 'S&C Session',
      at: parseSyncDate(rec['sessionDate']) ?? DateTime.now(),
      durationSeconds: seconds,
      entries: entries,
      rewards: names('rewards', existing?.rewards),
      equipment: names('equipment', existing?.equipment),
      media: names('media', existing?.media),
      notes: (rec['notes'] as String?) ?? '',
      rating: rating,
      recordVersion: version,
    );
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    notifyListeners();
  }

  // ── Derived, per activity ───────────────────────────────────────────────
  List<SCSession> sessionsFor(String dog, String activityId) =>
      sessions(dog).where((s) => s.entries.any((e) => e.activityId == activityId)).toList();

  int sessionCount(String dog, String activityId) => sessionsFor(dog, activityId).length;

  DateTime? lastTrained(String dog, String activityId) {
    final l = sessionsFor(dog, activityId);
    return l.isEmpty ? null : l.first.at;
  }

  // ── Persistence ─────────────────────────────────────────────────────────
  bool _loading = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_loading) _save();
  }

  void _save() => Persist.write('store.sc', {
        'activities': {
          for (final e in _activities.entries)
            e.key: [for (final a in e.value) {'id': a.id, 'name': a.name, 'description': a.description, 'measures': [for (final m in a.measures) m.name], 'units': {for (final u in a.units.entries) u.key.name: u.value}, 'archived': a.archived, 'deleted': a.deleted, 'recordVersion': a.recordVersion}]
        },
        'sessions': {
          for (final e in _sessions.entries)
            e.key: [
              for (final s in e.value)
                {
                  'id': s.id, 'name': s.name, 'at': s.at.toIso8601String(), 'duration': s.durationMinutes, 'durationSec': s.durationSeconds,
                  'entries': [for (final en in s.entries) {'id': en.activityId, 'name': en.activityName, 'values': {for (final v in en.values.entries) v.key.name: {'v': v.value.value, 'u': v.value.unit}}}],
                  'rewards': s.rewards, 'equipment': s.equipment, 'notes': s.notes, 'media': s.media, 'rating': s.rating?.name, 'recordVersion': s.recordVersion,
                }
            ]
        },
      });

  Future<void> load() async {
    final j = await Persist.read('store.sc');
    if (j is! Map) return;
    _loading = true;
    try {
      SCMeasure meas(String n) => SCMeasure.values.firstWhere((m) => m.name == n);
      _activities
        ..clear()
        ..addAll({
          for (final e in ((j['activities'] as Map?) ?? {}).entries)
            e.key as String: [
              for (final m in (e.value as List).cast<Map>())
                SCActivity(
                  id: m['id'], name: m['name'], description: m['description'] ?? '',
                  measures: {for (final x in (m['measures'] as List? ?? [])) meas('$x')},
                  units: {for (final u in ((m['units'] as Map?) ?? {}).entries) meas('${u.key}'): '${u.value}'},
                  archived: m['archived'] ?? false, deleted: m['deleted'] ?? false,
                  recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
                )
            ]
        });
      _sessions
        ..clear()
        ..addAll({
          for (final e in ((j['sessions'] as Map?) ?? {}).entries)
            e.key as String: [
              for (final m in (e.value as List).cast<Map>())
                SCSession(
                  id: m['id'], name: m['name'], at: DateTime.parse(m['at']), durationMinutes: m['duration'], durationSeconds: m['durationSec'],
                  entries: [
                    for (final en in (m['entries'] as List).cast<Map>())
                      SCEntry(en['id'], en['name'], {for (final v in ((en['values'] as Map?) ?? {}).entries) meas('${v.key}'): SCValue(((v.value as Map)['v'] as num).toDouble(), '${(v.value as Map)['u'] ?? ''}')})
                  ],
                  rewards: [for (final x in (m['rewards'] as List? ?? [])) '$x'],
                  equipment: [for (final x in (m['equipment'] as List? ?? [])) '$x'],
                  notes: m['notes'] ?? '',
                  media: [for (final x in (m['media'] as List? ?? [])) '$x'],
                  rating: m['rating'] == null ? null : SessionRating.values.firstWhere((r) => r.name == m['rating'], orElse: () => SessionRating.good),
                  recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
                )
            ]
        });
    } catch (_) {
    } finally {
      _loading = false;
      super.notifyListeners();
    }
  }

}
