import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';

/// Trainer Pack client data. Everything here is entered by the trainer; there
/// are no sample clients. Saved on the device and synchronised offline-first.
/// Trainer notes are private and are never shared with a client.
class TrainerClient {
  final String id;
  String name;
  String email;
  String phone;
  List<String> dogs;
  DateTime clientSince;
  bool active; // false = Inactive
  bool archived;
  bool pinned;
  int recordVersion;
  TrainerClient({
    required this.id,
    required this.name,
    this.email = '',
    this.phone = '',
    List<String>? dogs,
    DateTime? clientSince,
    this.active = true,
    this.archived = false,
    this.pinned = false,
    this.recordVersion = 1,
  })  : dogs = dogs ?? [],
        clientSince = clientSince ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'dogs': dogs,
        'since': clientSince.toIso8601String(),
        'active': active,
        'archived': archived,
        'pinned': pinned,
        'recordVersion': recordVersion,
      };
  factory TrainerClient.fromJson(Map<String, dynamic> j) => TrainerClient(
        id: j['id'] as String,
        name: j['name'] as String,
        email: (j['email'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        dogs: [for (final d in (j['dogs'] as List? ?? [])) d as String],
        clientSince: DateTime.tryParse((j['since'] as String?) ?? ''),
        active: (j['active'] as bool?) ?? true,
        archived: (j['archived'] as bool?) ?? false,
        pinned: (j['pinned'] as bool?) ?? false,
        recordVersion: (j['recordVersion'] as num?)?.toInt() ?? 1,
      );
}

const kHomeworkProgress = ['Not started', 'In progress', 'Completed'];

class Homework {
  final String id;
  final String clientId;
  String dog;
  String title;
  String instructions;
  DateTime? due;
  String progress; // Not started | In progress | Completed
  bool assigned; // false = draft
  final DateTime createdAt;
  int recordVersion;
  Homework({
    required this.id,
    required this.clientId,
    required this.dog,
    required this.title,
    this.instructions = '',
    this.due,
    this.progress = 'Not started',
    this.assigned = true,
    DateTime? createdAt,
    this.recordVersion = 1,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get outstanding => assigned && progress != 'Completed';

  /// Timing is separate from progress: overdue never replaces progress.
  String get timing {
    if (due == null) return 'No due date';
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final d = DateTime(due!.year, due!.month, due!.day);
    final diff = d.difference(today).inDays;
    if (progress != 'Completed' && diff < 0) return 'Overdue';
    if (diff == 0) return 'Due today';
    if (diff == 1) return 'Due tomorrow';
    return 'Due ${d.day}/${d.month}/${d.year}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientId': clientId,
        'dog': dog,
        'title': title,
        'instructions': instructions,
        'due': due?.toIso8601String(),
        'progress': progress,
        'assigned': assigned,
        'created': createdAt.toIso8601String(),
        'recordVersion': recordVersion,
      };
  factory Homework.fromJson(Map<String, dynamic> j) => Homework(
        id: j['id'] as String,
        clientId: j['clientId'] as String,
        dog: (j['dog'] as String?) ?? '',
        title: j['title'] as String,
        instructions: (j['instructions'] as String?) ?? '',
        due: DateTime.tryParse((j['due'] as String?) ?? ''),
        progress: (j['progress'] as String?) ?? 'Not started',
        assigned: (j['assigned'] as bool?) ?? true,
        createdAt: DateTime.tryParse((j['created'] as String?) ?? ''),
        recordVersion: (j['recordVersion'] as num?)?.toInt() ?? 1,
      );
}

class TrainerNote {
  final String id;
  final String clientId;
  String text;
  final DateTime at;
  int recordVersion;
  TrainerNote({
    required this.id,
    required this.clientId,
    required this.text,
    DateTime? at,
    this.recordVersion = 1,
  }) : at = at ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientId': clientId,
        'text': text,
        'at': at.toIso8601String(),
        'recordVersion': recordVersion,
      };
  factory TrainerNote.fromJson(Map<String, dynamic> j) => TrainerNote(
        id: j['id'] as String,
        clientId: j['clientId'] as String,
        text: j['text'] as String,
        at: DateTime.tryParse((j['at'] as String?) ?? ''),
        recordVersion: (j['recordVersion'] as num?)?.toInt() ?? 1,
      );
}

/// What a trainer may do with one client's records. Only actions the trainer
/// is entitled to configure live here; owner-controlled data (health) and
/// private trainer notes are never granted through these switches.
class AccessGrant {
  String preset; // Read Only | Training & Homework | Custom
  Set<String> grants;
  final List<AccessChange> history;
  AccessGrant({this.preset = 'Read Only', Set<String>? grants, List<AccessChange>? history})
      : grants = grants ?? {},
        history = history ?? [];

  Map<String, dynamic> toJson() =>
      {'preset': preset, 'grants': grants.toList(), 'history': [for (final h in history) h.toJson()]};
  factory AccessGrant.fromJson(Map<String, dynamic> j) => AccessGrant(
        preset: (j['preset'] as String?) ?? 'Read Only',
        grants: {for (final g in (j['grants'] as List? ?? [])) g as String},
        history: [for (final h in (j['history'] as List? ?? [])) AccessChange.fromJson(h as Map<String, dynamic>)],
      );
}

class AccessChange {
  final String actor;
  final String summary;
  final DateTime at;
  AccessChange(this.actor, this.summary, this.at);
  Map<String, dynamic> toJson() => {'actor': actor, 'summary': summary, 'at': at.toIso8601String()};
  factory AccessChange.fromJson(Map<String, dynamic> j) =>
      AccessChange((j['actor'] as String?) ?? '', (j['summary'] as String?) ?? '', DateTime.tryParse((j['at'] as String?) ?? '') ?? DateTime.now());
}

/// The trainer's one saved business identity. Nothing is pre-filled and no
/// verified/accredited status is ever inferred from what is entered.
class TrainerProfile {
  TrainerProfile({String? id, this.recordVersion = 1}) : id = id ?? newSyncUuid();
  String id;
  int recordVersion;
  String businessName = '';
  String trainerName = ''; // empty = use the saved personal name
  String bio = '';
  String email = '';
  String instagram = '';
  String website = '';
  String photoPath = '';
  String coverPath = '';
  List<String> expertise = [];
  List<Map<String, String>> qualifications = []; // title, org, awarded, expires
  List<Map<String, String>> services = []; // name, description, duration, amount, currency, basis, enquiry

  Map<String, dynamic> toJson() => {
        'id': id,
        'recordVersion': recordVersion,
        'businessName': businessName,
        'trainerName': trainerName,
        'bio': bio,
        'email': email,
        'instagram': instagram,
        'website': website,
        'photoPath': photoPath,
        'coverPath': coverPath,
        'expertise': expertise,
        'qualifications': qualifications,
        'services': services,
      };

  static List<Map<String, String>> _maps(dynamic v) => [
        for (final m in (v as List? ?? [])) {for (final e in (m as Map).entries) e.key as String: '${e.value}'},
      ];

  factory TrainerProfile.fromJson(Map<String, dynamic> j) => TrainerProfile(
        id: isValidUuid(j['id'] as String?) ? j['id'] as String : null,
        recordVersion: (j['recordVersion'] as num?)?.toInt() ?? 1,
      )
    ..businessName = (j['businessName'] as String?) ?? ''
    ..trainerName = (j['trainerName'] as String?) ?? ''
    ..bio = (j['bio'] as String?) ?? ''
    ..email = (j['email'] as String?) ?? ''
    ..instagram = (j['instagram'] as String?) ?? ''
    ..website = (j['website'] as String?) ?? ''
    ..photoPath = (j['photoPath'] as String?) ?? ''
    ..coverPath = (j['coverPath'] as String?) ?? ''
    ..expertise = [for (final e in (j['expertise'] as List? ?? [])) e as String]
    ..qualifications = _maps(j['qualifications'])
    ..services = _maps(j['services']);
}

class TrainerStore extends ChangeNotifier {
  TrainerStore._();
  static final TrainerStore instance = TrainerStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _clients.clear();
    _homework.clear();
    _notes.clear();
    _access.clear();
    profile = TrainerProfile();
    notifyListeners();
  }

  final List<TrainerClient> _clients = [];
  final List<Homework> _homework = [];
  final List<TrainerNote> _notes = [];
  final Map<String, AccessGrant> _access = {};
  TrainerProfile profile = TrainerProfile();
  SharedPreferences? _p;

  String newId() => newSyncUuid();

  Future<void> load() async {
    try {
      _p = await SharedPreferences.getInstance();
      _clients
        ..clear()
        ..addAll([for (final j in jsonDecode(_p!.getString('trainer.clients') ?? '[]') as List) TrainerClient.fromJson(j as Map<String, dynamic>)]);
      _homework
        ..clear()
        ..addAll([for (final j in jsonDecode(_p!.getString('trainer.homework') ?? '[]') as List) Homework.fromJson(j as Map<String, dynamic>)]);
      _notes
        ..clear()
        ..addAll([for (final j in jsonDecode(_p!.getString('trainer.notes') ?? '[]') as List) TrainerNote.fromJson(j as Map<String, dynamic>)]);
      try {
        profile = TrainerProfile.fromJson(jsonDecode(_p!.getString('trainer.profile') ?? '{}') as Map<String, dynamic>);
      } catch (_) {
        profile = TrainerProfile();
      }
      _access
        ..clear()
        ..addAll({
          for (final e in (jsonDecode(_p!.getString('trainer.access') ?? '{}') as Map<String, dynamic>).entries)
            e.key: AccessGrant.fromJson(e.value as Map<String, dynamic>),
        });
    } catch (_) {}
  }

  Future<bool> saveProfile() {
    notifyListeners();
    if (isValidUuid(profile.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'trainer_profile',
        recordId: profile.id,
        actionType: profile.recordVersion <= 1 ? 'CREATE' : 'UPDATE',
        baseVersion: profile.recordVersion <= 1 ? 0 : profile.recordVersion,
        payload: {
          'businessName': profile.businessName,
          'trainerName': profile.trainerName,
          'bio': profile.bio,
          'contactEmail': profile.email,
          'instagram': profile.instagram,
          'website': profile.website,
          'expertise': profile.expertise,
          'qualifications': profile.qualifications,
          'services': profile.services,
        },
      );
    }
    return _persist();
  }

  AccessGrant access(String clientId) => _access.putIfAbsent(clientId, () => AccessGrant(grants: {...kPresetGrants['Read Only']!}));

  Future<bool> saveAccess(String clientId, AccessGrant g) {
    _access[clientId] = g;
    notifyListeners();
    return _persist();
  }

  Future<bool> _persist() async {
    try {
      final p = _p ?? await SharedPreferences.getInstance();
      _p = p;
      final a = await p.setString('trainer.clients', jsonEncode([for (final c in _clients) c.toJson()]));
      final b = await p.setString('trainer.homework', jsonEncode([for (final h in _homework) h.toJson()]));
      final c = await p.setString('trainer.notes', jsonEncode([for (final n in _notes) n.toJson()]));
      final d = await p.setString('trainer.access', jsonEncode({for (final e in _access.entries) e.key: e.value.toJson()}));
      final e = await p.setString('trainer.profile', jsonEncode(profile.toJson()));
      return a && b && c && d && e;
    } catch (_) {
      return false;
    }
  }

  // ── Clients ─────────────────────────────────────────────────────────────
  List<TrainerClient> clients() => List.of(_clients);
  TrainerClient? client(String id) => _clients.where((c) => c.id == id).firstOrNull;

  Future<bool> saveClient(TrainerClient c) {
    final existed = _clients.any((x) => x.id == c.id);
    if (!existed) _clients.add(c);
    notifyListeners();
    if (isValidUuid(c.id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'trainer_client',
        recordId: c.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? c.recordVersion : 0,
        payload: {
          'name': c.name,
          'email': c.email,
          'phone': c.phone,
          'clientSince': c.clientSince.toUtc().toIso8601String(),
          'isActive': c.active,
          'isPinned': c.pinned,
          'isArchived': c.archived,
        },
      );
    }
    return _persist();
  }

  Future<bool> touchClient() {
    notifyListeners();
    return _persist();
  }

  // ── Homework ────────────────────────────────────────────────────────────
  List<Homework> homework(String clientId) {
    final l = _homework.where((h) => h.clientId == clientId).toList();
    l.sort((a, b) {
      if (a.outstanding != b.outstanding) return a.outstanding ? -1 : 1;
      final ad = a.due, bd = b.due;
      if (ad != null && bd != null) return ad.compareTo(bd);
      if (ad != null) return -1;
      if (bd != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return l;
  }

  int outstandingCount(String clientId) => _homework.where((h) => h.clientId == clientId && h.outstanding).length;

  Future<bool> saveHomework(Homework h) {
    final existed = _homework.any((x) => x.id == h.id);
    if (!existed) _homework.add(h);
    notifyListeners();
    if (isValidUuid(h.id) && isValidUuid(h.clientId)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'homework',
        recordId: h.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? h.recordVersion : 0,
        payload: {
          'trainerClientId': h.clientId,
          'dogId': DogsStore.instance.dogIdForName(h.dog),
          'title': h.title,
          'instructions': h.instructions,
          'dueDate': h.due?.toUtc().toIso8601String(),
          'progress': h.progress,
          'isAssigned': h.assigned,
        },
      );
    }
    return _persist();
  }

  Future<bool> deleteHomework(String id) {
    final existing = _homework.where((h) => h.id == id).firstOrNull;
    _homework.removeWhere((h) => h.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'homework',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
    return _persist();
  }

  // ── Notes (private) ─────────────────────────────────────────────────────
  List<TrainerNote> notes(String clientId) =>
      _notes.where((n) => n.clientId == clientId).toList()..sort((a, b) => b.at.compareTo(a.at));

  Future<bool> addNote(TrainerNote n) {
    _notes.add(n);
    notifyListeners();
    if (isValidUuid(n.id) && isValidUuid(n.clientId)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'trainer_note',
        recordId: n.id,
        actionType: 'CREATE',
        baseVersion: 0,
        payload: {
          'trainerClientId': n.clientId,
          'body': n.text,
          'recordedAt': n.at.toUtc().toIso8601String(),
        },
      );
    }
    return _persist();
  }

  Future<bool> updateNote(TrainerNote n) {
    final idx = _notes.indexWhere((e) => e.id == n.id);
    if (idx != -1) {
      _notes[idx] = n;
    } else {
      _notes.add(n);
    }
    notifyListeners();
    if (isValidUuid(n.id) && isValidUuid(n.clientId)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'trainer_note',
        recordId: n.id,
        actionType: 'UPDATE',
        baseVersion: 0,
        payload: {
          'trainerClientId': n.clientId,
          'body': n.text,
          'recordedAt': n.at.toUtc().toIso8601String(),
        },
      );
    }
    return _persist();
  }

  Future<bool> deleteNote(String id) {
    final existing = _notes.where((n) => n.id == id).firstOrNull;
    _notes.removeWhere((n) => n.id == id);
    notifyListeners();
    if (existing != null && isValidUuid(id)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'trainer_note',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
    return _persist();
  }

  // ── Cloud Delta Appliers ────────────────────────────────────────────────
  void applyClientDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      _clients.removeWhere((c) => c.id == recordId);
      notifyListeners();
      _persist();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final idx = _clients.indexWhere((c) => c.id == recordId);
    if (idx >= 0) {
      final c = _clients[idx];
      c.name = (rec['name'] as String?) ?? c.name;
      c.email = (rec['email'] as String?) ?? c.email;
      c.phone = (rec['phone'] as String?) ?? c.phone;
      c.active = (rec['isActive'] as bool?) ?? c.active;
      c.pinned = (rec['isPinned'] as bool?) ?? c.pinned;
      c.archived = (rec['isArchived'] as bool?) ?? c.archived;
      c.recordVersion = version;
    } else {
      _clients.add(
        TrainerClient(
          id: recordId,
          name: (rec['name'] as String?) ?? 'Client',
          email: (rec['email'] as String?) ?? '',
          phone: (rec['phone'] as String?) ?? '',
          clientSince: parseSyncDate(rec['clientSince']),
          active: (rec['isActive'] as bool?) ?? true,
          pinned: (rec['isPinned'] as bool?) ?? false,
          archived: (rec['isArchived'] as bool?) ?? false,
          recordVersion: version,
        ),
      );
    }
    notifyListeners();
    _persist();
  }

  void applyHomeworkDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      _homework.removeWhere((h) => h.id == recordId);
      notifyListeners();
      _persist();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final item = Homework(
      id: recordId,
      clientId: (rec['trainerClientId'] as String?) ?? '',
      dog: DogsStore.instance.dogNameForId(rec['dogId'] as String?, fallback: ''),
      title: (rec['title'] as String?) ?? 'Homework',
      instructions: (rec['instructions'] as String?) ?? '',
      due: parseSyncDate(rec['dueDate']),
      progress: (rec['progress'] as String?) ?? 'Not started',
      assigned: (rec['isAssigned'] as bool?) ?? true,
      recordVersion: version,
    );
    final idx = _homework.indexWhere((h) => h.id == recordId);
    if (idx >= 0) {
      _homework[idx] = item;
    } else {
      _homework.add(item);
    }
    notifyListeners();
    _persist();
  }

  void applyNoteDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      _notes.removeWhere((n) => n.id == recordId);
      notifyListeners();
      _persist();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final item = TrainerNote(
      id: recordId,
      clientId: (rec['trainerClientId'] as String?) ?? '',
      text: (rec['body'] as String?) ?? '',
      at: parseSyncDate(rec['recordedAt']),
      recordVersion: version,
    );
    final idx = _notes.indexWhere((n) => n.id == recordId);
    if (idx >= 0) {
      _notes[idx] = item;
    } else {
      _notes.add(item);
    }
    notifyListeners();
    _persist();
  }

  void applyProfileDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    final rec = change['record'] as Map<String, dynamic>?;
    if (recordId == null || rec == null || change['is_deleted'] == true) return;
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    profile
      ..id = recordId
      ..recordVersion = version
      ..businessName = (rec['businessName'] as String?) ?? profile.businessName
      ..trainerName = (rec['trainerName'] as String?) ?? profile.trainerName
      ..bio = (rec['bio'] as String?) ?? profile.bio
      ..email = (rec['contactEmail'] as String?) ?? profile.email
      ..instagram = (rec['instagram'] as String?) ?? profile.instagram
      ..website = (rec['website'] as String?) ?? profile.website
      ..expertise = [for (final e in (rec['expertise'] is List ? rec['expertise'] as List : const [])) '$e']
      ..qualifications = TrainerProfile._maps(rec['qualifications'])
      ..services = TrainerProfile._maps(rec['services']);
    notifyListeners();
    _persist();
  }
}

/// Permission catalogue: section -> (key, label, helper). View always comes
/// first; the other actions depend on it.
const kAccessSections = <String, List<(String, String, String?)>>{
  'Dog Profile': [('profile.view', 'View dog profiles', null)],
  'Training': [
    ('training.view', 'View training sessions', null),
    ('training.add', 'Add training sessions', null),
    ('training.edit', 'Edit training sessions', null),
    ('training.delete', 'Delete training sessions', 'Only sessions you created.'),
  ],
  'S&C': [
    ('sc.view', 'View S&C sessions', null),
    ('sc.add', 'Add S&C sessions', null),
    ('sc.edit', 'Edit S&C sessions', null),
    ('sc.delete', 'Delete S&C sessions', 'Only sessions you created.'),
  ],
  'Goals': [
    ('goals.view', 'View goals', null),
    ('goals.add', 'Add goals', null),
    ('goals.edit', 'Edit goals', null),
    ('goals.achieve', 'Mark goals achieved', null),
  ],
  'Homework': [
    ('homework.view', 'View homework', null),
    ('homework.add', 'Assign homework', null),
    ('homework.edit', 'Edit homework', null),
  ],
  'Media': [
    ('media.view', 'View photos, videos and documents', null),
    ('media.add', 'Add photos, videos and documents', null),
  ],
  'Reports': [('reports.view', 'View reports', 'Reports are calculated from records you can already view.')],
  'Shared Notes': [
    ('notes.view', 'View shared notes', 'Private trainer notes are never shared.'),
    ('notes.add', 'Add shared notes', null),
  ],
};

/// Owner-controlled data: a trainer cannot grant this to themselves.
const kOwnerControlled = ['Health'];

const kPresetGrants = <String, Set<String>>{
  'Read Only': {
    'profile.view', 'training.view', 'sc.view', 'goals.view', 'homework.view', 'media.view', 'reports.view', 'notes.view',
  },
  'Training & Homework': {
    'profile.view', 'training.view', 'training.add', 'training.edit', 'sc.view', 'sc.add', 'sc.edit', 'goals.view',
    'homework.view', 'homework.add', 'homework.edit', 'media.view', 'media.add', 'reports.view', 'notes.view', 'notes.add',
  },
};
