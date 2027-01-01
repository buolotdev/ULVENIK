import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import 'health_ui.dart';
import 'time_picker_helper.dart';

/// Shared scheduling & notification controls used by both [HealthReminderForm]
/// and inline health record reminders (Medications, Supplements, Vaccinations, etc.).
class ReminderScheduleFields extends StatelessWidget {
  final DateTime? startDate;
  final List<String> times;
  final ValueChanged<List<String>> onTimesChanged;
  final String repeat;
  final ValueChanged<String> onRepeatChanged;
  final int customInterval;
  final ValueChanged<int> onCustomIntervalChanged;
  final String customUnit;
  final ValueChanged<String> onCustomUnitChanged;
  final List<int> customWeekdays;
  final ValueChanged<List<int>> onCustomWeekdaysChanged;
  final DateTime? endDate;
  final ValueChanged<DateTime?> onEndDateChanged;
  final String? endDateError;
  final bool notifyOn;
  final ValueChanged<bool> onNotifyOnChanged;
  final String notifyChoice;
  final ValueChanged<String> onNotifyChoiceChanged;
  final int customNotifyAmount;
  final ValueChanged<int> onCustomNotifyAmountChanged;
  final String customNotifyUnit;
  final ValueChanged<String> onCustomNotifyUnitChanged;
  final String? customNotifyError;
  final bool showCustomRepeatOption;

  const ReminderScheduleFields({
    super.key,
    required this.startDate,
    required this.times,
    required this.onTimesChanged,
    required this.repeat,
    required this.onRepeatChanged,
    required this.customInterval,
    required this.onCustomIntervalChanged,
    required this.customUnit,
    required this.onCustomUnitChanged,
    required this.customWeekdays,
    required this.onCustomWeekdaysChanged,
    required this.endDate,
    required this.onEndDateChanged,
    this.endDateError,
    required this.notifyOn,
    required this.onNotifyOnChanged,
    required this.notifyChoice,
    required this.onNotifyChoiceChanged,
    required this.customNotifyAmount,
    required this.onCustomNotifyAmountChanged,
    required this.customNotifyUnit,
    required this.onCustomNotifyUnitChanged,
    this.customNotifyError,
    this.showCustomRepeatOption = true,
  });

  String _summary() {
    final parts = <String>[];
    if (repeat == 'None') {
      parts.add('One-time');
    } else if (repeat == 'Custom') {
      final unitWord = customInterval == 1
          ? customUnit.toLowerCase().replaceAll(RegExp(r's$'), '')
          : customUnit.toLowerCase();
      var base = customInterval == 1 ? 'Every $unitWord' : 'Every $customInterval $unitWord';
      if (customUnit == 'Weeks' && customWeekdays.isNotEmpty) {
        const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
        final sorted = List<int>.from(customWeekdays)..sort();
        base += ' (${sorted.map((d) => names[d] ?? '').join(', ')})';
      }
      parts.add(base);
    } else {
      parts.add(repeat);
    }
    if (times.isNotEmpty) {
      parts.add('at ${times.join(', ')}');
    }
    if (repeat != 'None') {
      parts.add(endDate != null ? 'ends ${fmtDate(endDate!)}' : 'Ongoing');
    }
    return parts.join(' · ');
  }

  Future<void> _addTime(BuildContext context) async {
    final t = await pickTime24(context, initialTime: TimeOfDay.now());
    if (t == null) return;
    final hhmm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (!times.contains(hhmm)) {
      final updated = [...times, hhmm]..sort();
      onTimesChanged(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    const weekdayLabels = [(1, 'M'), (2, 'T'), (3, 'W'), (4, 'T'), (5, 'F'), (6, 'S'), (7, 'S')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Reminder Time(s)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final t in times)
              InputChip(
                label: UText(t, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5)),
                backgroundColor: AppColors.cardsCarbon,
                deleteIconColor: AppColors.secondaryTextStoneGrey,
                side: BorderSide(color: kHealthGreen.withValues(alpha: 0.5)),
                onDeleted: () => onTimesChanged(times.where((x) => x != t).toList()),
              ),
            ActionChip(
              avatar: Icon(Icons.access_time, size: 16, color: kHealthGreen),
              label: UText(times.isEmpty ? 'Add Time (Optional)' : 'Add Another Time',
                  style: TextStyle(color: kHealthGreen, fontSize: 13.5, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.cardsCarbon,
              side: BorderSide(color: kHealthGreen.withValues(alpha: 0.45)),
              onPressed: () => _addTime(context),
            ),
          ],
        ),
        const FieldLabel('Repeat'),
        ChoiceRow(
          options: showCustomRepeatOption
              ? const ['None', 'Daily', 'Weekly', 'Monthly', 'Custom']
              : const ['None', 'Daily', 'Weekly', 'Monthly'],
          value: repeat,
          onChanged: onRepeatChanged,
        ),
        if (repeat == 'Custom') ...[
          const FieldLabel('Repeat Every'),
          Row(
            children: [
              SizedBox(
                width: 84,
                child: TextFormField(
                  initialValue: '$customInterval',
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('1'),
                  onChanged: (v) {
                    final parsed = int.tryParse(v.trim());
                    if (parsed != null && parsed > 0) onCustomIntervalChanged(parsed);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceRow(
                  options: const ['Days', 'Weeks', 'Months'],
                  value: customUnit,
                  onChanged: onCustomUnitChanged,
                ),
              ),
            ],
          ),
          if (customUnit == 'Weeks') ...[
            const FieldLabel('On Days'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (dayNum, label) in weekdayLabels)
                  FilterChip(
                    label: UText(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    selected: customWeekdays.contains(dayNum),
                    selectedColor: AppColors.primaryForestGreen,
                    backgroundColor: AppColors.cardsCarbon,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: customWeekdays.contains(dayNum) ? Colors.white : AppColors.primaryTextOffWhite,
                    ),
                    onSelected: (sel) {
                      final next = List<int>.from(customWeekdays);
                      if (sel) {
                        if (!next.contains(dayNum)) next.add(dayNum);
                      } else {
                        next.remove(dayNum);
                      }
                      onCustomWeekdaysChanged(next);
                    },
                  ),
              ],
            ),
          ],
        ],
        if (repeat != 'None') ...[
          const FieldLabel('End Date (Optional — leave blank for ongoing)'),
          Row(
            children: [
              Expanded(
                child: DateField(
                  value: endDate,
                  error: endDateError,
                  hint: 'Ongoing (no end date)',
                  onChanged: onEndDateChanged,
                ),
              ),
              if (endDate != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Clear end date',
                  onPressed: () => onEndDateChanged(null),
                  icon: Icon(Icons.close, color: AppColors.secondaryTextStoneGrey),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardsCarbon,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: kHealthGreen.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.event_repeat, size: 17, color: kHealthGreen),
              const SizedBox(width: 8),
              Expanded(
                child: UText(
                  'Schedule: ${_summary()}',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: AppColors.primaryForestGreen,
          title: UText('Notifications',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
          subtitle: UText('Device alerts need notification permission and are optional.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
          value: notifyOn,
          onChanged: onNotifyOnChanged,
        ),
        if (notifyOn) ...[
          ChoiceRow(
            options: const ['At Scheduled Time', '1 Hour Before', '1 Day Before', 'Custom'],
            value: notifyChoice,
            onChanged: onNotifyChoiceChanged,
          ),
          if (notifyChoice == 'Custom') ...[
            const FieldLabel('Custom Lead Time'),
            Row(
              children: [
                SizedBox(
                  width: 84,
                  child: TextFormField(
                    initialValue: '$customNotifyAmount',
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: healthDecoration('15', error: customNotifyError),
                    onChanged: (v) {
                      final parsed = int.tryParse(v.trim());
                      onCustomNotifyAmountChanged(parsed ?? 0);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceRow(
                    options: const ['Minutes', 'Hours', 'Days'],
                    value: customNotifyUnit,
                    onChanged: onCustomNotifyUnitChanged,
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
