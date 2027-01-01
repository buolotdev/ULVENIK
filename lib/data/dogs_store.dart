import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import 'media_store.dart';
import 'persist.dart';

/// Saved framing for a wide cover photo, stored relative to the frame size.
class DogCoverCrop {
  final double scale;
  final double dx;
  final double dy;
  const DogCoverCrop({this.scale = 1, this.dx = 0, this.dy = 0});
  static const none = DogCoverCrop();

  Map<String, dynamic> toJson() => {'scale': scale, 'dx': dx, 'dy': dy};
  factory DogCoverCrop.fromJson(Map m) => DogCoverCrop(
        scale: (m['scale'] as num?)?.toDouble() ?? 1,
        dx: (m['dx'] as num?)?.toDouble() ?? 0,
        dy: (m['dy'] as num?)?.toDouble() ?? 0,
      );
}

/// A dog profile: real saved record, not fixed demo data. Edits, the chosen
/// cover photo and its framing, archiving and deleting all change the one
/// saved dog and persist to the device.
class DogInfo {
  final String id;
  String name;
  String breed;
  String age;
  String sex;
  String? photoUrl; // seeded sample photo or backend signed cover URL
  String? localPhotoPath; // a photo the user picked, takes priority
  String? heroMediaId; // synced Media UUID on the shared backend
  DogCoverCrop coverCrop;
  DateTime? lastActive;
  bool isClient;
  String? ownerName;
  int sessionCount;
  int totalMinutes; // sum of recorded session durations only
  bool archived;
  String reproductiveStatus; // Intact | Spayed | Neutered | Unknown
  DateTime? reproductiveStatusDate;
  int recordVersion;

  DogInfo({
    required this.id,
    required this.name,
    required this.breed,
    required this.age,
    required this.sex,
    this.photoUrl,
    this.localPhotoPath,
    this.heroMediaId,
    this.coverCrop = DogCoverCrop.none,
    this.lastActive,
    this.isClient = false,
    this.ownerName,
    this.sessionCount = 0,
    this.totalMinutes = 0,
    this.archived = false,
    this.reproductiveStatus = 'Unknown',
    this.reproductiveStatusDate,
    this.recordVersion = 1,
  });

  /// "Breed · age · sex", the approved secondary line on dog cards.
  String get details => [
        breed,
        age,
        sex,
        if (reproductiveStatus != 'Unknown' && reproductiveStatus.isNotEmpty) reproductiveStatus,
      ].where((v) => v.isNotEmpty).join(' · ');

  /// The photo to show: a user-picked photo first, else the seeded or cloud one.
  ImageProvider? get photoProvider {
    if (localPhotoPath != null &&
        localPhotoPath!.isNotEmpty &&
        (File(localPhotoPath!).existsSync() || photoUrl == null || photoUrl!.isEmpty)) {
      return FileImage(File(localPhotoPath!));
    }
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return photoUrl!.startsWith('assets/') ? AssetImage(photoUrl!) : NetworkImage(photoUrl!);
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'breed': breed,
        'age': age,
        'sex': sex,
        'photoUrl': photoUrl,
        'localPhotoPath': localPhotoPath,
        'heroMediaId': heroMediaId,
        'coverCrop': coverCrop.toJson(),
        'lastActive': lastActive?.toIso8601String(),
        'isClient': isClient,
        'ownerName': ownerName,
        'sessionCount': sessionCount,
        'totalMinutes': totalMinutes,
        'archived': archived,
        'reproductiveStatus': reproductiveStatus,
        if (reproductiveStatusDate != null) 'reproductiveStatusDate': reproductiveStatusDate!.toIso8601String(),
        'recordVersion': recordVersion,
      };

  factory DogInfo.fromJson(Map m) => DogInfo(
        id: m['id'],
        name: m['name'],
        breed: m['breed'],
        age: m['age'],
        sex: m['sex'],
        photoUrl: m['photoUrl'],
        localPhotoPath: m['localPhotoPath'],
        heroMediaId: m['heroMediaId'],
        coverCrop: m['coverCrop'] is Map ? DogCoverCrop.fromJson(m['coverCrop'] as Map) : DogCoverCrop.none,
        lastActive: DateTime.tryParse('${m['lastActive'] ?? ''}'),
        isClient: m['isClient'] ?? false,
        ownerName: m['ownerName'],
        sessionCount: m['sessionCount'] ?? 0,
        totalMinutes: m['totalMinutes'] ?? 0,
        archived: m['archived'] ?? false,
        reproductiveStatus: m['reproductiveStatus'] ?? 'Unknown',
        reproductiveStatusDate: DateTime.tryParse('${m['reproductiveStatusDate'] ?? ''}'),
        recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
      );
}

class DogsStore extends ChangeNotifier {
  DogsStore._();
  static final DogsStore instance = DogsStore._();

  void setReproductiveStatus(String dogName, String status, {DateTime? date}) {
    final idx = _dogs.indexWhere((d) => d.name == dogName);
    if (idx < 0) return;
    _dogs[idx].reproductiveStatus = status;
    if (date != null) _dogs[idx].reproductiveStatusDate = date;
    notifyListeners();
  }

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _dogs.clear();
    _uploadingCoverIds.clear();
    _pendingCoverUploadIds.clear();
    _failedCoverPaths.clear();
    notifyListeners();
  }

  static const _uuid = Uuid();
  final List<DogInfo> _dogs = [];
  final Set<String> _uploadingCoverIds = {};
  final Map<String, String> _pendingCoverUploadIds = {};
  final Set<String> _failedCoverPaths = {};
  String _newId() => _uuid.v4();

  Future<void> load() async {
    final j = await Persist.read('store.dogs');
    if (j is List && j.isNotEmpty) {
      _dogs
        ..clear()
        ..addAll([for (final m in j.cast<Map>()) DogInfo.fromJson(m)]);
      final hadDummy = _dogs.any(_isIllustrativeSeedDog);
      if (hadDummy) {
        _dogs.removeWhere(_isIllustrativeSeedDog);
        _save();
      }
    } else {
      _dogs.clear();
    }
    notifyListeners();
  }

  static bool _isIllustrativeSeedDog(DogInfo d) {
    if (d.localPhotoPath != null && d.localPhotoPath!.isNotEmpty) return false;
    if (d.archived || d.recordVersion != 1) return false;
    if (d.photoUrl != null && d.photoUrl!.startsWith('assets/images/')) {
      return switch (d.name) {
        'Murphy' => d.breed == 'Golden Retriever' && d.photoUrl == 'assets/images/calendar_dog_thumb.jpg',
        'Bella' => d.breed == 'Belgian Malinois' && d.photoUrl == 'assets/images/photo_viewer_1.jpg',
        'Luna' => d.breed == 'Border Collie' && d.photoUrl == 'assets/images/photo_viewer_2.jpg',
        'Axel' => d.breed == 'Dutch Shepherd' && d.photoUrl == 'assets/images/calendar_hero_banner.jpg',
        _ => false,
      };
    }
    if (d.photoUrl == null && d.sessionCount == 0 && d.totalMinutes == 0) {
      return switch (d.name) {
        'Monty' => d.breed == 'Mixed Breed' && d.age == '1 yr' && d.sex == 'Male' && !d.isClient,
        'Nova' => d.breed == 'German Shepherd' && d.age == '6 mos' && d.sex == 'Female' && !d.isClient,
        'Bailey' => d.breed == 'Labrador Retriever' && d.age == '3 yrs' && d.sex == 'Female' && d.isClient && d.ownerName == 'Olivia Reed',
        _ => false,
      };
    }
    return false;
  }

  void _save() => Persist.write('store.dogs', [for (final d in _dogs) d.toJson()]);

  void _touch() {
    _save();
    notifyListeners();
  }

  List<DogInfo> get all => _dogs.where((d) => !d.archived).toList();
  List<DogInfo> get myDogs => all.where((d) => !d.isClient).toList();
  List<DogInfo> get clientDogs => all.where((d) => d.isClient).toList();
  List<DogInfo> get archivedDogs => _dogs.where((d) => d.archived).toList();

  /// Resolves a dog's UUID by display name for foreign-key sync payloads.
  String? dogIdForName(String name) {
    final clean = name.trim().toLowerCase();
    for (final d in _dogs) {
      if (d.name.trim().toLowerCase() == clean && isValidUuid(d.id)) {
        return d.id;
      }
    }
    return null;
  }

  /// Resolves a dog's display name from a cloud UUID delta.
  String dogNameForId(String? dogId, {String fallback = 'Dog'}) {
    if (dogId == null || dogId.isEmpty) return fallback;
    for (final d in _dogs) {
      if (d.id == dogId) return d.name;
    }
    return _dogs.isNotEmpty ? _dogs.first.name : fallback;
  }

  DogInfo dogNamed(String name) {
    final clean = name.trim().toLowerCase();
    return _dogs.firstWhere(
      (d) => d.name.trim().toLowerCase() == clean,
      orElse: () {
        if (all.isNotEmpty) return all.first;
        if (_dogs.isNotEmpty) return _dogs.first;
        return DogInfo(
          id: 'fallback_$name',
          name: name,
          breed: '',
          age: '',
          sex: '',
        );
      },
    );
  }

  /// Adds a new, user-created dog profile and saves it immediately.
  DogInfo create({
    required String name,
    required String breed,
    required String age,
    required String sex,
    bool isClient = false,
    String? ownerName,
    String? localPhotoPath,
  }) {
    final dog = DogInfo(
      id: _newId(),
      name: name,
      breed: breed,
      age: age,
      sex: sex,
      isClient: isClient,
      ownerName: ownerName,
      localPhotoPath: localPhotoPath,
    );
    _dogs.add(dog);
    _touch();
    SyncEngine.instance.enqueueMutation(
      entityType: 'dog',
      recordId: dog.id,
      actionType: 'CREATE',
      baseVersion: 0,
      payload: _toSyncPayload(dog),
    );
    if (localPhotoPath != null && localPhotoPath.isNotEmpty) {
      unawaited(_uploadAndSyncCoverPhoto(dog, localPhotoPath));
    }
    return dog;
  }

  void setPhoto(DogInfo d, String path) {
    d.localPhotoPath = path;
    d.heroMediaId = null;
    _pendingCoverUploadIds.remove(d.id);
    _failedCoverPaths.removeWhere((k) => k.startsWith('${d.id}:'));
    _touch();
    unawaited(_uploadAndSyncCoverPhoto(d, path));
  }

  Future<void> _uploadAndSyncCoverPhoto(DogInfo d, String path) async {
    final failKey = '${d.id}:$path';
    if (_uploadingCoverIds.contains(d.id) || _failedCoverPaths.contains(failKey)) {
      return;
    }
    _uploadingCoverIds.add(d.id);
    try {
      final uploadId = _pendingCoverUploadIds.putIfAbsent(d.id, () => _newId());
      final uploaded = await MediaStore.instance.uploadLocalFile(
        filePath: path,
        id: uploadId,
        dogId: isValidUuid(d.id) ? d.id : null,
        title: '${d.name} Cover',
      );
      if (uploaded == null) {
        _failedCoverPaths.add(failKey);
        return;
      }
      final prevHero = d.heroMediaId;
      d.heroMediaId = uploaded.mediaId;
      _pendingCoverUploadIds.remove(d.id);
      if (uploaded.signedUrl != null && uploaded.signedUrl!.isNotEmpty) {
        d.photoUrl = uploaded.signedUrl;
      }
      _touch();
      if (isValidUuid(d.id)) {
        await SyncEngine.instance.enqueueMutation(
          entityType: 'dog',
          recordId: d.id,
          actionType: 'UPDATE',
          baseVersion: d.recordVersion,
          payload: {'heroMediaId': uploaded.mediaId},
          baseSnapshot: {'heroMediaId': prevHero},
        );
      }
    } finally {
      _uploadingCoverIds.remove(d.id);
    }
  }

  /// Reconciles local-only cover photos to backend and refreshes signed cover
  /// URLs for cloud-synced dogs so Web and Mobile display identical covers.
  Future<void> syncCoverPhotosWithBackend() async {
    for (final d in List.of(_dogs)) {
      if (!d.archived &&
          d.localPhotoPath != null &&
          d.localPhotoPath!.isNotEmpty &&
          (d.heroMediaId == null || d.heroMediaId!.isEmpty)) {
        await _uploadAndSyncCoverPhoto(d, d.localPhotoPath!);
      } else if (d.heroMediaId != null && d.heroMediaId!.isNotEmpty) {
        final url = await MediaStore.instance.fetchSignedMediaUrl(d.heroMediaId!);
        if (url != null && url.isNotEmpty && url != d.photoUrl) {
          d.photoUrl = url;
          _touch();
        }
      }
    }
  }

  void setCoverCrop(DogInfo d, DogCoverCrop crop) {
    final prevCrop = d.coverCrop.toJson();
    d.coverCrop = crop;
    _touch();
    SyncEngine.instance.enqueueMutation(
      entityType: 'dog',
      recordId: d.id,
      actionType: 'UPDATE',
      baseVersion: d.recordVersion,
      payload: {'coverCrop': crop.toJson()},
      baseSnapshot: {'coverCrop': prevCrop},
    );
  }

  void setArchived(DogInfo d, bool v) {
    final prev = d.archived;
    d.archived = v;
    _touch();
    SyncEngine.instance.enqueueMutation(
      entityType: 'dog',
      recordId: d.id,
      actionType: 'ARCHIVE',
      baseVersion: d.recordVersion,
      payload: {'isArchived': v},
      baseSnapshot: {'isArchived': prev},
    );
  }

  void updateDog(
    DogInfo d, {
    String? name,
    String? breed,
    String? age,
    String? sex,
  }) {
    final baseSnap = <String, dynamic>{
      'name': d.name,
      'breed': d.breed,
      'ageLabel': d.age,
      'sex': d.sex,
    };
    if (name != null && name.trim().isNotEmpty) d.name = name.trim();
    if (breed != null && breed.trim().isNotEmpty) d.breed = breed.trim();
    if (age != null && age.trim().isNotEmpty) d.age = age.trim();
    if (sex != null && sex.trim().isNotEmpty) d.sex = sex.trim();
    _touch();
    SyncEngine.instance.enqueueMutation(
      entityType: 'dog',
      recordId: d.id,
      actionType: 'UPDATE',
      baseVersion: d.recordVersion,
      payload: {
        'name': d.name,
        'breed': d.breed,
        'ageLabel': d.age,
        'sex': d.sex,
      },
      baseSnapshot: baseSnap,
    );
  }

  void delete(String id) {
    final existing = _dogs.where((d) => d.id == id).firstOrNull;
    _dogs.removeWhere((d) => d.id == id);
    _touch();
    if (existing != null) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'dog',
        recordId: id,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  /// Applies an incremental cloud delta from `/api/v1/sync/pull` (including soft-delete tombstones).
  void applyCloudDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      _dogs.removeWhere((d) => d.id == recordId);
      _touch();
      return;
    }

    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    final idx = _dogs.indexWhere((d) => d.id == recordId);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final cloudHeroId = rec['heroMediaId'] as String?;

    if (idx >= 0) {
      final d = _dogs[idx];
      d.name = (rec['name'] as String?) ?? d.name;
      d.breed = (rec['breed'] as String?) ?? d.breed;
      d.age = (rec['ageLabel'] as String?) ?? d.age;
      d.sex = (rec['sex'] as String?) ?? d.sex;
      d.archived = (rec['isArchived'] as bool?) ?? d.archived;
      d.isClient = (rec['isClientDog'] as bool?) ?? d.isClient;
      d.ownerName = rec['externalOwnerName'] as String?;
      if (cloudHeroId != null && cloudHeroId.isNotEmpty) {
        if (d.heroMediaId != cloudHeroId) {
          d.heroMediaId = cloudHeroId;
          d.localPhotoPath = null;
        }
      } else if (rec.containsKey('heroMediaId') && cloudHeroId == null && d.heroMediaId != null) {
        d.heroMediaId = null;
        d.photoUrl = null;
      }
      if (rec['coverCrop'] is Map) {
        d.coverCrop = DogCoverCrop.fromJson(rec['coverCrop'] as Map);
      }
      d.recordVersion = version;
    } else {
      _dogs.add(
        DogInfo(
          id: recordId,
          name: (rec['name'] as String?) ?? 'Dog',
          breed: (rec['breed'] as String?) ?? '',
          age: (rec['ageLabel'] as String?) ?? '',
          sex: (rec['sex'] as String?) ?? '',
          heroMediaId: cloudHeroId,
          isClient: (rec['isClientDog'] as bool?) ?? false,
          ownerName: rec['externalOwnerName'] as String?,
          archived: (rec['isArchived'] as bool?) ?? false,
          coverCrop: rec['coverCrop'] is Map
              ? DogCoverCrop.fromJson(rec['coverCrop'] as Map)
              : DogCoverCrop.none,
          recordVersion: version,
        ),
      );
    }
    _touch();
  }

  Map<String, dynamic> _toSyncPayload(DogInfo d) => {
        'name': d.name,
        'breed': d.breed,
        'ageLabel': d.age,
        'sex': d.sex,
        if (d.heroMediaId != null && isValidUuid(d.heroMediaId!)) 'heroMediaId': d.heroMediaId,
        'coverCrop': d.coverCrop.toJson(),
        'isClientDog': d.isClient,
        'externalOwnerName': d.ownerName,
        'isArchived': d.archived,
      };
}
