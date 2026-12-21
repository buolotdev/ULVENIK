import 'package:flutter/material.dart';
import '../screens/sc_record_session_screen.dart';
import '../screens/sport_session_screens.dart';
import '../screens/timeline_common.dart';
import '../screens/training_screen.dart' show openNewTrainingSession;

/// Opens the record screen that really saves for [type]: 'training', 'sc' or 'sport'.
/// Asks which dog first when [dog] is not known.
Future<void> openRecordSession(BuildContext context, {String type = 'training', String? dog}) async {
  if (type == 'training') {
    await openNewTrainingSession(context, dogName: dog);
    return;
  }
  final name = dog ?? await showDogSheet(context, kAllDogs, allowAll: false);
  if (name == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => type == 'sport' ? SportRecordSessionScreen(dogName: name) : SCRecordSessionScreen(dogName: name),
  ));
}
