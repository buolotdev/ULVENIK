import 'package:flutter/material.dart';

/// Opens a Material time picker forced to 24-hour format regardless of device locale.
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
      data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}
