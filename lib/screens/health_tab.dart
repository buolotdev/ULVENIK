import 'package:flutter/material.dart';
import '../data/health_store.dart';
import '../theme/app_colors.dart';
import '../widgets/health_chart.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import 'allergies_sensitivities_screen.dart';
import 'body_condition_screen.dart';
import 'health_log_screen.dart';
import 'health_records_hub_screen.dart';
import 'health_reminders_list_screen.dart';
import 'weight_records_screen.dart';
import '../l10n/app_strings.dart';

/// Dog Profile › Health tab: Health Records + Health Reminders shortcuts,
/// then the approved Health Overview (two stats, weight preview, upcoming).
/// Shows only the open dog's real records; no dashboard in between.
class HealthTab extends StatelessWidget {
  final String dogName;
  const HealthTab({super.key, required this.dogName});

  void _go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

  Widget _shortcut({
    required Widget icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return HealthCard(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: AppColors.primaryForestGreen.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
          child: Center(child: icon),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(title,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
          ]),
        ),
        trailing ?? UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
      ]),
    );
  }

  Widget _stat({
    required IconData icon,
    Widget? iconWidget,
    required String label,
    required String value,
    required String detail,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: HealthCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              iconWidget ?? Icon(icon, size: 20, color: kHealthGreen),
              const SizedBox(width: 8),
              Expanded(
                child: UText(label,
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              ),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: UText(value,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 24, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 2),
              UText(detail, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
            ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = HealthStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final weights = store.weights(dogName);
        final bcs = store.bcs(dogName);
        final overdue = store.overdue(dogName);
        final upcoming = store.upcoming(dogName);
        final shown = upcoming.take(3).toList();
        final count = store.recordCount(dogName);
        final severeAllergies = store
            .logs(dogName, 'allergy')
            .where((l) => (l.fields['Status'] ?? 'Active') != 'Resolved' && l.fields['Severity'] == 'Severe')
            .toList();

        String weightValue = 'Not recorded';
        String weightDetail = 'No entries';
        if (weights.isNotEmpty) {
          final w = weights.first;
          weightValue = '${fmtKg(double.parse(toPrefWeight(w.kg).toStringAsFixed(1)))} ${prefWeightUnit()}';
          if (weights.length > 1) {
            final delta = toPrefWeight(w.kg) - toPrefWeight(weights[1].kg);
            final sign = delta > 0.04 ? '+' : (delta < -0.04 ? '−' : '');
            weightDetail = '${fmtShort(w.date)} · $sign${fmtKg(double.parse(delta.abs().toStringAsFixed(1)))} ${prefWeightUnit()}';
          } else {
            weightDetail = '${fmtShort(w.date)} · First entry';
          }
        }

        final points = [for (final w in weights) TrendPoint(w.date, toPrefWeight(w.kg))];

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            _shortcut(
              icon: UlvenikIcon(UlvenikIcons.health, size: 22, color: kHealthGreen),
              title: 'Health Records',
              subtitle: count == 0
                  ? 'View and manage medical history'
                  : '$count ${count == 1 ? 'record' : 'records'} · View and manage medical history',
              onTap: () => _go(context, HealthRecordsHubScreen(dogName: dogName)),
            ),
            const SizedBox(height: 10),
            _shortcut(
              icon: UlvenikIcon(UlvenikIcons.notifications, size: 22, color: kHealthGreen),
              title: 'Health Reminders',
              subtitle: upcoming.isEmpty
                  ? 'Upcoming care and scheduled tasks'
                  : 'Next: ${upcoming.first.title} · ${fmtShort(upcoming.first.due)}',
              onTap: () => _go(context, HealthRemindersListScreen(dogName: dogName)),
              trailing: IconButton(
                tooltip: AppStrings.tr('Add Reminder'),
                icon: UlvenikIcon(UlvenikIcons.add, color: AppColors.primaryForestGreen),
                onPressed: () => _go(context, HealthReminderForm(dogName: dogName)),
              ),
            ),
            const SizedBox(height: 24),
            if (severeAllergies.isNotEmpty) ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _go(
                  context,
                  HealthLogScreen(dogName: dogName, title: 'Allergies & Medical Conditions', configs: [allergyConfig]),
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UText(
                              'Active Severe Allergy Warning',
                              style: TextStyle(color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            UText(
                              severeAllergies.map((a) => a.title.isEmpty ? 'Severe Allergy' : a.title).join(', '),
                              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.redAccent),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            const SectionLabel('Health Overview'),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _stat(
                  icon: Icons.monitor_weight_outlined,
                  label: 'Current Weight',
                  value: weightValue,
                  detail: weightDetail,
                  onTap: () => _go(context, WeightRecordsScreen(dogName: dogName)),
                ),
                const SizedBox(width: 10),
                _stat(
                  icon: Icons.accessibility_new_outlined,
                  iconWidget: bcsDogIcon(size: 22),
                  label: 'Body Condition',
                  value: bcs.isEmpty ? 'Not recorded' : '${bcs.first.score} / 9',
                  detail: bcs.isEmpty ? 'No entries' : fmtShort(bcs.first.date),
                  onTap: () => _go(context, BodyConditionScreen(dogName: dogName)),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            HealthCard(
              onTap: () => _go(context, WeightRecordsScreen(dogName: dogName)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  UlvenikIcon(UlvenikIcons.progress, size: 18, color: kHealthGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: UText('Weight History',
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  UText('All entries',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  height: 90,
                  child: points.isEmpty
                      ? Center(
                          child: UText('No entries',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)))
                      : IgnorePointer(
                          child: TrendChart(
                            points: points,
                            compact: true,
                            compactLabels: true,
                            format: (v) => fmtKg(double.parse(v.toStringAsFixed(1))),
                          ),
                        ),
                ),
              ]),
            ),
            if (overdue.isNotEmpty) ...[
              const SizedBox(height: 24),
              SectionLabel(
                'Overdue Health',
                trailing: TextButton(
                  onPressed: () => _go(context, HealthRemindersListScreen(dogName: dogName)),
                  child: UText('View All',
                      style: TextStyle(color: AppColors.destructiveText, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
              for (final r in overdue.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: HealthCard(
                    onTap: () => openReminder(context, dogName, r),
                    child: Row(children: [
                      reminderIcon(r, size: 22),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          UText(r.title,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          UText('Overdue · ${r.type.label} · ${reminderWhen(r)}',
                              style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
                        ]),
                      ),
                      UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                    ]),
                  ),
                ),
            ],
            const SizedBox(height: 24),
            SectionLabel(
              'Upcoming Health',
              trailing: TextButton(
                onPressed: () => _go(context, HealthRemindersListScreen(dogName: dogName)),
                child: UText('View All Reminders',
                    style: TextStyle(color: AppColors.primaryForestGreen, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
            if (shown.isEmpty)
              HealthCard(
                child: Column(children: [
                  Icon(Icons.event_available_outlined, color: kHealthGreen, size: 26),
                  SizedBox(height: 10),
                  UText('No Upcoming Health Events',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                  SizedBox(height: 4),
                  UText('Your dog’s upcoming appointments and reminders will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, height: 1.4)),
                ]),
              )
            else
              for (final r in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: HealthCard(
                    onTap: () => openReminder(context, dogName, r),
                    child: Row(children: [
                      reminderIcon(r, size: 22),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          UText(r.title,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          UText('${r.type.label} · ${reminderWhen(r)}',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        ]),
                      ),
                      UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                    ]),
                  ),
                ),
          ],
        );
      },
    );
  }
}
