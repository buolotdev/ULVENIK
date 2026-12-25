import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:path_provider/path_provider.dart';
import '../screens/training_screen.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import '../widgets/photo_picker.dart';
import 'dogs_store.dart';
import 'goals_store.dart';
import 'media_store.dart';
import 'persist.dart';

/// Everything the user can add to a skill or exercise beyond its name.
class ItemInfo {
  String description;
  String notes;

  /// A photo picked on this device (not uploaded).
  String? photo;
  double coverScale;
  double coverDx;
  double coverDy;
  bool archived;
  bool focus;
  DateTime? createdAt;

  /// Backend record version, needed so later edits are accepted.
  int version;

  ItemInfo({
    this.description = '',
    this.notes = '',
    this.photo,
    this.coverScale = 1,
    this.coverDx = 0,
    this.coverDy = 0,
    this.archived = false,
    this.focus = false,
    this.createdAt,
    this.version = 1,
  });

  Map<String, dynamic> toJson() => {
        'description': description,
        'notes': notes,
        'photo': photo,
        'coverScale': coverScale,
        'coverDx': coverDx,
        'coverDy': coverDy,
        'archived': archived,
        'focus': focus,
        'createdAt': createdAt?.toIso8601String(),
        'version': version,
      };

  factory ItemInfo.fromJson(Map m) => ItemInfo(
        description: m['description'] ?? '',
        notes: m['notes'] ?? '',
        photo: m['photo'],
        coverScale: (m['coverScale'] as num?)?.toDouble() ?? 1,
        coverDx: (m['coverDx'] as num?)?.toDouble() ?? 0,
        coverDy: (m['coverDy'] as num?)?.toDouble() ?? 0,
        archived: m['archived'] ?? false,
        focus: m['focus'] ?? false,
        createdAt: dt(m['createdAt']),
        version: (m['version'] as num?)?.toInt() ?? 1,
      );
}

/// Details, archive and delete for the user's skills and exercises. Keys are
/// the backend record ids, so a rename keeps everything.
class SkillLibrary {
  SkillLibrary._();

  static final Map<String, ItemInfo> _info = {};

  static Future<void> load() async {
    final j = await Persist.read('store.skillInfo');
    _info.clear();
    if (j is Map) {
      for (final e in j.entries) {
        _info['${e.key}'] = ItemInfo.fromJson(e.value as Map);
      }
    }
  }

  static void reset() => _info.clear();

  static ItemInfo info(String key) => _info[key] ?? ItemInfo();

  static ItemInfo _edit(String key) => _info.putIfAbsent(key, ItemInfo.new);

  static void _save() =>
      Persist.write('store.skillInfo', {for (final e in _info.entries) e.key: e.value.toJson()});

  /// Saves and tells every screen showing the catalog to rebuild.
  static void _changed() {
    _save();
    final n = TrainingSessionStore.skillCatalogNotifier;
    n.value = List.of(n.value);
  }

  // ── Lookup ──────────────────────────────────────────────────────────────
  static SkillCatalogEntry? entry(String skill, String? dog) {
    final key = normalizeTrainingKey(skill);
    final dogId = (dog == null || dog.trim().isEmpty)
        ? null
        : DogsStore.instance.dogIdForName(dog);
    SkillCatalogEntry? fallback;
    for (final e in TrainingSessionStore.catalogForDog(dog, includeArchived: true)) {
      if (normalizeTrainingKey(e.skillName) != key) continue;
      if (dogId != null && e.dogId == dogId) return e;
      fallback ??= e;
    }
    return fallback;
  }

  static String skillKey(String skill, String? dog) =>
      entry(skill, dog)?.id ?? 'name:${normalizeTrainingKey(skill)}';

  static String exerciseKey(String skill, String exercise, String? dog) =>
      entry(skill, dog)?.exerciseIds[exercise] ??
      'name:${normalizeTrainingKey(skill)}/${normalizeTrainingKey(exercise)}';

  static ItemInfo skillInfo(String skill, String? dog) => info(skillKey(skill, dog));

  static ItemInfo exerciseInfo(String skill, String exercise, String? dog) =>
      info(exerciseKey(skill, exercise, dog));

  /// Exercises of a skill, active or archived.
  static List<String> exercises(String skill, String? dog, {bool archived = false}) => [
        for (final x in entry(skill, dog)?.exercises ?? const <String>[])
          if (exerciseInfo(skill, x, dog).archived == archived) x,
      ];

  // ── Edits ───────────────────────────────────────────────────────────────
  /// The version to send with the next change to [id]; counts that change.
  static int takeVersion(String id) {
    final i = _edit(id);
    final v = i.version;
    i.version = v + 1;
    _save();
    return v;
  }

  static void update(
    String key, {
    String? description,
    String? notes,
    bool? archived,
    bool? focus,
    String? photo,
    bool clearPhoto = false,
    double? coverScale,
    double? coverDx,
    double? coverDy,
  }) {
    final i = _edit(key);
    final synced = <String, dynamic>{};
    final before = <String, dynamic>{};
    if (description != null && description != i.description) {
      before['description'] = i.description;
      synced['description'] = i.description = description;
    }
    if (notes != null && notes != i.notes) {
      before['notes'] = i.notes;
      synced['notes'] = i.notes = notes;
    }
    if (archived != null && archived != i.archived) {
      before['isArchived'] = i.archived;
      synced['isArchived'] = i.archived = archived;
    }
    if (focus != null) i.focus = focus;
    if (clearPhoto) i.photo = null;
    if (photo != null) {
      i.photo = photo;
      i.coverScale = 1;
      i.coverDx = i.coverDy = 0;
    }
    if (coverScale != null) i.coverScale = coverScale;
    if (coverDx != null) i.coverDx = coverDx;
    if (coverDy != null) i.coverDy = coverDy;
    if (synced.isNotEmpty && isValidUuid(key)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'skill_exercise',
        recordId: key,
        actionType: 'UPDATE',
        baseVersion: takeVersion(key),
        payload: synced,
        baseSnapshot: before,
      );
    }
    _changed();
  }

  /// Marks a newly added record so "Date added" can sort it.
  static void created(String key) {
    _edit(key).createdAt ??= DateTime.now();
    _save();
  }

  /// Copies what the server knows about a record.
  static void applyRemote(String id, Map rec, {int? version}) {
    final i = _edit(id);
    if (rec['description'] is String) i.description = rec['description'];
    if (rec['notes'] is String) i.notes = rec['notes'];
    if (rec['isArchived'] is bool) i.archived = rec['isArchived'];
    i.createdAt = dt(rec['createdAt']) ?? i.createdAt;
    i.version = version ?? (rec['recordVersion'] as num?)?.toInt() ?? i.version;
    _save();
  }

  static void _pushDelete(String id) {
    if (!isValidUuid(id)) return;
    SyncEngine.instance.enqueueMutation(
      entityType: 'skill_exercise',
      recordId: id,
      actionType: 'DELETE',
      baseVersion: info(id).version,
    );
  }

  /// Removes the exercise from the library. Recorded sessions keep it.
  static void deleteExercise(String skill, String exercise, String? dog) {
    final e = entry(skill, dog);
    if (e == null) return;
    final key = exerciseKey(skill, exercise, dog);
    _pushDelete(key);
    _info.remove(key);
    final n = TrainingSessionStore.skillCatalogNotifier;
    n.value = [
      for (final x in n.value)
        if (identical(x, e))
          x.copyWith(
            exercises: [for (final name in x.exercises) if (name != exercise) name],
            exerciseIds: {...x.exerciseIds}..remove(exercise),
          )
        else
          x,
    ];
    TrainingSessionStore.saveCatalog();
    _save();
  }

  /// Removes the skill and its exercises. Recorded sessions keep them.
  static void deleteSkill(String skill, String? dog) {
    final e = entry(skill, dog);
    if (e == null) return;
    for (final x in List.of(e.exercises)) {
      final key = exerciseKey(skill, x, dog);
      _pushDelete(key);
      _info.remove(key);
    }
    final key = skillKey(skill, dog);
    _pushDelete(key);
    _info.remove(key);
    final n = TrainingSessionStore.skillCatalogNotifier;
    n.value = [for (final x in n.value) if (!identical(x, e)) x];
    TrainingSessionStore.saveCatalog();
    _save();
  }

  // ── Related records (only what really exists) ───────────────────────────
  /// Completed sessions of [dog] containing the skill (or one exercise of it).
  static List<TrainingSession> sessions(String dog, String skill, [String? exercise]) {
    final s = normalizeTrainingKey(skill);
    final x = exercise == null ? null : normalizeTrainingKey(exercise);
    return [
      for (final session in TrainingSessionStore.sessionsNotifier.value)
        if (session.dogName == dog &&
            session.status == SessionStatus.completed &&
            session.recordedSkills.any((r) =>
                normalizeTrainingKey(r.skillName) == s &&
                (x == null || r.exercises.any((e) => normalizeTrainingKey(e.name) == x))))
          session,
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Media attached to this dog's sessions that include the skill/exercise.
  static List<MediaItem> media(String dog, String skill, [String? exercise]) {
    final keys = {for (final s in sessions(dog, skill, exercise)) 'training:${s.id}'};
    return [
      for (final i in MediaStore.instance.items(dog))
        if (i.links.any((l) => keys.contains(l.key))) i,
    ];
  }

  static bool goalMatchesSkill(GoalInfo g, String dog, String skillName) {
    final skillId = entry(skillName, dog)?.id;
    final normName = normalizeTrainingKey(skillName);
    return g.linkedRecords.any((r) =>
        (skillId != null && r == skillId) ||
        normalizeTrainingKey(r) == normName);
  }

  /// Goals of [dog] linked to a skill or exercise name.
  static List<GoalInfo> goals(String dog, String name) => [
        for (final g in GoalsStore.instance.goalsFor(dog))
          if (g.status != GoalStatus.completed && goalMatchesSkill(g, dog, name)) g,
      ];

  /// Keeps goal links pointing at a renamed skill or exercise.
  static void relinkGoals(String dog, String from, String to) {
    for (final g in GoalsStore.instance.goalsFor(dog)) {
      if (!g.linkedRecords.contains(from)) continue;
      g.linkedRecords = [for (final r in g.linkedRecords) r == from ? to : r];
      GoalsStore.instance.save(g);
    }
  }

  // ── Photos ──────────────────────────────────────────────────────────────
  /// Lets the user pick a photo and keeps a private copy of it.
  static Future<String?> pickPhoto(BuildContext context) async =>
      _keep(await pickPhotoPath(context));

  /// Same, going straight to the camera or the library.
  static Future<String?> pickFrom(BuildContext context, ImageSource source) async =>
      _keep(await pickPhotoPathFrom(context, source));

  static Future<String?> _keep(String? path) async {
    if (path == null || kIsWeb) return path;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ext = path.contains('.') ? path.split('.').last : 'jpg';
      return (await File(path).copy('${dir.path}/skill_${newSyncUuid()}.$ext')).path;
    } catch (_) {
      return path;
    }
  }

  static ImageProvider? image(String? path) {
    if (path == null || path.isEmpty) return null;
    if (kIsWeb) return NetworkImage(path);
    return File(path).existsSync() ? FileImage(File(path)) : null;
  }

  static ImageProvider? dogPhoto(String dog) {
    for (final d in DogsStore.instance.all) {
      if (d.name == dog) return d.photoProvider;
    }
    return null;
  }

  /// The skill's own photo, else the dog's profile photo, else nothing.
  static ImageProvider? skillImage(String skill, String dog) =>
      image(skillInfo(skill, dog).photo) ?? dogPhoto(dog);

  static ImageProvider? exerciseImage(String skill, String exercise, String dog) =>
      image(exerciseInfo(skill, exercise, dog).photo) ?? skillImage(skill, dog);
}
