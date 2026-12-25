import 'package:flutter/material.dart';
import '../data/app_settings.dart';

/// Opens a Material time picker following the app's 24-hour preference (default true).
Future<TimeOfDay?> pickTime24(
  BuildContext context, {
  required TimeOfDay initialTime,
  String? helpText,
}) {
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    builder: (ctx, child) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(
        alwaysUse24HourFormat: AppSettings.instance.clock24,
      ),
      child: child!,
    ),
  );
}
