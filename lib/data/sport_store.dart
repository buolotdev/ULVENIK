import '../services/competition_reminders.dart';
import 'package:flutter/foundation.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';
import 'persist.dart';
import '../widgets/session_rating.dart';

/// Sport Pack data, per dog. Everything is user-created: no preset sports,
/// skills, exercises or competitions. Synchronised offline-first with `/api/v1/sync`.
class Sport {
  final String id;
  String name;
  String description;
  String notes;
  bool archived;
  bool deleted; // removed from lists; past sessions/competitions keep its name
  int recordVersion;
  Sport({
    required this.id,
    required this.name,
    this.description = '',
    this.notes = '',
    this.archived = false,
    this.deleted = false,
    this.recordVersion = 1,
  });
}

enum SportItemKind { skill, exercise }

class SportItem {
  final String id;
  final String sportId;
  final SportItemKind kind;
  String name;
  String description;
  bool linked; // linked from Core Training, not created here
  String? skillId; // for an exercise: the skill it belongs to
  String notes;
  String? photo; // cover picked on this device
  bool focus; // chosen by the handler, kept on this device
  bool archived;
  bool deleted;
  int recordVersion;
  SportItem({
    required this.id,
    required this.sportId,
    required this.kind,
    required this.name,
    this.description = '',
    this.linked = false,
    this.skillId,
    this.notes = '',
    this.photo,
    this.focus = false,
    this.archived = false,
    this.deleted = false,
    this.recordVersion = 1,
  });
  String get kindLabel => kind == SportItemKind.skill ? 'Skill' : 'Exercise';
}

/// One sport inside a session, with the skills/exercises worked under it and
/// optional time attributed to it. Names are copied so history stays correct.
class SportEntry {
  final String sportId;
  final String sportName;
  final List<String> itemIds;
  final List<String> itemNames;
  final int? minutes; // only when the user attributed time to this sport
  /// Repetitions and free-text result per item id, only where the user entered them.
  final Map<String, int> reps;
  final Map<String, String> results;
  const SportEntry(this.sportId, this.sportName, this.itemIds, this.itemNames, this.minutes,
      {this.reps = const {}, this.results = const {}});
}

class SportSession {
  final String id;
  String name;
  DateTime at;
  int? durationMinutes; // one optional duration for the whole session
  List<SportEntry> entries;
  List<String> rewards;
  List<String> equipment;
  String notes;
  List<String> media;
  SessionRating? rating;
  int recordVersion;
  SportSession({
    required this.id,
    required this.name,
    required this.at,
    this.durationMinutes,
    List<SportEntry>? entries,
    List<String>? rewards,
    List<String>? equipment,
    this.notes = '',
    List<String>? media,
    this.rating,
    this.recordVersion = 1,
  })  : entries = entries ?? [],
        rewards = rewards ?? [],
        equipment = equipment ?? [],
        media = media ?? [];

  bool involves(String sportId) => entries.any((e) => e.sportId == sportId);

  /// Time attributed to [sportId]: the whole session duration when only that
  /// sport was trained, otherwise only what the user entered for it. Never
  /// divided or multiplied between sports.
  int? minutesFor(String sportId) {
    if (!involves(sportId)) return null;
    if (entries.length == 1) return durationMinutes;
    return entries.firstWhere((e) => e.sportId == sportId).minutes;
  }
}

class CompetitionResult {
  String label;
  String value;
  CompetitionResult(this.label, this.value);
}

class Competition {
  final String id;
  String name;
  String sportId;
  String sportName;
  DateTime date;
  String location;
  String organisation;
  String level;
  String result;
  String placement;
  String judge;
  String notes;
  List<CompetitionResult> custom;
  List<String> files;
  String? reminder; // null = off; otherwise the chosen timing
  String status; // Upcoming | Completed | Withdrawn | Cancelled
  bool archived;
  int recordVersion;
  Competition({
    required this.id,
    required this.name,
    required this.sportId,
    required this.sportName,
    required this.date,
    this.location = '',
    this.organisation = '',
    this.level = '',
    this.result = '',
    this.placement = '',
    this.judge = '',
    this.notes = '',
    List<CompetitionResult>? custom,
    List<String>? files,
    this.reminder,
    this.status = 'Upcoming',
    this.archived = false,
    this.recordVersion = 1,
  })  : custom = custom ?? [],
        files = files ?? [];

  /// Midnight means no event time was entered.
  bool get hasTime => date.hour != 0 || date.minute != 0;

  /// The moment the event counts as passed: its time, or the end of its day.
  DateTime get _passesAt => hasTime ? date : DateTime(date.year, date.month, date.day + 1);

  /// An upcoming event: status Upcoming and the date has not passed.
  bool get isUpcoming => status == 'Upcoming' && DateTime.now().isBefore(_passesAt);

  /// When the reminder should fire; null if off or it cannot be worked out.
  DateTime? get reminderAt {
    final r = reminder;
    if (r == null || status != 'Upcoming' || archived) return null;
    if (r.startsWith('Custom|')) return DateTime.tryParse(r.substring(7));
    return switch (r) {
      'At Event Time' => hasTime ? date : null,
      '1 Hour Before' => hasTime ? date.subtract(const Duration(hours: 1)) : null,
      // For a date-only event, 9:00 the day before.
      '1 Day Before' => hasTime
          ? DateTime(date.year, date.month, date.day - 1, date.hour, date.minute)
          : DateTime(date.year, date.month, date.day - 1, 9),
      _ => null,
    };
  }

  /// A passed date does not prove the event happened, so it asks for review.
  bool get needsReview => status == 'Upcoming' && !DateTime.now().isBefore(_passesAt);
}

class SportStore extends ChangeNotifier {
  SportStore._();
  static final SportStore instance = SportStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _sports.clear();
    _items.clear();
    _sessions.clear();
    _competitions.clear();
    _drafts.clear();
    notifyListeners();
  }

  final Map<String, List<Sport>> _sports = {};
  final Map<String, List<SportItem>> _items = {};
  final Map<String, List<SportSession>> _sessions = {};
  final Map<String, List<Competition>> _competitions = {};
  String newId() => newSyncUuid();

  // ── Sports ──────────────────────────────────────────────────────────────
  List<Sport> sports(String dog, {bool archived = false}) =>
      (_sports[dog] ?? const <Sport>[]).where((s) => !s.deleted && s.archived == archived).toList();

  Sport? sport(String dog, String id) {
    for (final s in _sports[dog] ?? const <Sport>[]) {
      if (s.id == id) return s;
    }
    return null;
  }

  void saveSport(String dog, Sport s) {
    final l = _sports.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == s.id);
    if (!existed) l.add(s);
    notifyListeners();
    if (isValidUuid(s.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sport',
        recordId: s.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? s.recordVersion : 0,
        payload: {
          'name': s.name,
          'description': s.description,
          'notes': s.notes,
          'settings': {
            'dogName': dog,
            if (DogsStore.instance.dogIdForName(dog) != null)
              'dogId': DogsStore.instance.dogIdForName(dog),
          },
          'isArchived': s.archived,
        },
      );
    }
  }

  void setSportArchived(String dog, String id, bool v) {
    final s = sport(dog, id);
    if (s == null) return;
    final prev = s.archived;
    s.archived = v;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sport',
        recordId: id,
        actionType: 'ARCHIVE',
        baseVersion: s.recordVersion,
        payload: {'isArchived': v},
        baseSnapshot: {'isArchived': prev},
      );
    }
  }

  /// Removes the sport from lists only; sessions and competitions stay.
  void deleteSport(String dog, String id) {
    final s = sport(dog, id);
    if (s == null) return;
    s.deleted = true;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'sport',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: s.recordVersion,
      );
    }
  }

  // ── Skills & exercises ──────────────────────────────────────────────────
  List<SportItem> items(String dog, String sportId, {SportItemKind? kind, bool archived = false}) =>
      (_items[dog] ?? const <SportItem>[])
          .where((i) =>
              i.sportId == sportId && !i.deleted && i.archived == archived && (kind == null || i.kind == kind))
          .toList();

  SportItem? item(String dog, String id) {
    for (final i in _items[dog] ?? const <SportItem>[]) {
      if (i.id == id) return i;
    }
    return null;
  }

  void setItemFocus(SportItem i, bool focus) {
    i.focus = focus;
    notifyListeners();
  }

  void saveItem(String dog, SportItem i) {
    final l = _items.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == i.id);
    if (!existed) l.add(i);
    notifyListeners();
    if (isValidUuid(i.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'skill_exercise',
        recordId: i.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? i.recordVersion : 0,
        payload: {
          'dogId': DogsStore.instance.dogIdForName(dog),
          'kind': i.kind == SportItemKind.exercise ? 'EXERCISE' : 'SKILL',
          'name': i.name,
          'description': i.description,
          'skillId': i.skillId,
          // The server has one free-text field: sport id first, the user's notes after it.
          'notes': i.notes.isEmpty ? i.sportId : '${i.sportId}\n${i.notes}',
          'isArchived': i.archived,
        },
      );
    }
  }

  void setItemArchived(String dog, String id, bool v) {
    final i = item(dog, id);
    if (i == null) return;
    final prev = i.archived;
    i.archived = v;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'skill_exercise',
        recordId: id,
        actionType: 'ARCHIVE',
        baseVersion: i.recordVersion,
        payload: {'isArchived': v},
        baseSnapshot: {'isArchived': prev},
      );
    }
  }

  void deleteItem(String dog, String id) {
    final i = item(dog, id);
    if (i == null) return;
    i.deleted = true;
    notifyListeners();
    if (isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'skill_exercise',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: i.recordVersion,
      );
    }
  }

  // ── Sessions ────────────────────────────────────────────────────────────
  /// All of the dog's sport sessions, newest first by session date. One record
  /// per session however many sports it involves.
  List<SportSession> sessions(String dog, {String? sportId}) {
    final l = (_sessions[dog] ?? const <SportSession>[]).where((s) => sportId == null || s.involves(sportId)).toList();
    l.sort((a, b) => b.at.compareTo(a.at));
    return l;
  }

  SportSession? session(String dog, String id) {
    for (final s in _sessions[dog] ?? const <SportSession>[]) {
      if (s.id == id) return s;
    }
    return null;
  }

  void saveSession(String dog, SportSession s) {
    final l = _sessions.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == s.id);
    if (!existed) l.add(s);
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(s.id) && dogId != null) {
      final firstSportId = s.entries.isNotEmpty && isValidUuid(s.entries.first.sportId)
          ? s.entries.first.sportId
          : null;
      SyncEngine.instance.enqueueMutation(
        entityType: 'session',
        recordId: s.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? s.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'sportId': ?firstSportId,
          'sessionType': 'SPORT',
          'name': s.name,
          'sessionDate': s.at.toUtc().toIso8601String(),
          'durationMinutes': s.durationMinutes,
          'rating': s.rating != null ? {'value': s.rating!.name} : null,
          'notes': s.notes,
          'structuredEntries': [
            for (final en in s.entries)
              {
                'sportId': en.sportId,
                'sportName': en.sportName,
                'itemIds': en.itemIds,
                'itemNames': en.itemNames,
                'minutes': en.minutes,
                'reps': en.reps,
                'results': en.results,
                // Session-wide lists ride along so they survive a new device.
                if (en == s.entries.first) ...{'rewards': s.rewards, 'equipment': s.equipment, 'media': s.media},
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

  // ── Competitions ────────────────────────────────────────────────────────
  List<Competition> competitions(String dog, {String? sportId, bool archived = false}) =>
      (_competitions[dog] ?? const <Competition>[])
          .where((c) => c.archived == archived && (sportId == null || c.sportId == sportId))
          .toList();

  Competition? competition(String dog, String id) {
    for (final c in _competitions[dog] ?? const <Competition>[]) {
      if (c.id == id) return c;
    }
    return null;
  }

  void saveCompetition(String dog, Competition c) {
    final l = _competitions.putIfAbsent(dog, () => []);
    final existed = l.any((x) => x.id == c.id);
    if (!existed) l.add(c);
    notifyListeners();
    final dogId = DogsStore.instance.dogIdForName(dog);
    if (isValidUuid(c.id) && dogId != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'competition',
        recordId: c.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? c.recordVersion : 0,
        payload: {
          'dogId': dogId,
          if (isValidUuid(c.sportId)) 'sportId': c.sportId,
          'name': c.name,
          'competitionDate': c.date.toUtc().toIso8601String(),
          'location': c.location,
          'organisation': c.organisation,
          'level': c.level,
          'result': c.result,
          'placement': c.placement,
          'judge': c.judge,
          'notes': c.notes,
          'customResults': [
            for (final r in c.custom) {'label': r.label, 'value': r.value},
          ],
          'reminderOffset': c.reminder,
          'status': _compStatusToApi(c.status),
          'isArchived': c.archived,
        },
      );
    }
  }

  void deleteCompetition(String dog, String id) {
    final existing = competition(dog, id);
    _competitions[dog]?.removeWhere((c) => c.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'competition',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  void applySportDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _sports.values) {
        for (final s in l) {
          if (s.id == recordId) s.deleted = true;
        }
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final settings = rec['settings'] is Map ? rec['settings'] as Map : const {};
    final dogIdFromSettings = settings['dogId'] as String?;
    final dog = (dogIdFromSettings != null && dogIdFromSettings.isNotEmpty
            ? DogsStore.instance.dogNameForId(dogIdFromSettings)
            : null) ??
        (settings['dogName'] as String?) ??
        (DogsStore.instance.all.isNotEmpty ? DogsStore.instance.all.first.name : '');
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final list = _sports.putIfAbsent(dog, () => []);
    final item = Sport(
      id: recordId,
      name: (rec['name'] as String?) ?? 'Sport',
      description: (rec['description'] as String?) ?? '',
      notes: (rec['notes'] as String?) ?? '',
      archived: (rec['isArchived'] as bool?) ?? false,
      recordVersion: version,
    );
    final idx = list.indexWhere((s) => s.id == recordId);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    notifyListeners();
  }

  void applySkillExerciseDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _items.values) {
        for (final i in l) {
          if (i.id == recordId) i.deleted = true;
        }
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final list = _items.putIfAbsent(dog, () => []);
    final wire = ((rec['notes'] as String?) ?? '').split('\n');
    final before = list.where((i) => i.id == recordId).firstOrNull;
    final item = SportItem(
      id: recordId,
      sportId: wire.first,
      notes: wire.skip(1).join('\n'),
      skillId: rec['skillId'] as String?,
      linked: before?.linked ?? false,
      photo: before?.photo,
      focus: before?.focus ?? false,
      kind: '${rec['kind'] ?? 'SKILL'}'.toUpperCase() == 'EXERCISE'
          ? SportItemKind.exercise
          : SportItemKind.skill,
      name: (rec['name'] as String?) ?? 'Skill',
      description: (rec['description'] as String?) ?? '',
      archived: (rec['isArchived'] as bool?) ?? false,
      recordVersion: version,
    );
    final idx = list.indexWhere((i) => i.id == recordId);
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
    if (rec == null || '${rec['sessionType'] ?? ''}'.toUpperCase() != 'SPORT') return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final rawEntries = rec['structuredEntries'];
    final entryList = rawEntries is List
        ? rawEntries.whereType<Map>()
        : const Iterable<Map>.empty();
    final entries = <SportEntry>[
      for (final en in entryList)
        SportEntry(
          '${en['sportId'] ?? ''}',
          '${en['sportName'] ?? ''}',
          [for (final x in (en['itemIds'] is List ? en['itemIds'] as List : const [])) '$x'],
          [for (final x in (en['itemNames'] is List ? en['itemNames'] as List : const [])) '$x'],
          (en['minutes'] as num?)?.toInt(),
          reps: {for (final e in ((en['reps'] as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()},
          results: {for (final e in ((en['results'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'},
        ),
    ];
    final ratingMap = rec['rating'] is Map ? rec['rating'] as Map : null;
    final ratingName = ratingMap?['value'] as String?;
    final rating = ratingName == null
        ? null
        : SessionRating.values.where((r) => r.name == ratingName).firstOrNull;
    final list = _sessions.putIfAbsent(dog, () => []);
    final existing = list.where((s) => s.id == recordId).firstOrNull;
    final extra = entryList.firstOrNull;
    List<String>? wireList(String k) => extra?[k] is List ? [for (final x in extra![k] as List) '$x'] : null;
    final item = SportSession(
      rewards: wireList('rewards') ?? existing?.rewards,
      equipment: wireList('equipment') ?? existing?.equipment,
      media: wireList('media') ?? existing?.media,
      id: recordId,
      name: (rec['name'] as String?) ?? 'Sport Session',
      at: parseSyncDate(rec['sessionDate']) ?? DateTime.now(),
      durationMinutes: (rec['durationMinutes'] as num?)?.toInt(),
      entries: entries,
      notes: (rec['notes'] as String?) ?? '',
      rating: rating,
      recordVersion: version,
    );
    final idx = list.indexWhere((s) => s.id == recordId);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    notifyListeners();
  }

  void applyCompetitionDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      for (final l in _competitions.values) {
        l.removeWhere((c) => c.id == recordId);
      }
      notifyListeners();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final dog = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final sportId = (rec['sportId'] as String?) ?? '';
    final sportName = sport(dog, sportId)?.name ?? '';
    final list = _competitions.putIfAbsent(dog, () => []);
    final item = Competition(
      id: recordId,
      name: (rec['name'] as String?) ?? 'Competition',
      sportId: sportId,
      sportName: sportName,
      date: parseSyncDate(rec['competitionDate']) ?? DateTime.now(),
      location: (rec['location'] as String?) ?? '',
      organisation: (rec['organisation'] as String?) ?? '',
      level: (rec['level'] as String?) ?? '',
      result: (rec['result'] as String?) ?? '',
      placement: (rec['placement'] as String?) ?? '',
      judge: (rec['judge'] as String?) ?? '',
      notes: (rec['notes'] as String?) ?? '',
      files: list.where((c) => c.id == recordId).firstOrNull?.files,
      custom: [
        for (final r in (rec['customResults'] is List ? rec['customResults'] as List : const []).whereType<Map>())
          CompetitionResult('${r['label'] ?? ''}', '${r['value'] ?? ''}'),
      ],
      reminder: rec['reminderOffset'] as String?,
      status: _apiToCompStatus('${rec['status'] ?? 'UPCOMING'}'),
      archived: (rec['isArchived'] as bool?) ?? false,
      recordVersion: version,
    );
    final idx = list.indexWhere((c) => c.id == recordId);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    notifyListeners();
  }

  static String _compStatusToApi(String s) => switch (s.toLowerCase()) {
        'completed' => 'COMPLETED',
        'withdrawn' => 'WITHDRAWN',
        'cancelled' => 'CANCELLED',
        _ => 'UPCOMING',
      };

  static String _apiToCompStatus(String s) => switch (s.toUpperCase()) {
        'COMPLETED' => 'Completed',
        'WITHDRAWN' => 'Withdrawn',
        'CANCELLED' => 'Cancelled',
        _ => 'Upcoming',
      };

  void touch() => notifyListeners();

  // ── Persistence ─────────────────────────────────────────────────────────
  bool _loading = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_loading) {
      _save();
      _syncReminders();
    }
  }

  void _syncReminders() => CompetitionReminders.schedule([
        for (final e in _competitions.entries)
          for (final c in e.value) (dog: e.key, competition: c),
      ]);

  /// Unfinished Record Sport Session forms, one per dog, kept on this device.
  final Map<String, Map<String, dynamic>> _drafts = {};
  Map<String, dynamic>? draft(String dog) => _drafts[dog];
  void setDraft(String dog, Map<String, dynamic>? d) {
    if (d == null) {
      if (_drafts.remove(dog) == null) return;
    } else {
      _drafts[dog] = d;
    }
    notifyListeners();
  }

  void _save() => Persist.write('store.sport', {
        'drafts': _drafts,
        'sports': {for (final e in _sports.entries) e.key: [for (final s in e.value) {'id': s.id, 'name': s.name, 'description': s.description, 'notes': s.notes, 'archived': s.archived, 'deleted': s.deleted, 'recordVersion': s.recordVersion}]},
        'items': {for (final e in _items.entries) e.key: [for (final i in e.value) {'id': i.id, 'sportId': i.sportId, 'kind': i.kind.name, 'name': i.name, 'description': i.description, 'linked': i.linked, 'skillId': i.skillId, 'notes': i.notes, 'photo': i.photo, 'focus': i.focus, 'archived': i.archived, 'deleted': i.deleted, 'recordVersion': i.recordVersion}]},
        'sessions': {
          for (final e in _sessions.entries)
            e.key: [
              for (final s in e.value)
                {
                  'id': s.id, 'name': s.name, 'at': s.at.toIso8601String(), 'duration': s.durationMinutes,
                  'entries': [for (final en in s.entries) {'sportId': en.sportId, 'sportName': en.sportName, 'itemIds': en.itemIds, 'itemNames': en.itemNames, 'minutes': en.minutes, 'reps': en.reps, 'results': en.results}],
                  'rewards': s.rewards, 'equipment': s.equipment, 'notes': s.notes, 'media': s.media, 'rating': s.rating?.name, 'recordVersion': s.recordVersion,
                }
            ]
        },
        'competitions': {
          for (final e in _competitions.entries)
            e.key: [
              for (final c in e.value)
                {
                  'id': c.id, 'name': c.name, 'sportId': c.sportId, 'sportName': c.sportName, 'date': c.date.toIso8601String(),
                  'location': c.location, 'organisation': c.organisation, 'level': c.level, 'result': c.result, 'placement': c.placement,
                  'judge': c.judge, 'notes': c.notes, 'custom': [for (final r in c.custom) {'l': r.label, 'v': r.value}],
                  'files': c.files, 'reminder': c.reminder, 'status': c.status, 'archived': c.archived, 'recordVersion': c.recordVersion,
                }
            ]
        },
      });

  Future<void> load() async {
    final j = await Persist.read('store.sport');
    if (j is! Map) return;
    _loading = true;
    try {
      List<Map> L(Object? v) => [for (final x in (v as List? ?? [])) x as Map];
      Map<String, List<T>> M<T>(Object? v, T Function(Map) f) =>
          {for (final e in ((v as Map?) ?? {}).entries) e.key as String: [for (final x in L(e.value)) f(x)]};
      List<String> S(Object? v) => [for (final x in (v as List? ?? [])) '$x'];
      _sports
        ..clear()
        ..addAll(M(j['sports'], (m) => Sport(id: m['id'], name: m['name'], description: m['description'] ?? '', notes: m['notes'] ?? '', archived: m['archived'] ?? false, deleted: m['deleted'] ?? false, recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1)));
      _items
        ..clear()
        ..addAll(M(j['items'], (m) => SportItem(id: m['id'], sportId: m['sportId'], kind: SportItemKind.values.firstWhere((k) => k.name == m['kind']), name: m['name'], description: m['description'] ?? '',  linked: m['linked'] ?? false, skillId: m['skillId'], notes: m['notes'] ?? '', photo: m['photo'], focus: m['focus'] ?? false, archived: m['archived'] ?? false, deleted: m['deleted'] ?? false, recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1)));
      _sessions
        ..clear()
        ..addAll(M(j['sessions'], (m) => SportSession(
              id: m['id'], name: m['name'], at: DateTime.parse(m['at']), durationMinutes: m['duration'],
              entries: [for (final en in L(m['entries'])) SportEntry(en['sportId'], en['sportName'], S(en['itemIds']), S(en['itemNames']), en['minutes'],
                  reps: {for (final e in ((en['reps'] as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()},
                  results: {for (final e in ((en['results'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'})],
              rewards: S(m['rewards']), equipment: S(m['equipment']), notes: m['notes'] ?? '', media: S(m['media']),
              rating: m['rating'] == null ? null : SessionRating.values.firstWhere((r) => r.name == m['rating'], orElse: () => SessionRating.good),
              recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
            )));
      _drafts
        ..clear()
        ..addAll({for (final e in ((j['drafts'] as Map?) ?? {}).entries) '${e.key}': Map<String, dynamic>.from(e.value as Map)});
      _competitions
        ..clear()
        ..addAll(M(j['competitions'], (m) => Competition(
              id: m['id'], name: m['name'], sportId: m['sportId'], sportName: m['sportName'] ?? '', date: DateTime.parse(m['date']),
              location: m['location'] ?? '', organisation: m['organisation'] ?? '', level: m['level'] ?? '', result: m['result'] ?? '',
              placement: m['placement'] ?? '', judge: m['judge'] ?? '', notes: m['notes'] ?? '',
              custom: [for (final r in L(m['custom'])) CompetitionResult('${r['l']}', '${r['v']}')],
              files: S(m['files']), reminder: m['reminder'], status: m['status'] ?? 'Upcoming', archived: m['archived'] ?? false,
              recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
            )));
    } catch (_) {
    } finally {
      _loading = false;
      super.notifyListeners();
      _syncReminders();
    }
  }

}
