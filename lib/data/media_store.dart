import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../services/sync_helpers.dart';
import 'dogs_store.dart';
import 'persist.dart';

String _mimeTypeForFileName(String fileName) {
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  switch (ext) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'gif':
      return 'image/gif';
    case 'heic':
      return 'image/heic';
    case 'heif':
      return 'image/heif';
    case 'mp4':
    case 'm4v':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    case 'webm':
      return 'video/webm';
    case 'mkv':
      return 'video/x-matroska';
    case 'pdf':
      return 'application/pdf';
    case 'csv':
      return 'text/csv';
    default:
      return 'text/plain';
  }
}

String _sniffMimeFromBytes(List<int> bytes, String fallback) {
  if (bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46) {
    return 'application/pdf';
  }
  if (bytes.length >= 8 &&
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    return fallback.startsWith('image/') ? 'image/heic' : 'video/mp4';
  }
  return fallback;
}

/// Dog Media library data: one item per file, however many records or
/// collections reach it. Per dog, in memory until a backend exists. No sample
/// media is ever created.
enum MediaType { photo, video, document }

MediaType mediaTypeFor(String fileName) {
  final lower = fileName.toLowerCase();
  final ext = lower.contains('.') ? lower.split('.').last : '';
  if (const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'heif', 'bmp'].contains(ext)) return MediaType.photo;
  if (const ['mp4', 'mov', 'm4v', 'avi', 'webm', 'mkv', '3gp'].contains(ext)) return MediaType.video;
  if (lower.startsWith('image:') || lower.startsWith('img_')) return MediaType.photo;
  if (lower.startsWith('video:')) return MediaType.video;
  return MediaType.document;
}

/// The camera and gallery hand over files named with a random id. Those get a
/// readable name from the time they were added; real file names are kept.
String readableMediaName(String name, DateTime now) {
  final random = RegExp(r'^(scaled_|image_picker_?)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-', caseSensitive: false);
  if (!random.hasMatch(name) && !name.startsWith('image_picker')) return name;
  String two(int n) => n.toString().padLeft(2, '0');
  final ext = name.contains('.') ? name.substring(name.lastIndexOf('.')) : '';
  final noun = mediaTypeFor(name) == MediaType.video ? 'Video' : 'Photo';
  return '$noun ${now.year}-${two(now.month)}-${two(now.day)} '
      '${two(now.hour)}.${two(now.minute)}.${two(now.second)}$ext';
}

/// A file chosen by the user (name, where it lives on the device, size).
class MediaFile {
  final String name;
  final String? path;
  final int size;
  const MediaFile(this.name, this.path, this.size);
}

/// Only real photos and videos: by extension, and not an archive or document
/// that has merely been renamed.
Future<bool> isPhotoOrVideo(MediaFile f) async {
  if (mediaTypeFor(f.name) == MediaType.document) return false;
  final path = f.path;
  if (kIsWeb || path == null) return true;
  try {
    final head = await File(path).openRead(0, 4).fold<List<int>>([], (a, b) => a..addAll(b));
    if (head.length < 4) return true;
    final zip = head[0] == 0x50 && head[1] == 0x4b;
    final pdf = head[0] == 0x25 && head[1] == 0x50 && head[2] == 0x44 && head[3] == 0x46;
    return !zip && !pdf;
  } catch (_) {
    return true;
  }
}

/// Detects actual file extension from magic bytes when picker returns an
/// extensionless or content-ID name like `image:21`.
Future<String> _inferExtFromHeader(String path) async {
  try {
    final head = await File(path).openRead(0, 12).fold<List<int>>([], (a, b) => a..addAll(b));
    if (head.length >= 3 && head[0] == 0xFF && head[1] == 0xD8 && head[2] == 0xFF) return '.jpg';
    if (head.length >= 4 && head[0] == 0x89 && head[1] == 0x50 && head[2] == 0x4E && head[3] == 0x47) return '.png';
    if (head.length >= 3 && head[0] == 0x47 && head[1] == 0x49 && head[2] == 0x46) return '.gif';
    if (head.length >= 12 &&
        head[0] == 0x52 && head[1] == 0x49 && head[2] == 0x46 && head[3] == 0x46 &&
        head[8] == 0x57 && head[9] == 0x45 && head[10] == 0x42 && head[11] == 0x50) {
      return '.webp';
    }
    if (head.length >= 4 && head[0] == 0x25 && head[1] == 0x50 && head[2] == 0x44 && head[3] == 0x46) return '.pdf';
  } catch (_) {}
  return '';
}

/// Copies a picked file out of the picker's temporary cache so it is still
/// there after the app restarts, normalizing extensionless / `image:N` names.
Future<MediaFile> keepMediaFile(MediaFile f) async {
  final path = f.path;
  if (kIsWeb || path == null) return f;
  try {
    var safeName = f.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (!safeName.contains('.')) {
      final inferred = await _inferExtFromHeader(path);
      if (inferred.isNotEmpty) safeName = '$safeName$inferred';
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/media/${newSyncUuid()}');
    await dir.create(recursive: true);
    final copy = await File(path).copy('${dir.path}/$safeName');
    return MediaFile(safeName, copy.path, f.size);
  } catch (_) {
    return f;
  }
}

Future<List<MediaFile>> pickMediaFiles({FileType type = FileType.any}) async {
  final r = await FilePicker.pickFiles(type: type);
  final out = <MediaFile>[];
  for (final f in r) {
    int size = 0;
    try {
      size = await f.xFile.length();
    } catch (_) {}
    out.add(MediaFile(f.name, f.path, size));
  }
  return out;
}

/// A route back to the record a file is attached to. Closures are evaluated
/// live so renamed records show their new name.
class MediaLink {
  final String key; // unique per record, e.g. 'sc:ID'
  final String section; // Training | S&C | Health | Sport
  final String Function() label;
  final List<String> Function() collections; // names for automatic collections
  final Widget Function(BuildContext) open;
  const MediaLink({
    required this.key,
    required this.section,
    required this.label,
    required this.collections,
    required this.open,
  });
}

class MediaItem {
  final String id;
  final String name;
  final String? path;
  String? remoteUrl;
  bool uploadFailed = false;
  final int size;
  final MediaType type;
  String title;
  String description;
  DateTime mediaDate; // when the media belongs to — editable
  final DateTime uploadedAt; // when it was added to Ulvenik
  bool favourite;
  final Set<String> collectionIds;
  final List<MediaLink> links;
  MediaItem({
    required this.id,
    required this.name,
    required this.path,
    this.remoteUrl,
    required this.size,
    required this.type,
    required this.mediaDate,
    required this.uploadedAt,
    this.title = '',
    this.description = '',
    this.favourite = false,
    Set<String>? collectionIds,
    List<MediaLink>? links,
  })  : collectionIds = collectionIds ?? {},
        links = links ?? [];

  String get displayTitle {
    final t = title.trim();
    if (t.isNotEmpty) return t;
    final looksInternal = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F-]{16,}|^scaled_|^image_picker_|^CAP\d+',
    ).hasMatch(name.trim());
    if (!looksInternal && name.trim().isNotEmpty) return name.trim();
    return switch (type) {
      MediaType.video => 'Video',
      MediaType.document => 'Document',
      MediaType.photo => 'Photo',
    };
  }
}

class MediaCollection {
  final String id;
  String name;
  MediaCollection(this.id, this.name);
}

class MediaStore extends ChangeNotifier {
  MediaStore._();
  static final MediaStore instance = MediaStore._();

  /// Forgets what is in memory, for a change of account.
  void reset() {
    _items.clear();
    _collections.clear();
    notifyListeners();
  }

  final Map<String, List<MediaItem>> _items = {};
  final Map<String, List<MediaCollection>> _collections = {};
  String newId() => newSyncUuid();

  List<MediaItem> items(String dog) => List.of(_items[dog] ?? const []);
  List<MediaItem> allItems() => [for (final l in _items.values) ...l];

  /// Size of everything added to the Media Library, e.g. "12.4 MB".
  String get usedLabel {
    final bytes = _items.values.expand((l) => l).fold<int>(0, (t, i) => t + i.size);
    if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(2)} GB';
    if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).round()} KB';
  }

  MediaItem? item(String dog, String id) {
    for (final i in _items[dog] ?? const <MediaItem>[]) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// Adds files. A file already in this dog's library (same path and name) is
  /// reused, so a retry or a second link never makes a second copy.
  List<MediaItem> addFiles(
    String dog,
    List<MediaFile> files, {
    String title = '',
    String description = '',
    DateTime? mediaDate,
    Set<String> collectionIds = const {},
    List<MediaLink> links = const [],
  }) {
    final list = _items.putIfAbsent(dog, () => []);
    final out = <MediaItem>[];
    for (final f in files) {
      var existing = list.where((i) => i.name == f.name && i.path == f.path && i.size == f.size).firstOrNull;
      existing ??= MediaItem(
        id: newId(),
        name: f.name,
        path: f.path,
        size: f.size,
        type: mediaTypeFor(f.name),
        mediaDate: mediaDate ?? DateTime.now(),
        uploadedAt: DateTime.now(),
        title: files.length == 1 ? title : '',
        description: description,
      );
      if (!list.contains(existing)) {
        list.add(existing);
        unawaited(_uploadToBackend(dog, existing));
      }
      existing.collectionIds.addAll(collectionIds);
      for (final l in links) {
        if (!existing.links.any((x) => x.key == l.key)) existing.links.add(l);
      }
      out.add(existing);
    }
    notifyListeners();
    return out;
  }

  /// Files attached inside a record appear here automatically, still tied to
  /// that record.
  void attach(String dog, List<MediaFile> files, MediaLink link, {DateTime? mediaDate}) {
    if (files.isEmpty) return;
    addFiles(dog, files, mediaDate: mediaDate, links: [link]);
  }

  /// Removes the link to a record (e.g. when the record is deleted). The file
  /// itself stays in the library.
  void unlinkRecord(String dog, String key) {
    for (final i in _items[dog] ?? const <MediaItem>[]) {
      i.links.removeWhere((l) => l.key == key);
    }
    notifyListeners();
  }

  void unlink(MediaItem i, String key) {
    i.links.removeWhere((l) => l.key == key);
    notifyListeners();
  }

  void link(MediaItem i, MediaLink l) {
    if (!i.links.any((x) => x.key == l.key)) i.links.add(l);
    notifyListeners();
  }

  void toggleFavourite(MediaItem i) {
    i.favourite = !i.favourite;
    notifyListeners();
  }

  void update(MediaItem i, {String? title, String? description, DateTime? mediaDate}) {
    if (title != null) i.title = title;
    if (description != null) i.description = description;
    if (mediaDate != null) i.mediaDate = mediaDate;
    notifyListeners();
  }

  void delete(String dog, Iterable<String> ids) {
    final set = ids.toSet();
    _items[dog]?.removeWhere((i) => set.contains(i.id));
    if (AuthSessionStore.instance.isAuthenticated) {
      for (final id in set) {
        unawaited(
          UlvenikApiClient.instance.delete('/media/$id').catchError((_) => null),
        );
      }
    }
    notifyListeners();
  }

  // ── Collections ─────────────────────────────────────────────────────────
  List<MediaCollection> collections(String dog) => List.of(_collections[dog] ?? const []);

  MediaCollection createCollection(String dog, String name) {
    final c = MediaCollection(newId(), name.trim());
    _collections.putIfAbsent(dog, () => []).add(c);
    notifyListeners();
    return c;
  }

  void renameCollection(MediaCollection c, String name) {
    c.name = name.trim();
    notifyListeners();
  }

  /// Deleting a collection only removes the grouping; the files stay.
  void deleteCollection(String dog, String id) {
    _collections[dog]?.removeWhere((c) => c.id == id);
    for (final i in _items[dog] ?? const <MediaItem>[]) {
      i.collectionIds.remove(id);
    }
    notifyListeners();
  }

  void addToCollection(Iterable<MediaItem> items, String collectionId) {
    for (final i in items) {
      i.collectionIds.add(collectionId);
    }
    notifyListeners();
  }

  void removeFromCollection(MediaItem i, String collectionId) {
    i.collectionIds.remove(collectionId);
    notifyListeners();
  }

  /// Automatic collections from linked records: named after the linked
  /// skills, exercises, activities, sports or the record itself. Empty ones
  /// don't exist. Names are read live, so a rename shows straight away.
  Map<String, List<MediaItem>> autoCollections(String dog) {
    final out = <String, List<MediaItem>>{};
    for (final i in _items[dog] ?? const <MediaItem>[]) {
      final names = <String>{};
      for (final l in i.links) {
        final n = l.collections().where((e) => e.trim().isNotEmpty).toList();
        names.addAll(n.isEmpty ? [l.label()] : n);
      }
      for (final n in names) {
        if (n.trim().isEmpty) continue;
        out.putIfAbsent(n, () => []).add(i);
      }
    }
    return out;
  }

  // ── Persistence ─────────────────────────────────────────────────────────
  /// Rebuilds a record link from its saved key (set at app start).
  static MediaLink? Function(String dog, String key)? linkResolver;
  bool _loading = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_loading) _save();
  }

  Future<({String mediaId, String? signedUrl})?> uploadLocalFile({
    required String filePath,
    String? id,
    String? dogId,
    String? title,
    String? description,
    DateTime? mediaDate,
  }) async {
    if (!AuthSessionStore.instance.isAuthenticated) return null;
    if (filePath.isEmpty) return null;
    final file = File(filePath);
    if (!await file.exists()) return null;

    try {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      var fileName = filePath.split(RegExp(r'[/\\]')).last;
      if (fileName.isEmpty) fileName = 'photo.jpg';
      final detectedMime = _mimeTypeForFileName(fileName);
      final mime = _sniffMimeFromBytes(
        bytes,
        detectedMime == 'text/plain' && title?.endsWith('Cover') == true
            ? 'image/jpeg'
            : detectedMime,
      );
      if (mime == 'image/jpeg' && fileName.toLowerCase().endsWith('.png')) {
        fileName = fileName.replaceFirst(RegExp(r'\.png$', caseSensitive: false), '.jpg');
      }

      final init = await UlvenikApiClient.instance.post(
        '/media/uploads/initiate',
        body: {
          if (id != null && isValidUuid(id)) 'id': id,
          'dogId': ?dogId,
          'originalFileName': fileName,
          'mimeType': mime,
          'fileSizeBytes': bytes.length,
          if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          if (mediaDate != null) 'mediaDate': mediaDate.toIso8601String(),
        },
      );
      if (init is! Map) return null;
      final remoteId = init['media_id']?.toString();
      if (remoteId == null || remoteId.isEmpty) return null;

      // Upload through the shared API proxy (/media/:id/content) so Mobile only
      // ever needs connectivity to the API server (port 3000), not port 9000.
      final token = AuthSessionStore.instance.accessToken;
      if (token == null || token.isEmpty) return null;
      final putRes = await http.put(
        Uri.parse('${UlvenikApiClient.instance.baseUrl}/media/$remoteId/content'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': mime,
        },
        body: bytes,
      );
      if (putRes.statusCode < 200 || putRes.statusCode >= 300) return null;

      final signedUrl = await fetchSignedMediaUrl(remoteId);
      return (mediaId: remoteId, signedUrl: signedUrl);
    } catch (_) {
      return null;
    }
  }

  Future<String?> fetchSignedMediaUrl(String mediaId) async {
    if (!AuthSessionStore.instance.isAuthenticated || !isValidUuid(mediaId)) {
      return null;
    }
    try {
      final detail = await UlvenikApiClient.instance.get('/media/$mediaId');
      if (detail is Map) {
        final raw = detail['signed_url'] ?? detail['thumbnail_url'];
        if (raw != null && raw.toString().isNotEmpty) {
          return raw.toString();
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _uploadToBackend(String dogName, MediaItem item) async {
    final filePath = item.path;
    if (filePath == null || filePath.isEmpty) return;
    final uploaded = await uploadLocalFile(
      filePath: filePath,
      id: item.id,
      dogId: DogsStore.instance.dogIdForName(dogName),
      title: item.title,
      description: item.description,
      mediaDate: item.mediaDate,
    );
    if (uploaded != null && uploaded.signedUrl != null) {
      item.remoteUrl = uploaded.signedUrl;
      item.uploadFailed = false;
      notifyListeners();
    } else if (uploaded == null && AuthSessionStore.instance.isAuthenticated) {
      item.uploadFailed = true;
      notifyListeners();
    }
  }

  Future<void> retryUpload(String dog, MediaItem item) {
    item.uploadFailed = false;
    notifyListeners();
    return _uploadToBackend(dog, item);
  }

  /// Refreshes cloud media metadata and signed URLs across all dogs.
  Future<void> syncAllDogsFromBackend() async {
    for (final dog in List.of(DogsStore.instance.all)) {
      await syncFromBackend(dog.name);
    }
  }

  /// Pulls cloud media items (photos/videos/documents uploaded from Web or other devices)
  /// into this dog's local MediaStore with signed backend URLs.
  Future<void> syncFromBackend(String dogName) async {
    if (!AuthSessionStore.instance.isAuthenticated) return;
    final dogId = DogsStore.instance.dogIdForName(dogName);
    try {
      final res = await UlvenikApiClient.instance.get(
        '/media',
        query: {
          'dogId': ?dogId,
          'limit': '100',
        },
      );
      if (res is! Map || res['items'] is! List) return;
      final rawItems = res['items'] as List;

      final list = _items.putIfAbsent(dogName, () => []);
      final remoteIds = <String>{};
      var changed = false;
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final id = raw['id']?.toString();
        if (id == null || id.isEmpty) continue;
        final status = (raw['upload_status'] ?? raw['uploadStatus'] ?? '').toString().toUpperCase();
        if (status == 'FAILED' || status == 'INITIATED') continue;
        remoteIds.add(id);

        final existing = list.where((x) => x.id == id).firstOrNull;
        String? signedUrl = (raw['signed_url'] ?? raw['thumbnail_url'])?.toString();
        if (signedUrl == null || signedUrl.isEmpty) {
          try {
            final detail = await UlvenikApiClient.instance.get('/media/$id');
            if (detail is Map && detail['signed_url'] != null) {
              signedUrl = detail['signed_url'].toString();
            }
          } catch (_) {
            signedUrl = existing?.remoteUrl;
          }
        }

        if (existing != null) {
          if (signedUrl != null && signedUrl.isNotEmpty && existing.remoteUrl != signedUrl) {
            existing.remoteUrl = signedUrl;
            changed = true;
          }
          continue;
        }

        final fileName = (raw['original_file_name'] ?? raw['originalFileName'] ?? 'media').toString();
        final fileTypeRaw = (raw['file_type'] ?? raw['fileType'] ?? '').toString().toUpperCase();
        final type = fileTypeRaw == 'VIDEO'
            ? MediaType.video
            : fileTypeRaw == 'PHOTO'
                ? MediaType.photo
                : mediaTypeFor(fileName);
        final mediaDate = DateTime.tryParse((raw['media_date'] ?? raw['mediaDate'] ?? '').toString()) ?? DateTime.now();
        final createdAt = DateTime.tryParse((raw['created_at'] ?? raw['createdAt'] ?? '').toString()) ?? mediaDate;

        list.add(MediaItem(
          id: id,
          name: fileName,
          path: null,
          remoteUrl: signedUrl,
          size: (raw['file_size_bytes'] ?? raw['fileSizeBytes'] as num?)?.toInt() ?? 0,
          type: type,
          mediaDate: mediaDate,
          uploadedAt: createdAt,
          title: (raw['title'] ?? '').toString(),
          description: (raw['description'] ?? '').toString(),
          favourite: raw['is_favourite'] == true || raw['isFavourite'] == true,
        ));
        changed = true;
      }
      final beforeCount = list.length;
      list.removeWhere((item) => item.path == null && !remoteIds.contains(item.id));
      if (list.length != beforeCount) changed = true;
      if (changed) notifyListeners();
    } catch (_) {
      // Offline-safe
    }
  }

  void _save() => Persist.write('store.media', {
        'items': {
          for (final e in _items.entries)
            e.key: [
              for (final i in e.value)
                {
                  'id': i.id, 'name': i.name, 'path': i.path, 'remoteUrl': i.remoteUrl, 'size': i.size, 'type': i.type.name,
                  'title': i.title, 'description': i.description, 'mediaDate': i.mediaDate.toIso8601String(),
                  'uploadedAt': i.uploadedAt.toIso8601String(), 'favourite': i.favourite, 'uploadFailed': i.uploadFailed,
                  'collections': i.collectionIds.toList(), 'links': [for (final l in i.links) l.key],
                }
            ]
        },
        'collections': {for (final e in _collections.entries) e.key: [for (final c in e.value) {'id': c.id, 'name': c.name}]},
      });

  Future<void> load() async {
    final j = await Persist.read('store.media');
    if (j is! Map) return;
    _loading = true;
    try {
      _collections
        ..clear()
        ..addAll({
          for (final e in ((j['collections'] as Map?) ?? {}).entries)
            e.key as String: [for (final c in (e.value as List).cast<Map>()) MediaCollection(c['id'], c['name'])]
        });
      _items
        ..clear()
        ..addAll({
          for (final e in ((j['items'] as Map?) ?? {}).entries)
            e.key as String: [
              for (final m in (e.value as List).cast<Map>())
                MediaItem(
                  id: m['id'], name: m['name'], path: m['path'], remoteUrl: m['remoteUrl'], size: m['size'] ?? 0,
                  type: MediaType.values.firstWhere((t) => t.name == m['type'], orElse: () => MediaType.document),
                  mediaDate: DateTime.parse(m['mediaDate']), uploadedAt: DateTime.parse(m['uploadedAt']),
                  title: m['title'] ?? '', description: m['description'] ?? '', favourite: m['favourite'] ?? false,
                  collectionIds: {for (final c in (m['collections'] as List? ?? [])) '$c'},
                  links: [
                    for (final k in (m['links'] as List? ?? []))
                      ?linkResolver?.call(e.key as String, '$k'),
                  ],
                )..uploadFailed = m['uploadFailed'] == true
            ]
        });
    } catch (_) {
    } finally {
      _loading = false;
      super.notifyListeners();
    }
  }

}
