import 'package:flutter/foundation.dart';

/// A training session a trainer has recorded for one of their clients' dogs.
/// Kept in memory for this run, alongside [TrainerPackStore]'s own client
/// list, which is not persisted across restarts either.
class TrainerSessionRecord {
  final String id;
  final String clientId;
  final String clientName;
  final String dogId;
  final String dogName;
  final String category;
  final String activityName;
  final int durationMinutes;
  final String notes;
  final DateTime date;
  final bool homework;

  const TrainerSessionRecord({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.dogId,
    required this.dogName,
    required this.category,
    required this.activityName,
    required this.durationMinutes,
    this.notes = '',
    required this.date,
    this.homework = false,
  });
}

class TrainerSessionStore {
  TrainerSessionStore._();

  static final ValueNotifier<List<TrainerSessionRecord>> recordsNotifier =
      ValueNotifier<List<TrainerSessionRecord>>([]);

  /// Newest first; every record when [clientId] is null.
  static List<TrainerSessionRecord> forClient(String? clientId) {
    final all = recordsNotifier.value;
    return clientId == null ? all : all.where((r) => r.clientId == clientId).toList();
  }

  static void add(TrainerSessionRecord record) {
    recordsNotifier.value = [record, ...recordsNotifier.value];
  }
}
