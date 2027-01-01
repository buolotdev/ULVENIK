import 'dart:convert';
import '../data/skill_library.dart';
import '../data/app_settings.dart';
import '../services/plan.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../data/dogs_store.dart';
import '../data/persist.dart';
import '../l10n/app_strings.dart';
import '../services/sync_engine.dart';
import '../services/sync_helpers.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import 'add_dog_screen.dart';
import 'training_session_screen.dart';
import 'dog_profile_screen.dart';
import 'goals_list_screen.dart' show DogPickerSheet;

// ─── Computed Training Session Models & Store ────────────────────────────────

enum SessionStatus { draft, completed }

/// Normalizes a skill or exercise name so distinct counts are case-insensitive,
/// whitespace-insensitive, and work identically for built-in and custom entries.
String normalizeTrainingKey(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

class RecordedExerciseEntry {
  final String id;
  final String name;
  final int repetitions;
  final String? notes;
  final bool isCustom;

  const RecordedExerciseEntry({
    required this.id,
    required this.name,
    this.repetitions = 1,
    this.notes,
    this.isCustom = false,
  }) : assert(repetitions >= 1);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'repetitions': repetitions, 'notes': notes, 'isCustom': isCustom};
  factory RecordedExerciseEntry.fromJson(Map m) => RecordedExerciseEntry(
        id: m['id'],
        name: m['name'],
        repetitions: m['repetitions'] ?? 1,
        notes: m['notes'],
        isCustom: m['isCustom'] ?? false,
      );

  RecordedExerciseEntry copyWith({
    String? id,
    String? name,
    int? repetitions,
    String? notes,
    bool? isCustom,
  }) {
    return RecordedExerciseEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      repetitions: repetitions ?? this.repetitions,
      notes: notes ?? this.notes,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

class RecordedSkillEntry {
  final String id;
  final String skillName;
  final List<RecordedExerciseEntry> exercises;
  final bool isCustom;

  const RecordedSkillEntry({
    required this.id,
    required this.skillName,
    this.exercises = const [],
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'skillName': skillName, 'exercises': [for (final e in exercises) e.toJson()], 'isCustom': isCustom};
  factory RecordedSkillEntry.fromJson(Map m) => RecordedSkillEntry(
        id: m['id'],
        skillName: m['skillName'],
        exercises: [for (final e in (m['exercises'] as List? ?? [])) RecordedExerciseEntry.fromJson(e as Map)],
        isCustom: m['isCustom'] ?? false,
      );

  /// Number of distinct exercises recorded under this skill.
  /// Repeating an exercise increases [RecordedExerciseEntry.repetitions]
  /// rather than inflating [distinctExerciseCount].
  int get distinctExerciseCount {
    final seen = <String>{};
    for (final ex in exercises) {
      final key = normalizeTrainingKey(ex.name);
      if (key.isNotEmpty) {
        seen.add(key);
      }
    }
    return seen.length;
  }

  /// Total repetitions logged across exercises under this skill (tracked separately).
  int get totalRepetitions =>
      exercises.fold<int>(0, (sum, ex) => sum + ex.repetitions);

  RecordedSkillEntry copyWith({
    String? id,
    String? skillName,
    List<RecordedExerciseEntry>? exercises,
    bool? isCustom,
  }) {
    return RecordedSkillEntry(
      id: id ?? this.id,
      skillName: skillName ?? this.skillName,
      exercises: exercises ?? this.exercises,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

class SkillCatalogEntry {
  final String skillName;
  final List<String> exercises;
  final bool isCustom;

  /// Backend record id of the skill (null for legacy local-only entries).
  final String? id;

  /// Owning dog UUID when scoped to a specific dog.
  final String? dogId;

  /// Exercise name -> backend record id.
  final Map<String, String> exerciseIds;

  const SkillCatalogEntry({
    required this.skillName,
    this.exercises = const [],
    this.isCustom = false,
    this.id,
    this.dogId,
    this.exerciseIds = const {},
  });

  Map<String, dynamic> toJson() => {
        'skillName': skillName,
        'exercises': exercises,
        'isCustom': isCustom,
        'id': id,
        'dogId': dogId,
        'exerciseIds': exerciseIds,
      };
  factory SkillCatalogEntry.fromJson(Map m) => SkillCatalogEntry(
        skillName: m['skillName'],
        exercises: [for (final e in (m['exercises'] as List? ?? [])) '$e'],
        isCustom: m['isCustom'] ?? false,
        id: m['id'] as String?,
        dogId: m['dogId'] as String?,
        exerciseIds: {
          for (final e in ((m['exerciseIds'] as Map?) ?? {}).entries) '${e.key}': '${e.value}',
        },
      );

  SkillCatalogEntry copyWith({
    String? skillName,
    List<String>? exercises,
    bool? isCustom,
    String? id,
    String? dogId,
    Map<String, String>? exerciseIds,
  }) {
    return SkillCatalogEntry(
      skillName: skillName ?? this.skillName,
      exercises: exercises ?? this.exercises,
      isCustom: isCustom ?? this.isCustom,
      id: id ?? this.id,
      dogId: dogId ?? this.dogId,
      exerciseIds: exerciseIds ?? this.exerciseIds,
    );
  }
}

class TrainingSession {
  final String id;
  final String dogName;
  final String dogInitial;
  final String dogCategory; // 'My Dogs' or 'Client Dogs'
  final String title;
  final String dateLabel;
  final DateTime date;
  final TimeOfDay startTime;
  final TimeOfDay? finishTime;
  final int? recordedDurationMinutes;
  final int? recordedDurationSeconds;
  final int? targetDurationMinutes;
  final String plan;
  final SessionStatus status;
  final List<RecordedSkillEntry> recordedSkills;
  final String location;
  final String purpose;
  /// Real weather captured for the session; empty when none was recorded.
  final String weather;
  /// Live timer and last-save stamps (kept on this device).
  final DateTime? startedAt;
  final DateTime? pausedAt;
  final int pausedSeconds;
  final DateTime? savedAt;
  final String notes;
  final List<String> equipment;
  final List<String> rewards;
  final List<String> sessionTags;
  final int? photoCount;
  final int? videoCount;
  final String? thumbnailUrl;
  final Color dogColor;
  final int recordVersion;

  bool get isSportSession =>
      purpose.trim().toLowerCase() == 'sport' ||
      sessionTags.any((t) => t.trim().toLowerCase() == 'sport');

  const TrainingSession({
    required this.id,
    required this.dogName,
    required this.dogInitial,
    this.dogCategory = 'My Dogs',
    required this.title,
    required this.dateLabel,
    required this.date,
    this.startTime = const TimeOfDay(hour: 9, minute: 0),
    this.finishTime,
    this.recordedDurationMinutes,
    this.recordedDurationSeconds,
    this.targetDurationMinutes,
    this.plan = '',
    required this.status,
    this.recordedSkills = const [],
    this.location = '',
    this.purpose = '',
    this.weather = '',
    this.startedAt,
    this.pausedAt,
    this.pausedSeconds = 0,
    this.savedAt,
    this.notes = '',
    this.equipment = const [],
    this.rewards = const [],
    this.sessionTags = const [],
    this.photoCount,
    this.videoCount,
    this.thumbnailUrl,
    required this.dogColor,
    this.recordVersion = 1,
  });

  static Map<String, int>? _tod(TimeOfDay? t) => t == null ? null : {'h': t.hour, 'm': t.minute};
  static TimeOfDay? _todFrom(Map? m) => m == null ? null : TimeOfDay(hour: m['h'], minute: m['m']);

  Map<String, dynamic> toJson() => {
        'id': id,
        'dogName': dogName,
        'dogInitial': dogInitial,
        'dogCategory': dogCategory,
        'title': title,
        'dateLabel': dateLabel,
        'date': date.toIso8601String(),
        'startTime': _tod(startTime),
        'finishTime': _tod(finishTime),
        'recordedDurationMinutes': recordedDurationMinutes,
        'recordedDurationSeconds': recordedDurationSeconds,
        'targetDurationMinutes': targetDurationMinutes,
        'plan': plan,
        'status': status.name,
        'recordedSkills': [for (final s in recordedSkills) s.toJson()],
        'location': location,
        'purpose': purpose,
        'weather': weather,
        'startedAt': startedAt?.toIso8601String(),
        'pausedAt': pausedAt?.toIso8601String(),
        'pausedSeconds': pausedSeconds,
        'savedAt': savedAt?.toIso8601String(),
        'notes': notes,
        'equipment': equipment,
        'rewards': rewards,
        'sessionTags': sessionTags,
        'photoCount': photoCount,
        'videoCount': videoCount,
        'thumbnailUrl': thumbnailUrl,
        'dogColor': dogColor.toARGB32(),
        'recordVersion': recordVersion,
      };

  factory TrainingSession.fromJson(Map m) => TrainingSession(
        id: m['id'],
        dogName: m['dogName'],
        dogInitial: m['dogInitial'],
        dogCategory: m['dogCategory'] ?? 'My Dogs',
        title: m['title'],
        dateLabel: m['dateLabel'],
        date: DateTime.parse(m['date']),
        startTime: _todFrom(m['startTime'] as Map?) ?? const TimeOfDay(hour: 9, minute: 0),
        finishTime: _todFrom(m['finishTime'] as Map?),
        recordedDurationMinutes: m['recordedDurationMinutes'],
        recordedDurationSeconds: m['recordedDurationSeconds'],
        targetDurationMinutes: m['targetDurationMinutes'],
        plan: m['plan'] ?? '',
        status: SessionStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => SessionStatus.draft),
        recordedSkills: [for (final s in (m['recordedSkills'] as List? ?? [])) RecordedSkillEntry.fromJson(s as Map)],
        location: m['location'] ?? '',
        purpose: m['purpose'] ?? '',
        weather: m['weather'] ?? '',
        startedAt: DateTime.tryParse(m['startedAt'] ?? ''),
        pausedAt: DateTime.tryParse(m['pausedAt'] ?? ''),
        pausedSeconds: m['pausedSeconds'] ?? 0,
        savedAt: DateTime.tryParse(m['savedAt'] ?? ''),
        notes: m['notes'] ?? '',
        equipment: [for (final e in (m['equipment'] as List? ?? [])) '$e'],
        rewards: [for (final r in (m['rewards'] as List? ?? [])) '$r'],
        sessionTags: [for (final t in (m['sessionTags'] as List? ?? [])) '$t'],
        photoCount: m['photoCount'],
        videoCount: m['videoCount'],
        thumbnailUrl: m['thumbnailUrl'],
        dogColor: Color(m['dogColor'] ?? 0xFF7A8F7A),
        recordVersion: (m['recordVersion'] as num?)?.toInt() ?? 1,
      );

  int? get durationSecondsTotal {
    if (recordedDurationSeconds != null && recordedDurationSeconds! > 0) {
      return recordedDurationSeconds;
    }
    final mins = durationMinutes;
    return mins != null ? mins * 60 : null;
  }

  /// Duration in minutes recorded by the user (either entered directly or
  /// derived from start and finish times).
  int? get durationMinutes {
    if (recordedDurationSeconds != null && recordedDurationSeconds! > 0) {
      return (recordedDurationSeconds! / 60).round().clamp(1, 100000);
    }
    if (recordedDurationMinutes != null && recordedDurationMinutes! > 0) {
      return recordedDurationMinutes;
    }
    if (finishTime != null) {
      var diff = (finishTime!.hour * 60 + finishTime!.minute) -
          (startTime.hour * 60 + startTime.minute);
      if (diff < 0) diff += 24 * 60;
      if (diff > 0) return diff;
    }
    return null;
  }

  /// Formatted session duration reflecting exact active seconds or minutes.
  String? get duration {
    final totalSec = recordedDurationSeconds;
    if (totalSec != null && totalSec > 0) {
      final h = totalSec ~/ 3600;
      final m = (totalSec % 3600) ~/ 60;
      final s = totalSec % 60;
      if (h > 0) {
        return s > 0 ? '${h}h ${m}m ${s}s' : (m > 0 ? '${h}h ${m}m' : '${h}h');
      }
      if (m > 0) {
        return s > 0 ? '${m}m ${s}s' : '$m min';
      }
      return '${s}s';
    }
    final mins = durationMinutes;
    if (mins == null) return null;
    if (mins <= 60) return '$mins min';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  /// Automatically calculated count of distinct skills recorded in this session.
  /// Each distinct skill is counted once even if multiple exercises are recorded under it.
  int get skillCount {
    final seen = <String>{};
    for (final skill in recordedSkills) {
      final key = normalizeTrainingKey(skill.skillName);
      if (key.isNotEmpty) {
        seen.add(key);
      }
    }
    return seen.length;
  }

  /// Automatically calculated count of distinct exercises recorded in this session.
  /// Repeating an exercise multiple times during a session updates its separate
  /// repetition count and never increases [exerciseCount].
  int get exerciseCount {
    final seen = <String>{};
    for (final skill in recordedSkills) {
      if (normalizeTrainingKey(skill.skillName).isEmpty) continue;
      for (final ex in skill.exercises) {
        final exKey = normalizeTrainingKey(ex.name);
        if (exKey.isNotEmpty) {
          seen.add(exKey);
        }
      }
    }
    return seen.length;
  }

  /// Total exercise repetitions recorded separately across the session.
  int get totalRepetitions =>
      recordedSkills.fold<int>(0, (sum, s) => sum + s.totalRepetitions);

  String get formattedSkillCount =>
      '$skillCount ${skillCount == 1 ? 'Skill' : 'Skills'}';

  String get formattedExerciseCount =>
      '$exerciseCount ${exerciseCount == 1 ? 'Exercise' : 'Exercises'}';

  /// Skill tags displayed underneath each session card — derived directly from
  /// the distinct skills actually recorded in the session.
  List<String> get skillTags {
    final seen = <String>{};
    final result = <String>[];
    for (final skill in recordedSkills) {
      final trimmed = skill.skillName.trim();
      if (trimmed.isEmpty) continue;
      if (seen.add(normalizeTrainingKey(trimmed))) {
        result.add(trimmed);
      }
    }
    return List.unmodifiable(result);
  }

  String get summaryStatsLine {
    final parts = <String>[
      ?duration,
      if (recordedSkills.isNotEmpty) formattedSkillCount,
      if (recordedSkills.isNotEmpty) formattedExerciseCount,
    ];
    return parts.join(' · ');
  }

  TrainingSession copyWith({
    String? id,
    String? dogName,
    String? dogInitial,
    String? dogCategory,
    String? title,
    String? dateLabel,
    DateTime? date,
    TimeOfDay? startTime,
    TimeOfDay? finishTime,
    bool clearFinishTime = false,
    int? recordedDurationMinutes,
    int? recordedDurationSeconds,
    bool clearRecordedDuration = false,
    int? targetDurationMinutes,
    String? plan,
    SessionStatus? status,
    List<RecordedSkillEntry>? recordedSkills,
    String? location,
    String? purpose,
    String? weather,
    DateTime? startedAt,
    DateTime? pausedAt,
    bool clearPausedAt = false,
    int? pausedSeconds,
    DateTime? savedAt,
    String? notes,
    List<String>? equipment,
    List<String>? rewards,
    List<String>? sessionTags,
    int? photoCount,
    int? videoCount,
    String? thumbnailUrl,
    Color? dogColor,
  }) {
    return TrainingSession(
      id: id ?? this.id,
      dogName: dogName ?? this.dogName,
      dogInitial: dogInitial ?? this.dogInitial,
      dogCategory: dogCategory ?? this.dogCategory,
      title: title ?? this.title,
      dateLabel: dateLabel ?? this.dateLabel,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      finishTime: clearFinishTime ? null : (finishTime ?? this.finishTime),
      recordedDurationMinutes: clearRecordedDuration
          ? null
          : (recordedDurationMinutes ?? this.recordedDurationMinutes),
      recordedDurationSeconds: clearRecordedDuration
          ? null
          : (recordedDurationSeconds ?? this.recordedDurationSeconds),
      targetDurationMinutes: targetDurationMinutes ?? this.targetDurationMinutes,
      plan: plan ?? this.plan,
      status: status ?? this.status,
      recordedSkills: recordedSkills ?? this.recordedSkills,
      location: location ?? this.location,
      purpose: purpose ?? this.purpose,
      weather: weather ?? this.weather,
      startedAt: startedAt ?? this.startedAt,
      pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
      pausedSeconds: pausedSeconds ?? this.pausedSeconds,
      savedAt: savedAt ?? this.savedAt,
      notes: notes ?? this.notes,
      equipment: equipment ?? this.equipment,
      rewards: rewards ?? this.rewards,
      sessionTags: sessionTags ?? this.sessionTags,
      photoCount: photoCount ?? this.photoCount,
      videoCount: videoCount ?? this.videoCount,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      dogColor: dogColor ?? this.dogColor,
    );
  }
}

// ─── Reactive Store ──────────────────────────────────────────────────────────

class TrainingSessionStore {
  TrainingSessionStore._();

  static List<SkillCatalogEntry> _defaultCatalog() => const [
        SkillCatalogEntry(
          skillName: 'Emergency Down',
          exercises: [
            'Down on verbal cue',
            'Down at a distance',
            'Down in motion on whistle',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Distance Control',
          exercises: [
            'Maintaining the down while the handler moves away',
            'Sit-down-stand sequence at 4 metres',
            'Distance stand to down transition',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Focused Heelwork',
          exercises: [
            'Sustained eye contact in motion',
            'Left and right about-turns',
            'Halt to automatic sit',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Pace Transitions',
          exercises: [
            'Normal to fast pace transition',
            'Fast to slow pace with automatic sit',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Down Stay',
          exercises: [
            'Down on cue with calm settle',
            'Duration down with handler at 5 metres',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Distraction Control',
          exercises: [
            'Maintaining down stay with passing distraction',
            'Disengagement on handler cue',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Retrieve',
          exercises: [
            'Clean dummy pick-up on flat',
            'Direct return to front position',
            'Dumbbell retrieve over hurdle',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Hold & Delivery',
          exercises: [
            'Calm hold until release cue',
            'Seated front delivery to hand',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Position Changes',
          exercises: [
            'Sit to down fold-back',
            'Down to stand without forward creep',
            'Stand to sit tuck',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Recall',
          exercises: [
            'Whistle recall at 30m',
            'Recall past distraction',
            'Long-line recall on whistle',
            'Front finish to heel',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Heelwork',
          exercises: [
            'Left-hand turns',
            'Halt to automatic sit',
            'Figure of eight',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Stay',
          exercises: [
            'Two-minute sit stay',
            'Out-of-sight down stay',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Impulse Control',
          exercises: [
            'Wait at start line',
            'Leave distraction on recall path',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Tracking',
          exercises: [
            'Cold start track',
            'Article indication',
          ],
        ),
        SkillCatalogEntry(
          skillName: 'Protection',
          exercises: [
            'Blind search',
            'Hold and bark',
            'Grip development on sleeve',
            'Clean out on command',
          ],
        ),
      ];

  static List<TrainingSession> _defaultSessions() => [
        // ── Slide 2 Demonstration Records (genuine underlying skills & exercises) ──
        TrainingSession(
          id: 's_cooper_1',
          dogName: 'Cooper',
          dogInitial: 'C',
          dogCategory: 'My Dogs',
          title: 'Emergency Down Training',
          dateLabel: '15 Sep · 08:15',
          date: DateTime(2026, 9, 15),
          startTime: const TimeOfDay(hour: 8, minute: 15),
          finishTime: const TimeOfDay(hour: 8, minute: 23),
          recordedDurationMinutes: 8,
          status: SessionStatus.completed,
          location: 'Meadow Training Field',
          purpose: 'Skill Building',
          notes:
              'Immediate response on verbal down cue. Gradually increased handler distance while keeping calm stillness before release.',
          equipment: const ['Long Line (10m)'],
          rewards: const ['High-Value Food', 'Praise'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_cooper_1',
              skillName: 'Emergency Down',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_cooper_1',
                  name: 'Down on verbal cue',
                  repetitions: 4,
                ),
                RecordedExerciseEntry(
                  id: 'ex_cooper_2',
                  name: 'Down at a distance',
                  repetitions: 3,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_cooper_2',
              skillName: 'Distance Control',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_cooper_3',
                  name: 'Maintaining the down while the handler moves away',
                  repetitions: 3,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
        TrainingSession(
          id: 's_jax_1',
          dogName: 'Jax',
          dogInitial: 'J',
          dogCategory: 'My Dogs',
          title: 'Focused Heelwork',
          dateLabel: '14 Sep · 17:10',
          date: DateTime(2026, 9, 14),
          startTime: const TimeOfDay(hour: 17, minute: 10),
          finishTime: const TimeOfDay(hour: 17, minute: 19),
          recordedDurationMinutes: 9,
          status: SessionStatus.completed,
          location: 'Club Training Pitch',
          purpose: 'Trial Prep',
          notes:
              'Clean shoulder alignment on about-turns and crisp transitions between fast and slow pace.',
          equipment: const ['Flat Collar', 'Ball on Rope'],
          rewards: const ['Tug Toy'],
          photoCount: 2,
          videoCount: 1,
          thumbnailUrl:
              'assets/images/photo_viewer_1.jpg',
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_jax_1',
              skillName: 'Focused Heelwork',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_jax_1',
                  name: 'Sustained eye contact in motion',
                  repetitions: 4,
                ),
                RecordedExerciseEntry(
                  id: 'ex_jax_2',
                  name: 'Left and right about-turns',
                  repetitions: 5,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_jax_2',
              skillName: 'Pace Transitions',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_jax_3',
                  name: 'Normal to fast pace transition',
                  repetitions: 3,
                ),
                RecordedExerciseEntry(
                  id: 'ex_jax_4',
                  name: 'Fast to slow pace with automatic sit',
                  repetitions: 3,
                ),
              ],
            ),
          ],
          dogColor: AppColors.infoAlpineBlue,
        ),
        TrainingSession(
          id: 's_lady_1',
          dogName: 'Lady',
          dogInitial: 'L',
          dogCategory: 'My Dogs',
          title: 'Down Stay Training',
          dateLabel: '14 Sep · 10:00',
          date: DateTime(2026, 9, 14),
          startTime: const TimeOfDay(hour: 10, minute: 0),
          finishTime: const TimeOfDay(hour: 10, minute: 7),
          recordedDurationMinutes: 7,
          status: SessionStatus.completed,
          location: 'Home Garden',
          purpose: 'Skill Building',
          notes:
              'Settled hips quickly on cue and held position steadily when a jogger passed outside the boundary.',
          equipment: const ['Boundary Mat'],
          rewards: const ['High-Value Food'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_lady_1',
              skillName: 'Down Stay',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_lady_1',
                  name: 'Down on cue with calm settle',
                  repetitions: 4,
                ),
                RecordedExerciseEntry(
                  id: 'ex_lady_2',
                  name: 'Duration down with handler at 5 metres',
                  repetitions: 2,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_lady_2',
              skillName: 'Distraction Control',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_lady_3',
                  name: 'Maintaining down stay with passing distraction',
                  repetitions: 3,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
        TrainingSession(
          id: 's_lady_2',
          dogName: 'Lady',
          dogInitial: 'L',
          dogCategory: 'My Dogs',
          title: 'Retrieve Training',
          dateLabel: '13 Sep · 15:30',
          date: DateTime(2026, 9, 13),
          startTime: const TimeOfDay(hour: 15, minute: 30),
          finishTime: const TimeOfDay(hour: 15, minute: 36),
          recordedDurationMinutes: 6,
          status: SessionStatus.completed,
          location: 'Riverside Paddock',
          purpose: 'Skill Building',
          notes:
              'Enthusiastic outrun and clean pick-up without mouthing the canvas dummy.',
          equipment: const ['Canvas Dummy (500g)'],
          rewards: const ['High-Value Food', 'Praise'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_lady_3',
              skillName: 'Retrieve',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_lady_4',
                  name: 'Clean dummy pick-up on flat',
                  repetitions: 4,
                ),
                RecordedExerciseEntry(
                  id: 'ex_lady_5',
                  name: 'Direct return to front position',
                  repetitions: 4,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_lady_4',
              skillName: 'Hold & Delivery',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_lady_6',
                  name: 'Calm hold until release cue',
                  repetitions: 5,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
        TrainingSession(
          id: 's_jax_2',
          dogName: 'Jax',
          dogInitial: 'J',
          dogCategory: 'My Dogs',
          title: 'Position Changes',
          dateLabel: '12 Sep · 18:00',
          date: DateTime(2026, 9, 12),
          startTime: const TimeOfDay(hour: 18, minute: 0),
          finishTime: const TimeOfDay(hour: 18, minute: 8),
          recordedDurationMinutes: 8,
          status: SessionStatus.completed,
          location: 'Club Training Pitch',
          purpose: 'Trial Prep',
          notes:
              'Rear feet stayed anchored on fold-back downs and clean stand transitions at 4 metres.',
          equipment: const ['Position Box Marker'],
          rewards: const ['Ball', 'High-Value Food'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_jax_3',
              skillName: 'Position Changes',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_jax_5',
                  name: 'Sit to down fold-back',
                  repetitions: 5,
                ),
                RecordedExerciseEntry(
                  id: 'ex_jax_6',
                  name: 'Down to stand without forward creep',
                  repetitions: 4,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_jax_4',
              skillName: 'Distance Control',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_jax_7',
                  name: 'Sit-down-stand sequence at 4 metres',
                  repetitions: 3,
                ),
              ],
            ),
          ],
          dogColor: AppColors.infoAlpineBlue,
        ),

        // ── Additional Workspace Records (Draft + Client Dogs) ──
        TrainingSession(
          id: 's1',
          dogName: 'Rex',
          dogInitial: 'R',
          dogCategory: 'My Dogs',
          title: 'Tracking Session: Woodland Trail',
          dateLabel: 'Today · Incomplete',
          date: DateTime(2026, 9, 15),
          startTime: const TimeOfDay(hour: 7, minute: 30),
          status: SessionStatus.draft,
          location: 'Nordic Woods Field',
          purpose: 'Trial Prep',
          notes:
              'Rex settled nicely at the scent pad and indicated the first leather article cleanly.',
          equipment: const ['Tracking Harness', 'Long Line (10m)'],
          rewards: const ['High-Value Food'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_rex_draft_1',
              skillName: 'Tracking',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_rex_draft_1',
                  name: 'Cold start track',
                  repetitions: 1,
                ),
                RecordedExerciseEntry(
                  id: 'ex_rex_draft_2',
                  name: 'Article indication',
                  repetitions: 2,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
        TrainingSession(
          id: 's2',
          dogName: 'Murphy',
          dogInitial: 'M',
          dogCategory: 'Client Dogs',
          title: 'Morning Obedience Block',
          dateLabel: '11 Sep · 07:30',
          date: DateTime(2026, 9, 11),
          startTime: const TimeOfDay(hour: 7, minute: 30),
          finishTime: const TimeOfDay(hour: 8, minute: 15),
          recordedDurationMinutes: 45,
          status: SessionStatus.completed,
          location: 'Chelmsford Training Ground',
          purpose: 'Skill Building',
          notes:
              'Balanced morning obedience block covering whistle recall, left-hand heel turns, and steady stays.',
          equipment: const ['Long Line (10m)', 'Clicker'],
          rewards: const ['High-Value Food', 'Tug Toy'],
          photoCount: 4,
          videoCount: 1,
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_murphy_1',
              skillName: 'Recall',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_murphy_1',
                  name: 'Whistle recall at 30m',
                  repetitions: 4,
                ),
                RecordedExerciseEntry(
                  id: 'ex_murphy_2',
                  name: 'Recall past distraction',
                  repetitions: 3,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_murphy_2',
              skillName: 'Heelwork',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_murphy_3',
                  name: 'Left-hand turns',
                  repetitions: 5,
                ),
                RecordedExerciseEntry(
                  id: 'ex_murphy_4',
                  name: 'Halt to automatic sit',
                  repetitions: 4,
                ),
              ],
            ),
            RecordedSkillEntry(
              id: 'sk_murphy_3',
              skillName: 'Stay',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_murphy_5',
                  name: 'Two-minute sit stay',
                  repetitions: 2,
                ),
                RecordedExerciseEntry(
                  id: 'ex_murphy_6',
                  name: 'Out-of-sight down stay',
                  repetitions: 1,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
        TrainingSession(
          id: 's5',
          dogName: 'Rex',
          dogInitial: 'R',
          dogCategory: 'My Dogs',
          title: 'Protection Work: Sleeve Drive',
          dateLabel: '10 Sep · 17:00',
          date: DateTime(2026, 9, 10),
          startTime: const TimeOfDay(hour: 17, minute: 0),
          finishTime: const TimeOfDay(hour: 18, minute: 0),
          recordedDurationMinutes: 60,
          status: SessionStatus.completed,
          location: 'Västervik Brukshundklubb',
          purpose: 'Club Night',
          notes:
              'Strong commitment through blind search and clean release on command.',
          equipment: const ['Bite Sleeve', 'Harness'],
          rewards: const ['Tug Toy'],
          sessionTags: const ['#ClubNight', '#IGP3_Prep'],
          recordedSkills: const [
            RecordedSkillEntry(
              id: 'sk_rex_1',
              skillName: 'Protection',
              exercises: [
                RecordedExerciseEntry(
                  id: 'ex_rex_1',
                  name: 'Blind search',
                  repetitions: 2,
                ),
                RecordedExerciseEntry(
                  id: 'ex_rex_2',
                  name: 'Hold and bark',
                  repetitions: 3,
                ),
                RecordedExerciseEntry(
                  id: 'ex_rex_3',
                  name: 'Grip development on sleeve',
                  repetitions: 3,
                ),
                RecordedExerciseEntry(
                  id: 'ex_rex_4',
                  name: 'Clean out on command',
                  repetitions: 4,
                ),
              ],
            ),
          ],
          dogColor: AppColors.secondarySage,
        ),
      ];

  static final ValueNotifier<List<TrainingSession>> sessionsNotifier =
      ValueNotifier<List<TrainingSession>>(const <TrainingSession>[]);

  static final ValueNotifier<List<SkillCatalogEntry>> skillCatalogNotifier =
      ValueNotifier<List<SkillCatalogEntry>>(const <SkillCatalogEntry>[]);

  static bool _loading = false;

  /// Restores saved sessions and the custom-skill catalog from the device.
  /// If nothing was saved yet (fresh install), the illustrative defaults
  /// already loaded into the notifiers above are left in place.
  /// Forgets what is in memory, for a change of account.
  static void reset() {
    sessionsNotifier.value = [];
    skillCatalogNotifier.value = [];
  }

  static Future<void> load() async {
    _loading = true;
    try {
      final sj = await Persist.read('store.trainingSessions');
      if (sj is List && sj.isNotEmpty) {
        sessionsNotifier.value = [for (final m in sj.cast<Map>()) TrainingSession.fromJson(m)];
      }
      await SkillLibrary.load();
      final cj = await Persist.read('store.skillCatalog');
      if (cj is List && cj.isNotEmpty) {
        // Drop the old illustrative starter catalog; keep only real records
        // (synced from the account or created by the user).
        skillCatalogNotifier.value = [
          for (final m in cj.cast<Map>())
            if (m['id'] != null || m['isCustom'] == true) SkillCatalogEntry.fromJson(m),
        ];
      }
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  static void _saveSessions() {
    if (_loading) return;
    Persist.write('store.trainingSessions', [for (final s in sessionsNotifier.value) s.toJson()]);
  }

  static void saveCatalog() => _saveCatalog();

  static void _saveCatalog() {
    if (_loading) return;
    Persist.write('store.skillCatalog', [for (final e in skillCatalogNotifier.value) e.toJson()]);
  }

  static TrainingSession? findById(String id) {
    for (final s in sessionsNotifier.value) {
      if (s.id == id) return s;
    }
    return null;
  }

  static void upsertSession(TrainingSession session) {
    final current = List<TrainingSession>.from(sessionsNotifier.value);
    final idx = current.indexWhere((s) => s.id == session.id);
    final existed = idx >= 0;
    if (existed) {
      current[idx] = session;
    } else {
      current.insert(0, session);
    }
    sessionsNotifier.value = current;
    _saveSessions();

    final dogId = DogsStore.instance.dogIdForName(session.dogName);
    if (isValidUuid(session.id) && dogId != null) {
      final dt = DateTime(
        session.date.year,
        session.date.month,
        session.date.day,
        session.startTime.hour,
        session.startTime.minute,
      );
      SyncEngine.instance.enqueueMutation(
        entityType: 'session',
        recordId: session.id,
        actionType: existed ? 'UPDATE' : 'CREATE',
        baseVersion: existed ? session.recordVersion : 0,
        payload: {
          'dogId': dogId,
          'sessionType': 'TRAINING',
          'name': session.title,
          'sessionDate': dt.toUtc().toIso8601String(),
          'durationMinutes': session.durationMinutes,
          'location': session.location,
          'weather': session.weather,
          'notes': session.notes,
          'isDraft': session.status == SessionStatus.draft,
          'structuredEntries': [
            for (final sk in session.recordedSkills) sk.toJson(),
          ],
        },
      );
    }
  }

  /// Renames a skill in the saved library and in every session that has it.
  static void renameSkill(String from, String to) {
    final key = normalizeTrainingKey(from);
    skillCatalogNotifier.value = [
      for (final e in skillCatalogNotifier.value)
        if (normalizeTrainingKey(e.skillName) == key) _renamedSkill(e, to) else e,
    ];
    _saveCatalog();
    _rewriteSessions((s) => s.copyWith(recordedSkills: [
          for (final k in s.recordedSkills)
            normalizeTrainingKey(k.skillName) == key
                ? RecordedSkillEntry(
                    id: k.id,
                    skillName: to,
                    exercises: k.exercises,
                    isCustom: k.isCustom)
                : k,
        ]));
  }

  static SkillCatalogEntry _renamedSkill(SkillCatalogEntry e, String to) {
    if (e.id != null) {
      _pushSkillExercise(e.id!, 'SKILL', to, null,
          dogId: e.dogId, actionType: 'UPDATE', baseVersion: SkillLibrary.takeVersion(e.id!));
    }
    return e.copyWith(skillName: to);
  }

  static void renameExercise(String skillName, String from, String to) {
    final skill = normalizeTrainingKey(skillName);
    final key = normalizeTrainingKey(from);
    skillCatalogNotifier.value = [
      for (final e in skillCatalogNotifier.value)
        if (normalizeTrainingKey(e.skillName) == skill && e.exercises.contains(from))
          _renamedExercise(e, from, to)
        else
          e,
    ];
    _saveCatalog();
    _rewriteSessions((s) => s.copyWith(recordedSkills: [
          for (final k in s.recordedSkills)
            normalizeTrainingKey(k.skillName) != skill
                ? k
                : RecordedSkillEntry(
                    id: k.id,
                    skillName: k.skillName,
                    isCustom: k.isCustom,
                    exercises: [
                      for (final x in k.exercises)
                        normalizeTrainingKey(x.name) != key
                            ? x
                            : RecordedExerciseEntry(
                                id: x.id,
                                name: to,
                                repetitions: x.repetitions,
                                notes: x.notes,
                                isCustom: x.isCustom),
                    ]),
        ]));
  }

  static SkillCatalogEntry _renamedExercise(
      SkillCatalogEntry e, String from, String to) {
    final id = e.exerciseIds[from];
    if (id != null) {
      _pushSkillExercise(id, 'EXERCISE', to, e.id,
          dogId: e.dogId, actionType: 'UPDATE', baseVersion: SkillLibrary.takeVersion(id));
    }
    return e.copyWith(exercises: [
      for (final x in e.exercises) x == from ? to : x,
    ], exerciseIds: {
      for (final x in e.exerciseIds.entries) x.key == from ? to : x.key: x.value,
    });
  }

  /// Keeps recorded sessions in step when a saved reward or equipment is renamed.
  static void renameItem(
      {required bool reward, required String from, required String to}) {
    List<String> swap(List<String> l) => [for (final x in l) x == from ? to : x];
    _rewriteSessions((s) => reward
        ? s.copyWith(rewards: swap(s.rewards))
        : s.copyWith(equipment: swap(s.equipment)));
  }

  static void _rewriteSessions(TrainingSession Function(TrainingSession) change) {
    for (final s in List<TrainingSession>.from(sessionsNotifier.value)) {
      final next = change(s);
      if (jsonEncode(next.toJson()) != jsonEncode(s.toJson())) upsertSession(next);
    }
  }

  static void deleteSession(String sessionId) {
    final existing = findById(sessionId);
    sessionsNotifier.value = sessionsNotifier.value
        .where((s) => s.id != sessionId)
        .toList(growable: false);
    _saveSessions();
    if (existing != null && isValidUuid(sessionId)) {
      SyncEngine.instance.enqueueMutation(
        entityType: 'session',
        recordId: sessionId,
        actionType: 'DELETE',
        baseVersion: existing.recordVersion,
      );
    }
  }

  static void applyCloudDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    if (change['is_deleted'] == true) {
      sessionsNotifier.value = sessionsNotifier.value
          .where((s) => s.id != recordId)
          .toList(growable: false);
      _saveSessions();
      return;
    }
    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null || '${rec['sessionType'] ?? ''}'.toUpperCase() != 'TRAINING') {
      return;
    }
    final dogName = DogsStore.instance.dogNameForId(rec['dogId'] as String?);
    final version = (change['record_version'] as num?)?.toInt() ?? 1;
    final dt = parseSyncDate(rec['sessionDate']) ?? DateTime.now();
    final isDraft = (rec['isDraft'] as bool?) ?? false;
    final rawEntries = rec['structuredEntries'];
    final skills = [
      for (final s in (rawEntries is List ? rawEntries : const []).whereType<Map>())
        RecordedSkillEntry.fromJson(s),
    ];
    final start = TimeOfDay(hour: dt.hour, minute: dt.minute);
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = start.hour.toString().padLeft(2, '0');
    final mm = start.minute.toString().padLeft(2, '0');
    final label = isDraft
        ? '${dt.day} ${months[dt.month - 1]} · Incomplete'
        : '${dt.day} ${months[dt.month - 1]} · $hh:$mm';
    final existing = sessionsNotifier.value.where((s) => s.id == recordId).firstOrNull;
    final item = TrainingSession(
      id: recordId,
      dogName: dogName,
      dogInitial: dogName.isNotEmpty ? dogName[0].toUpperCase() : 'D',
      title: (rec['name'] as String?) ?? 'Training Session',
      dateLabel: label,
      date: DateTime(dt.year, dt.month, dt.day),
      startTime: start,
      recordedDurationMinutes: (rec['durationMinutes'] as num?)?.toInt(),
      status: isDraft ? SessionStatus.draft : SessionStatus.completed,
      recordedSkills: skills,
      finishTime: existing?.finishTime,
      purpose: (rec['purpose'] as String?) ?? existing?.purpose ?? '',
      equipment: existing?.equipment ?? const [],
      rewards: existing?.rewards ?? const [],
      sessionTags: existing?.sessionTags ?? const [],
      dogCategory: existing?.dogCategory ?? 'My Dogs',
      photoCount: existing?.photoCount,
      videoCount: existing?.videoCount,
      thumbnailUrl: existing?.thumbnailUrl,
      location: (rec['location'] as String?) ?? existing?.location ?? '',
      weather: (rec['weather'] as String?) ?? existing?.weather ?? '',
      startedAt: existing?.startedAt,
      pausedAt: existing?.pausedAt,
      pausedSeconds: existing?.pausedSeconds ?? 0,
      savedAt: existing?.savedAt,
      notes: (rec['notes'] as String?) ?? '',
      dogColor: AppColors.secondarySage,
      recordVersion: version,
    );
    final current = List<TrainingSession>.from(sessionsNotifier.value);
    final idx = current.indexWhere((s) => s.id == recordId);
    if (idx >= 0) {
      current[idx] = item;
    } else {
      current.insert(0, item);
    }
    sessionsNotifier.value = current;
    _saveSessions();
  }

  /// Returns skills scoped to [dogName] (matching its backend dogId, or all
  /// entries if the dog has no UUID or running an unbacked test harness).
  static List<SkillCatalogEntry> catalogForDog(String? dogName, {bool includeArchived = false}) {
    final dogId = (dogName == null || dogName.trim().isEmpty)
        ? null
        : DogsStore.instance.dogIdForName(dogName);
    return [
      for (final e in skillCatalogNotifier.value)
        if ((dogId == null || e.dogId == null || e.dogId == dogId) &&
            (includeArchived || !SkillLibrary.info(e.id ?? 'name:${normalizeTrainingKey(e.skillName)}').archived))
          e,
    ];
  }

  /// Registers a user-created custom skill in the shared catalog so it can be
  /// selected in future sessions and calculated identically to starter skills.
  static SkillCatalogEntry registerCustomSkill(
    String rawSkillName, {
    String? dogName,
  }) {
    final trimmed = rawSkillName.trim();
    final key = normalizeTrainingKey(trimmed);
    final dogId = (dogName == null || dogName.trim().isEmpty)
        ? null
        : DogsStore.instance.dogIdForName(dogName);
    final current = List<SkillCatalogEntry>.from(skillCatalogNotifier.value);
    final existingIdx = current.indexWhere(
      (e) =>
          normalizeTrainingKey(e.skillName) == key &&
          (dogId == null || e.dogId == null || e.dogId == dogId),
    );
    if (existingIdx >= 0) {
      final found = current[existingIdx];
      SkillLibrary.update(found.id ?? 'name:$key', archived: false);
      return found;
    }
    final created = SkillCatalogEntry(
      skillName: trimmed,
      exercises: const [],
      isCustom: true,
      id: newSyncUuid(),
      dogId: dogId,
    );
    current.add(created);
    skillCatalogNotifier.value = current;
    _saveCatalog();
    _pushSkillExercise(created.id!, 'SKILL', trimmed, null, dogId: dogId);
    SkillLibrary.created(created.id!);
    return created;
  }

  static void _pushSkillExercise(
    String id,
    String kind,
    String name,
    String? skillId, {
    String? dogId,
    String actionType = 'CREATE',
    int baseVersion = 0,
  }) {
    if (!isValidUuid(id)) return;
    SyncEngine.instance.enqueueMutation(
      entityType: 'skill_exercise',
      recordId: id,
      actionType: actionType,
      baseVersion: baseVersion,
      payload: {
        if (dogId != null && isValidUuid(dogId)) 'dogId': dogId,
        'kind': kind,
        'name': name,
        if (skillId != null && isValidUuid(skillId)) 'skillId': skillId,
      },
    );
  }

  /// Applies a cloud `skill_exercise` record (core skill or exercise) created
  /// on any device (e.g. the web app) into the shared skill catalog.
  static void applySkillExerciseDelta(Map<String, dynamic> change) {
    final recordId = change['record_id'] as String?;
    if (recordId == null) return;
    final current = List<SkillCatalogEntry>.from(skillCatalogNotifier.value);

    if (change['is_deleted'] == true) {
      for (var i = 0; i < current.length; i++) {
        final e = current[i];
        if (e.id == recordId) {
          current.removeAt(i);
          skillCatalogNotifier.value = current;
          _saveCatalog();
          return;
        }
        final exName = e.exerciseIds.entries.where((x) => x.value == recordId).firstOrNull?.key;
        if (exName != null) {
          current[i] = e.copyWith(
            exercises: [for (final x in e.exercises) if (x != exName) x],
            exerciseIds: {
              for (final x in e.exerciseIds.entries) if (x.key != exName) x.key: x.value,
            },
          );
          skillCatalogNotifier.value = current;
          _saveCatalog();
          return;
        }
      }
      return;
    }

    final rec = change['record'] as Map<String, dynamic>?;
    if (rec == null) return;
    SkillLibrary.applyRemote(recordId, rec, version: (change['record_version'] as num?)?.toInt());
    final name = ((rec['name'] as String?) ?? '').trim();
    if (name.isEmpty) return;
    final isExercise = '${rec['kind'] ?? 'SKILL'}'.toUpperCase() == 'EXERCISE';
    final skillId = rec['skillId'] as String?;
    final dogId = rec['dogId'] as String?;

    if (!isExercise) {
      final idx = current.indexWhere((e) => e.id == recordId);
      if (idx >= 0) {
        current[idx] = current[idx].copyWith(skillName: name, dogId: dogId);
      } else {
        final byName = current.indexWhere(
          (e) =>
              e.id == null &&
              normalizeTrainingKey(e.skillName) == normalizeTrainingKey(name) &&
              (dogId == null || e.dogId == null || e.dogId == dogId),
        );
        if (byName >= 0) {
          current[byName] = current[byName].copyWith(id: recordId, dogId: dogId, isCustom: true);
        } else {
          current.add(SkillCatalogEntry(skillName: name, isCustom: true, id: recordId, dogId: dogId));
        }
      }
      // If an unlinked exercise was pulled earlier for this dog's sole skill,
      // attach it if General Exercises exists for that dog and only 1 real skill exists.
      if (dogId != null) {
        final dogSkills = [
          for (final s in current)
            if (s.dogId == dogId && s.id != null) s,
        ];
        final genIdx = current.indexWhere(
          (e) => e.id == null && e.skillName == 'General Exercises' && e.dogId == dogId,
        );
        if (dogSkills.length == 1 && genIdx >= 0) {
          final targetIdx = current.indexWhere((e) => e.id == dogSkills.first.id);
          final gen = current[genIdx];
          if (targetIdx >= 0 && targetIdx != genIdx) {
            final t = current[targetIdx];
            current[targetIdx] = t.copyWith(
              exercises: {...t.exercises, ...gen.exercises}.toList(),
              exerciseIds: {...t.exerciseIds, ...gen.exerciseIds},
            );
            current.removeAt(genIdx);
          }
        }
      }
    } else {
      // Remove this exercise from any entry it currently sits under.
      for (var i = 0; i < current.length; i++) {
        final e = current[i];
        final oldName = e.exerciseIds.entries.where((x) => x.value == recordId).firstOrNull?.key;
        if (oldName != null) {
          current[i] = e.copyWith(
            exercises: [for (final x in e.exercises) if (x != oldName) x],
            exerciseIds: {
              for (final x in e.exerciseIds.entries) if (x.key != oldName) x.key: x.value,
            },
          );
        }
      }
      var target = skillId == null ? -1 : current.indexWhere((e) => e.id == skillId);
      if (target < 0 && dogId != null) {
        // Fallback when server lacks skillId and the dog has exactly one skill.
        final dogSkillIndices = [
          for (var i = 0; i < current.length; i++)
            if (current[i].dogId == dogId && current[i].id != null) i,
        ];
        if (dogSkillIndices.length == 1) {
          target = dogSkillIndices.first;
        }
      }
      if (target < 0) {
        const general = 'General Exercises';
        target = current.indexWhere(
          (e) => e.skillName == general && e.id == null && e.dogId == dogId,
        );
        if (target < 0) {
          current.add(SkillCatalogEntry(skillName: general, isCustom: true, dogId: dogId));
          target = current.length - 1;
        }
      }
      final entry = current[target];
      current[target] = entry.copyWith(
        exercises: [...entry.exercises.where((x) => x != name), name],
        exerciseIds: {...entry.exerciseIds, name: recordId},
      );
    }
    // Drop any empty neutral group.
    current.removeWhere(
      (e) => e.id == null && e.skillName == 'General Exercises' && e.exercises.isEmpty,
    );
    skillCatalogNotifier.value = current;
    _saveCatalog();
  }

  /// Registers a user-created custom exercise under [rawSkillName] (creating
  /// the skill entry if custom) without duplicating existing exercises.
  static void registerCustomExercise(
    String rawSkillName,
    String rawExerciseName, {
    String? dogName,
  }) {
    final skillTrimmed = rawSkillName.trim();
    final exTrimmed = rawExerciseName.trim();
    if (skillTrimmed.isEmpty || exTrimmed.isEmpty) return;

    final skillKey = normalizeTrainingKey(skillTrimmed);
    final exKey = normalizeTrainingKey(exTrimmed);
    final dogId = (dogName == null || dogName.trim().isEmpty)
        ? null
        : DogsStore.instance.dogIdForName(dogName);
    final current = List<SkillCatalogEntry>.from(skillCatalogNotifier.value);
    final idx = current.indexWhere(
      (e) =>
          normalizeTrainingKey(e.skillName) == skillKey &&
          (dogId == null || e.dogId == null || e.dogId == dogId),
    );
    if (idx >= 0) {
      final entry = current[idx];
      final alreadyExists = entry.exercises.any(
        (ex) => normalizeTrainingKey(ex) == exKey,
      );
      if (!alreadyExists) {
        final exId = newSyncUuid();
        current[idx] = entry.copyWith(
          exercises: [...entry.exercises, exTrimmed],
          exerciseIds: {...entry.exerciseIds, exTrimmed: exId},
        );
        skillCatalogNotifier.value = current;
        _saveCatalog();
        _pushSkillExercise(exId, 'EXERCISE', exTrimmed, entry.id, dogId: dogId ?? entry.dogId);
        SkillLibrary.created(exId);
      } else {
        SkillLibrary.update(SkillLibrary.exerciseKey(entry.skillName, exTrimmed, dogName), archived: false);
      }
    } else {
      final skillId = newSyncUuid();
      final exId = newSyncUuid();
      current.add(
        SkillCatalogEntry(
          skillName: skillTrimmed,
          exercises: [exTrimmed],
          isCustom: true,
          id: skillId,
          dogId: dogId,
          exerciseIds: {exTrimmed: exId},
        ),
      );
      skillCatalogNotifier.value = current;
      _saveCatalog();
      _pushSkillExercise(skillId, 'SKILL', skillTrimmed, null, dogId: dogId);
      _pushSkillExercise(exId, 'EXERCISE', exTrimmed, skillId, dogId: dogId);
      SkillLibrary.created(skillId);
      SkillLibrary.created(exId);
    }
  }

  static List<String> exercisesForSkill(String skillName, {String? dogName}) {
    final key = normalizeTrainingKey(skillName);
    for (final entry in catalogForDog(dogName)) {
      if (normalizeTrainingKey(entry.skillName) == key) {
        return SkillLibrary.exercises(entry.skillName, dogName);
      }
    }
    return const [];
  }

  static bool isCustomSkill(String skillName) {
    final key = normalizeTrainingKey(skillName);
    for (final entry in skillCatalogNotifier.value) {
      if (normalizeTrainingKey(entry.skillName) == key) {
        return entry.isCustom;
      }
    }
    return true;
  }

  static void resetForTesting() {
    SkillLibrary.reset();
    sessionsNotifier.value = _defaultSessions();
    skillCatalogNotifier.value = _defaultCatalog();
  }
}

// ─── Main screen ──────────────────────────────────────────────────────────────

class TrainingScreen extends StatefulWidget {
  final String? initialDogName;
  final String initialQuery;
  final bool excludeSport;
  const TrainingScreen({
    super.key,
    this.initialDogName,
    this.initialQuery = '',
    this.excludeSport = false,
  });

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

enum TrainingSubscriptionTier {
  coreOnly,
  coreAndSport,
  coreAndTrainer,
  complete,
}

enum _TrainingPeriod { lifetime, thisYear, last6Months, thisMonth, thisWeek, custom }

/// Training Sessions — bottom-nav Training (Bottom Nav Training handover).
///
/// Compact header with a faded, right-cropped Ulvenik mark; action stack
/// Record Session (green) → Strength & Conditioning → Continue Draft (only
/// when drafts exist); live search; All / My / Client Dogs; Date Range ·
/// Lifetime; Recent Sessions with Newest / Oldest First by recorded date.
/// No bell, Export, Activity Library or Rewards shortcuts (moved to More / the
/// dog's S&C tab).
class _TrainingScreenState extends State<TrainingScreen> {
  bool _hasData = true; // demo toggle: double-tap the title
  int _activeFilter = 0;
  bool _sortNewest = true;
  _TrainingPeriod _period = _TrainingPeriod.lifetime;
  late String? _dogFilterName = widget.initialDogName;

  // Subscription tier: Client Dogs only appear with access to client dogs.
  TrainingSubscriptionTier get _subscriptionTier => Plan.trainer
      ? TrainingSubscriptionTier.complete
      : TrainingSubscriptionTier.coreOnly;

  List<String> get _availableFilters => switch (_subscriptionTier) {
        TrainingSubscriptionTier.coreOnly || TrainingSubscriptionTier.coreAndSport => const ['All Dogs', 'My Dogs'],
        _ => const ['All Dogs', 'My Dogs', 'Client Dogs'],
      };

  String get _selectedFilter => _availableFilters[_activeFilter.clamp(0, _availableFilters.length - 1)];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
    });
    if (widget.initialQuery.isNotEmpty) _searchController.text = widget.initialQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Derived data ──────────────────────────────────────────────────────────
  DateTime _recordedAt(TrainingSession s) =>
      DateTime(s.date.year, s.date.month, s.date.day, s.startTime.hour, s.startTime.minute);

  String _periodLabel(_TrainingPeriod p) => switch (p) {
        _TrainingPeriod.lifetime => 'Lifetime',
        _TrainingPeriod.thisYear => 'This Year',
        _TrainingPeriod.last6Months => 'Last 6 Months',
        _TrainingPeriod.thisMonth => 'This Month',
        _TrainingPeriod.thisWeek => 'This Week',
        _TrainingPeriod.custom => 'Custom Date Range',
      };

  DateTimeRange? _customRange;

  String get _periodChipText {
    final r = _customRange;
    if (_period != _TrainingPeriod.custom || r == null) return _periodLabel(_period);
    String d(DateTime v) => '${v.day}/${v.month}/${v.year}';
    return '${d(r.start)} – ${d(r.end)}';
  }

  bool _inPeriod(DateTime d) {
    final now = DateTime.now();
    return switch (_period) {
      _TrainingPeriod.lifetime => true,
      _TrainingPeriod.thisYear => d.year == now.year,
      _TrainingPeriod.last6Months => !d.isBefore(DateTime(now.year, now.month - 6, now.day)),
      _TrainingPeriod.thisMonth => d.year == now.year && d.month == now.month,
      _TrainingPeriod.thisWeek => !d.isBefore(DateTime(now.year, now.month,
          now.day - (now.weekday - (AppSettings.instance.weekStart == 'Sunday' ? 7 : 1)) % 7)),
      _TrainingPeriod.custom => _customRange == null ||
          (!d.isBefore(_customRange!.start) &&
              d.isBefore(DateTime(_customRange!.end.year, _customRange!.end.month,
                  _customRange!.end.day + 1))),
    };
  }

  List<TrainingSession> _filteredSessionsFrom(List<TrainingSession> all) {
    final list = all.where((s) {
      if (s.status == SessionStatus.draft) return false; // drafts live under Continue Draft
      if (widget.excludeSport && s.isSportSession) return false;
      if (_dogFilterName != null && s.dogName != _dogFilterName) return false;
      if (_selectedFilter != 'All Dogs' && s.dogCategory != _selectedFilter) return false;
      if (!_inPeriod(_recordedAt(s))) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery;
        return s.title.toLowerCase().contains(q) ||
            s.dogName.toLowerCase().contains(q) ||
            s.skillTags.any((t) => t.toLowerCase().contains(q)) ||
            s.recordedSkills.any((sk) => sk.exercises.any((ex) => ex.name.toLowerCase().contains(q)));
      }
      return true;
    }).toList();
    list.sort((a, b) => _sortNewest ? _recordedAt(b).compareTo(_recordedAt(a)) : _recordedAt(a).compareTo(_recordedAt(b)));
    return list;
  }

  String _cardMeta(TrainingSession s) {
    final d = _recordedAt(s);
    final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return [s.dogName, '${d.day} ${AppStrings.monthShort(d.month, context)}', hm, ?s.duration].join(' · ');
  }

  // ── Actions ───────────────────────────────────────────────────────────────
  void _showNewSessionSheet() => openNewTrainingSession(context);

  Future<void> _openSandC() async {
    final picked = await showModalBottomSheet<DogInfo>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DogPickerSheet(
        selected: '',
        hasTrainerPack: _availableFilters.contains('Client Dogs'),
        onSelected: (dog) => Navigator.pop(ctx, dog),
      ),
    );
    if (picked == null || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DogProfileScreen(dogName: picked.name, initialTab: 'S&C'),
    ));
  }

  void _openDraft(TrainingSession draft) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(session: draft)));
  }

  Future<void> _continueDraft(List<TrainingSession> drafts) async {
    if (drafts.length == 1) {
      _openDraft(drafts.first);
      return;
    }
    final picked = await showModalBottomSheet<TrainingSession>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              Text(ctx.tr('Choose a Draft'),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              for (final d in drafts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: UlvenikIcon(UlvenikIcons.play, size: 22, color: AppColors.secondarySage),
                  title: UText(d.title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontWeight: FontWeight.w600)),
                  subtitle: UText('${d.dogName} · ${_cardMeta(d).split(' · ').skip(1).take(2).join(' · ')}',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                  trailing: UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey),
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _openDraft(picked);
  }

  void _openPeriodSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ctx.tr('Select Time Period'),
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (final p in _TrainingPeriod.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ctx.tr(_periodLabel(p)), style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15)),
                trailing: _period == p ? const Icon(Icons.check, color: Color(0xFF6FBF8E)) : null,
                onTap: () async {
                  Navigator.pop(ctx);
                  if (p != _TrainingPeriod.custom) {
                    setState(() => _period = p);
                    return;
                  }
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    initialDateRange: _customRange,
                    saveText: 'Apply',
                  );
                  if (range != null && mounted) {
                    setState(() {
                      _customRange = range;
                      _period = p;
                    });
                  }
                },
              ),
          ])),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<TrainingSession>>(
      valueListenable: TrainingSessionStore.sessionsNotifier,
      builder: (context, allSessions, _) {
        final completed = allSessions.where((s) => s.status != SessionStatus.draft).toList();
        final filtered = _filteredSessionsFrom(allSessions);
        final drafts = (_hasData
            ? allSessions
                .where((s) => s.status == SessionStatus.draft && (_dogFilterName == null || s.dogName == _dogFilterName))
                .toList()
            : <TrainingSession>[])
          ..sort((a, b) => _recordedAt(b).compareTo(_recordedAt(a)));

        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          backgroundColor: AppColors.backgroundObsidian,
          body: Stack(
            children: [
              // Large Ulvenik mountain watermark brand backdrop across top half of screen
              Positioned(
                top: 0,
                right: -40,
                width: 580,
                height: 290,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: isDark ? 0.28 : 0.20,
                    child: SvgPicture.asset(
                      'assets/images/logo_mountain_dark.svg',
                      fit: BoxFit.fitHeight,
                      alignment: Alignment.topRight,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [
                    _buildHeader(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _ActionRow(
                          label: 'Record Session',
                          icon: UlvenikIcons.recordSession,
                          primary: true,
                          onTap: _showNewSessionSheet,
                        ),
                        const SizedBox(height: 10),
                        _ActionRow(
                          label: 'Strength & Conditioning',
                          icon: UlvenikIcons.strengthConditioning,
                          onTap: _openSandC,
                        ),
                        if (drafts.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _ActionRow(
                            label: 'Continue Draft',
                            icon: UlvenikIcons.play,
                            onTap: () => _continueDraft(drafts),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildSearchBar(),
                        const SizedBox(height: 14),
                        _buildFilters(),
                        const SizedBox(height: 20),
                        if (_hasData && completed.isNotEmpty) ...[
                          _buildSessionListHeader(),
                          const SizedBox(height: 10),
                          _buildSessionList(filtered),
                        ] else
                          _buildEmptyState(),
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Row(children: [
        if (Navigator.of(context).canPop()) ...[
          IconButton(
            tooltip: context.tr('Back'),
            icon: Icon(Icons.arrow_back, color: AppColors.primaryTextOffWhite),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: GestureDetector(
            onDoubleTap: () => setState(() => _hasData = !_hasData),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(context.tr('Training Sessions'),
                  style: TextStyle(
                      color: AppColors.primaryTextOffWhite, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
              const SizedBox(height: 4),
              UText(_dogFilterName ?? (_selectedFilter == 'All Dogs' ? context.tr('Across all dogs') : context.tr(_selectedFilter)),
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 15)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _buildSearchBar() {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
        decoration: InputDecoration(
          hintText: context.tr('Search by title, dog, skill or exercise...'),
          hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14.5),
          filled: true,
          fillColor: AppColors.cardsCarbon,
          contentPadding: EdgeInsets.zero,
          prefixIcon: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: UlvenikIcon(UlvenikIcons.search, color: AppColors.secondaryTextStoneGrey, size: 20),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 48),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: context.tr('Clear search'),
                  icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                  onPressed: _searchController.clear,
                ),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.primaryForestGreen)),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final isLifetime = _period == _TrainingPeriod.lifetime;
    return Wrap(spacing: 8, runSpacing: 10, children: [
      if (_dogFilterName != null)
        InputChip(
          label: Text(context.tr('Dog: $_dogFilterName'), style: TextStyle(color: AppColors.onForestGreen, fontSize: 13)),
          backgroundColor: AppColors.primaryForestGreen,
          deleteIconColor: AppColors.onForestGreen,
          onDeleted: () => setState(() => _dogFilterName = null),
          side: BorderSide.none,
        ),
      for (var i = 0; Plan.trainer && i < _availableFilters.length; i++)
        _Pill(
          label: context.tr(_availableFilters[i]),
          selected: _dogFilterName == null && _activeFilter == i,
          onTap: () => setState(() {
            _activeFilter = i;
            _dogFilterName = null;
          }),
        ),
      InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _openPeriodSheet,
        child: Container(
          padding: EdgeInsets.only(left: 12, right: isLifetime ? 12 : 4, top: 6, bottom: 6),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isLifetime ? AppColors.cardBorder : AppColors.primaryForestGreen),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            UlvenikIcon(UlvenikIcons.calendar, size: 15, color: AppColors.secondaryTextStoneGrey),
            const SizedBox(width: 6),
            Flexible(
              child: Text(context.tr('Date Range · $_periodChipText'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13, fontWeight: FontWeight.w500)),
            ),
            if (!isLifetime)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _period = _TrainingPeriod.lifetime),
                child: Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 15, color: AppColors.secondaryTextStoneGrey),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }

  Widget _buildSessionListHeader() {
    return Row(children: [
      Expanded(
        child: Text(context.tr(_searchQuery.isEmpty ? 'Recent Sessions' : 'Search Results'),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 20, fontWeight: FontWeight.w600)),
      ),
      TextButton.icon(
        onPressed: () => setState(() => _sortNewest = !_sortNewest),
        icon: AnimatedRotation(
          turns: _sortNewest ? 0 : 0.5,
          duration: const Duration(milliseconds: 250),
          child: UlvenikIcon(UlvenikIcons.sort, size: 16, color: AppColors.secondaryTextStoneGrey),
        ),
        label: UText(_sortNewest ? context.tr('Newest First') : context.tr('Oldest First'),
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
      ),
    ]);
  }

  Widget _buildSessionList(List<TrainingSession> sessions) {
    if (sessions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          Text(context.tr('No sessions match your search or filters.'),
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() {
              _activeFilter = 0;
              _dogFilterName = null;
              _period = _TrainingPeriod.lifetime;
              _searchController.clear();
            }),
            child: Text(context.tr('Clear Filters'), style: TextStyle(color: AppColors.primaryTextOffWhite)),
          ),
        ]),
      );
    }
    return Column(children: [
      for (final s in sessions) ...[
        _SessionCard(
          title: s.title,
          meta: _cardMeta(s),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(session: s))),
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(children: [
        UlvenikIcon(UlvenikIcons.training, size: 36, color: AppColors.secondarySage),
        const SizedBox(height: 16),
        Text(context.tr('No sessions yet'),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(context.tr("Record your first session to start building your dog's training history."),
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.5)),
      ]),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final String label;
  final String icon;
  final bool primary;
  final VoidCallback onTap;
  const _ActionRow({required this.label, required this.icon, required this.onTap, this.primary = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary ? AppColors.primaryForestGreen : AppColors.cardBorder),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            UlvenikIcon(icon, size: 22, color: primary ? AppColors.onForestGreen : AppColors.accentMint),
            const SizedBox(width: 12),
            Flexible(
              child: Text(context.tr(label),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primary ? AppColors.onForestGreen : AppColors.primaryTextOffWhite,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                  )),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Pill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? AppColors.primaryForestGreen : AppColors.cardBorder),
          ),
          child: UText(label,
              style: TextStyle(
                color: selected ? AppColors.primaryTextOffWhite : AppColors.secondaryTextStoneGrey,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              )),
        ),
      );
}

/// Compact Training History card: title, dog · date · time · duration, chevron.
class _SessionCard extends StatelessWidget {
  final String title;
  final String meta;
  final VoidCallback onTap;
  const _SessionCard({required this.title, required this.meta, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.cardBorder)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(title,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  UText(meta, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                ]),
              ),
              UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey),
            ]),
          ),
        ),
      );
}

// ─── Shared New Training Session entry point ─────────────────────────────────

const List<String> _shortMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Default title when the user leaves Session Name blank (Training Tab v39):
/// "Training Session · 7 Nov 2026".
String defaultTrainingSessionTitle(DateTime d) =>
    'Training Session · ${d.day} ${_shortMonths[d.month - 1]} ${d.year}';

/// Opens the one shared New Training Session workflow used by the main
/// Training tab, the dog profile, skill pages and exercise pages.
///
/// When [dogName] is supplied that dog is preselected and the dog picker is
/// skipped; otherwise the user chooses the dog first.
Future<void> openNewTrainingSession(
  BuildContext context, {
  String? dogName,
  String dogCategory = 'My Dogs',
  String? skill,
  String? exercise,
}) async {
  if (dogName == null || dogName.isEmpty) {
    final selected = await showModalBottomSheet<TrainingSession>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _NewSessionSheet(),
    );
    if (selected == null || !context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TrainingSessionScreen(
          session: selected,
          isNewSession: true,
        ),
      ),
    );
    return;
  }
  final now = DateTime.now();
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TrainingSessionScreen(
        session: TrainingSession(
          id: newSyncUuid(),
          dogName: dogName,
          dogInitial: dogName[0].toUpperCase(),
          dogCategory: dogCategory,
          title: defaultTrainingSessionTitle(now),
          dateLabel: 'Today · Draft',
          date: now,
          startTime: TimeOfDay.now(),
          status: SessionStatus.draft,
          recordedSkills: [
            if (skill != null)
              RecordedSkillEntry(
                id: newSyncUuid(),
                skillName: skill,
                isCustom: true,
                exercises: [
                  if (exercise != null)
                    RecordedExerciseEntry(id: newSyncUuid(), name: exercise, isCustom: true),
                ],
              ),
          ],
          notes: '',
          dogColor: AppColors.secondarySage,
        ),
        isNewSession: true,
      ),
    ),
  );
}

// ─── New Session bottom sheet ─────────────────────────────────────────────────

class _NewSessionSheet extends StatefulWidget {
  @override
  State<_NewSessionSheet> createState() => _NewSessionSheetState();
}

class _NewSessionSheetState extends State<_NewSessionSheet> {
  Map<String, dynamic>? _selectedDog;

  List<Map<String, dynamic>> get _dogs {
    final live = DogsStore.instance.all;
    if (live.isEmpty) return const [];
    return [
      for (final d in live.reversed)
        {
          'name': d.name,
          'initial': d.name.isNotEmpty ? d.name[0].toUpperCase() : 'D',
          'breed': d.breed,
          'category': d.isClient ? 'Client Dogs' : 'My Dogs',
          'color': d.isClient ? AppColors.infoAlpineBlue : AppColors.secondarySage,
        },
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: AppColors.cardBorder),
          ),
          padding: EdgeInsets.only(
            top: 12,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 32,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                UText(
                  'New Training Session',
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                UText(
                  'Select the dog for this session',
                  style: TextStyle(
                      color: AppColors.secondaryTextStoneGrey, fontSize: 14),
                ),
                const SizedBox(height: 20),
                // Dog list
                if (_dogs.isEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundObsidian,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          'No dogs added yet',
                          style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        UText(
                          'Add a dog profile first so this session can be linked to your dog.',
                          style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AddDogScreen(),
                                ),
                              );
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: UText('Add Dog'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.accentMint,
                              side: BorderSide(color: AppColors.accentMint),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else
                ..._dogs.map((dog) {
                  final isSelected =
                      _selectedDog != null && _selectedDog!['name'] == dog['name'];
                  return GestureDetector(
                    onTap: () => setState(() => _selectedDog = dog),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryForestGreen
                                .withValues(alpha: 0.15)
                            : AppColors.backgroundObsidian,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryForestGreen
                              : AppColors.cardBorder,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (dog['color'] as Color)
                                  .withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: UText(
                                dog['initial'] as String,
                                style: TextStyle(
                                  color: dog['color'] as Color,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UText(
                                dog['name'] as String,
                                style: TextStyle(
                                  color: AppColors.primaryTextOffWhite,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              UText(
                                dog['breed'] as String,
                                style: TextStyle(
                                  color: AppColors.secondaryTextStoneGrey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          if (isSelected)
                            UlvenikIcon(UlvenikIcons.completed,
                                color: AppColors.primaryForestGreen, size: 20),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                // CTA
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _selectedDog == null
                        ? null
                        : () {
                            final dog = _selectedDog!;
                            final now = DateTime.now();
                            final start = TimeOfDay.now();
                            final newSession = TrainingSession(
                              id: newSyncUuid(),
                              dogName: dog['name'] as String,
                              dogInitial: dog['initial'] as String,
                              dogCategory: dog['category'] as String,
                              title: defaultTrainingSessionTitle(now),
                              dateLabel: 'Today · Draft',
                              date: now,
                              startTime: start,
                              status: SessionStatus.draft,
                              recordedSkills: const [],
                              notes: '',
                              dogColor: dog['color'] as Color,
                            );
                            Navigator.of(context).pop(newSession);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryForestGreen,
                      disabledBackgroundColor:
                          AppColors.primaryForestGreen.withValues(alpha: 0.3),
                      foregroundColor: AppColors.onForestGreen,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: UText(
                      _selectedDog == null
                          ? 'Select a Dog to Continue'
                          : 'Start Session with ${_selectedDog!['name']} →',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
