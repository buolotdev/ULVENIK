import 'package:flutter/material.dart';
import '../data/health_store.dart';
import '../data/media_store.dart';
import '../theme/app_colors.dart';
import '../widgets/action_menu.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import 'media_links.dart';
import 'media_viewer_screen.dart';
import '../l10n/app_strings.dart';

enum LogFieldType { text, multiline, date, time, choice, multiChoice, number, files, link }

class LogField {
  final String label;
  final LogFieldType type;
  final List<String> options;
  final String hint;
  final bool required;
  final String? linkArea; // for [LogFieldType.link]: area whose records can be linked
  const LogField(this.label,
      {this.type = LogFieldType.text,
      this.options = const [],
      this.hint = '',
      this.required = false,
      this.linkArea});
}

class LogSection {
  final String title;
  final bool Function(HealthLog l) test;
  final bool soonestFirst;
  const LogSection(this.title, this.test, {this.soonestFirst = false});
}

/// Describes one dated Health record category. Drives list, form and detail.
class LogConfig {
  final String area;
  final String tabTitle; // shown on the switcher when a screen has several configs
  final String noun;
  final IconData icon;
  final String emptyTitle;
  final String emptyMessage;
  final String addLabel;
  final String? nameLabel; // required name field, null → no name
  final String dateLabel; // required date
  final List<LogField> fields;
  final List<LogSection> sections;
  final String? reminderFrom; // null = no reminder option, '' = main date, else a date field label
  final ReminderType reminderType;
  final bool doses; // Given / Skipped dose history
  const LogConfig({
    required this.area,
    required this.tabTitle,
    required this.noun,
    required this.icon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.addLabel,
    required this.dateLabel,
    required this.fields,
    this.nameLabel,
    this.sections = const [],
    this.reminderFrom,
    this.reminderType = ReminderType.other,
    this.doses = false,
  });
}

DateTime? _parse(String? s) => (s == null || s.isEmpty) ? null : DateTime.tryParse(s);
DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

bool _fieldIs(HealthLog l, String f, String v) => l.fields[f] == v;
bool _futureField(HealthLog l, String f) {
  final d = _parse(l.fields[f]);
  return d != null && !d.isBefore(_today());
}

// ── Configs (field lists follow the approved Health handover) ───────────────
final parasiteConfig = LogConfig(
  area: 'parasite',
  tabTitle: 'Parasite Prevention',
  noun: 'Treatment',
  icon: Icons.bug_report_outlined,
  emptyTitle: 'No Parasite Prevention Records Yet',
  emptyMessage: 'Add your dog’s first flea, tick or worming treatment to build their history.',
  addLabel: 'Add Treatment',
  nameLabel: 'Treatment Name',
  dateLabel: 'Date Administered',
  reminderFrom: 'Next Due Date',
  reminderType: ReminderType.parasite,
  sections: [
    LogSection('Upcoming Treatments', (l) => _futureField(l, 'Next Due Date'), soonestFirst: true),
    LogSection('Treatment History', (l) => true),
  ],
  fields: const [
    LogField('Treatment Type', type: LogFieldType.multiChoice, options: ['Flea', 'Tick', 'Worming', 'Other']),
    LogField('Product / Brand'),
    LogField('Next Due Date', type: LogFieldType.date),
    LogField('Dosage / Amount'),
    LogField('Administration Method'),
  ],
);

final medicationConfig = LogConfig(
  area: 'medication',
  tabTitle: 'Medications',
  noun: 'Medication',
  icon: Icons.medication_outlined,
  emptyTitle: 'No Medications Yet',
  emptyMessage: 'Add your dog’s first medication to track doses and history.',
  addLabel: 'Add Medication',
  nameLabel: 'Medication Name',
  dateLabel: 'Start Date',
  reminderFrom: '',
  reminderType: ReminderType.medication,
  doses: true,
  sections: [
    LogSection('Active Medications', (l) => !_fieldIs(l, 'Status', 'Completed')),
    LogSection('Medication History', (l) => true),
  ],
  fields: const [
    LogField('Dosage', hint: 'e.g. 10 mg'),
    LogField('Frequency', hint: 'e.g. Twice daily'),
    LogField('End Date', type: LogFieldType.date),
    LogField('Administration Method'),
    LogField('Prescribed By'),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Completed']),
  ],
);

final supplementConfig = LogConfig(
  area: 'supplement',
  tabTitle: 'Supplements',
  noun: 'Supplement',
  icon: Icons.medication_liquid_outlined,
  emptyTitle: 'No Supplements Yet',
  emptyMessage: 'Add your dog’s first supplement to track what they take.',
  addLabel: 'Add Supplement',
  nameLabel: 'Supplement Name',
  dateLabel: 'Start Date',
  reminderFrom: '',
  reminderType: ReminderType.supplement,
  sections: [
    LogSection('Active Supplements', (l) => !_fieldIs(l, 'Status', 'Discontinued')),
    LogSection('Supplement History', (l) => true),
  ],
  fields: const [
    LogField('Dosage / Amount', hint: 'e.g. 1 scoop'),
    LogField('Frequency', hint: 'e.g. Daily'),
    LogField('End Date', type: LogFieldType.date),
    LogField('Brand'),
    LogField('Purpose'),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Discontinued']),
  ],
);

final vaccinationConfig = LogConfig(
  area: 'vaccination',
  tabTitle: 'Vaccinations',
  noun: 'Vaccination',
  icon: Icons.vaccines_outlined,
  emptyTitle: 'No Vaccination Records Yet',
  emptyMessage: 'Add your dog’s first vaccination to build their history.',
  addLabel: 'Add Vaccination',
  nameLabel: 'Vaccine Name',
  dateLabel: 'Date Administered',
  reminderFrom: 'Next Due Date',
  reminderType: ReminderType.vaccination,
  sections: [
    LogSection('Upcoming Vaccinations', (l) => _futureField(l, 'Next Due Date'), soonestFirst: true),
    LogSection('Vaccination History', (l) => true),
  ],
  fields: const [
    LogField('Next Due Date', type: LogFieldType.date),
    LogField('Veterinary Practice'),
    LogField('Batch / Lot Number'),
    LogField('Vaccination Certificate', type: LogFieldType.files),
  ],
);

final titreConfig = LogConfig(
  area: 'titre',
  tabTitle: 'Titre Tests',
  noun: 'Titre Test',
  icon: Icons.science_outlined,
  emptyTitle: 'No Titre Test Records Yet',
  emptyMessage: 'Add a titre test result exactly as supplied by the laboratory.',
  addLabel: 'Add Titre Test',
  nameLabel: 'Diseases Tested',
  dateLabel: 'Test Date',
  reminderFrom: 'Next Test Date',
  reminderType: ReminderType.titreTest,
  sections: [LogSection('Titre Test Records', (l) => true)],
  fields: const [
    LogField('Test Results', type: LogFieldType.multiline, hint: 'As supplied by the laboratory', required: true),
    LogField('Veterinary Practice / Laboratory'),
    LogField('Next Test Date', type: LogFieldType.date),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final vetVisitConfig = LogConfig(
  area: 'vet',
  tabTitle: 'Vet Visits',
  noun: 'Vet Visit',
  icon: Icons.local_hospital_outlined,
  emptyTitle: 'No Vet Visits Yet',
  emptyMessage: 'Add an appointment or a past visit to build your dog’s vet history.',
  addLabel: 'Add Vet Visit',
  nameLabel: 'Reason for Visit',
  dateLabel: 'Appointment Date',
  reminderFrom: '',
  reminderType: ReminderType.vetAppointment,
  sections: [
    LogSection('Upcoming Appointments', (l) => !l.date.isBefore(_today()), soonestFirst: true),
    LogSection('Visit History', (l) => true),
  ],
  fields: const [
    LogField('Appointment Time', type: LogFieldType.time, required: true),
    LogField('Veterinary Practice'),
    LogField('Veterinarian'),
    LogField('Diagnosis / Findings', type: LogFieldType.multiline),
    LogField('Treatment / Recommendations', type: LogFieldType.multiline),
    LogField('Follow-up Date', type: LogFieldType.date),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final allergyConfig = LogConfig(
  area: 'allergy',
  tabTitle: 'Allergies & Medical Conditions',
  noun: 'Record',
  icon: Icons.coronavirus_outlined,
  emptyTitle: 'No Allergies or Conditions Recorded',
  emptyMessage: 'Add an allergy, sensitivity or medical condition.',
  addLabel: 'Add Record',
  nameLabel: 'Name',
  dateLabel: 'Date Identified',
  sections: [
    LogSection('Allergies & Sensitivities', (l) => _fieldIs(l, 'Record Type', 'Allergy / Sensitivity')),
    LogSection('Medical Conditions', (l) => true),
  ],
  fields: const [
    LogField('Record Type',
        type: LogFieldType.choice, options: ['Allergy / Sensitivity', 'Medical Condition'], required: true),
    LogField('Symptoms / Reactions', type: LogFieldType.multiline),
    LogField('Severity', type: LogFieldType.choice, options: ['Mild', 'Moderate', 'Severe']),
    LogField('Veterinary Confirmation', type: LogFieldType.choice, options: ['Confirmed', 'Not confirmed']),
    LogField('Treatment / Management', type: LogFieldType.multiline),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Resolved']),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final injuryConfig = LogConfig(
  area: 'injury',
  tabTitle: 'Injuries',
  noun: 'Injury',
  icon: Icons.healing_outlined,
  emptyTitle: 'No Injuries Recorded',
  emptyMessage: 'Add an injury to track its status and any linked rehabilitation.',
  addLabel: 'Add Injury',
  nameLabel: 'Injury Name',
  dateLabel: 'Date of Injury',
  sections: [
    LogSection('Active Injuries', (l) => !_fieldIs(l, 'Status', 'Resolved')),
    LogSection('Injury History', (l) => true),
  ],
  fields: const [
    LogField('Body Area'),
    LogField('Injury Description', type: LogFieldType.multiline),
    LogField('Diagnosis'),
    LogField('Severity', type: LogFieldType.choice, options: ['Mild', 'Moderate', 'Severe']),
    LogField('Treatment / Management', type: LogFieldType.multiline),
    LogField('Veterinary Practice'),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Recovering', 'Resolved']),
    LogField('Photos and Documents', type: LogFieldType.files),
  ],
);

final rehabConfig = LogConfig(
  area: 'rehab',
  tabTitle: 'Rehabilitation',
  noun: 'Rehabilitation',
  icon: Icons.accessibility_new_outlined,
  emptyTitle: 'No Rehabilitation Records Yet',
  emptyMessage: 'Add a rehabilitation session, optionally linked to an injury.',
  addLabel: 'Add Rehabilitation Record',
  nameLabel: 'Rehabilitation Activity',
  dateLabel: 'Session Date',
  reminderFrom: 'Next Appointment',
  reminderType: ReminderType.rehabAppointment,
  sections: [
    LogSection('Active Rehabilitation Programmes', (l) => !_fieldIs(l, 'Status', 'Completed')),
    LogSection('Completed Rehabilitation', (l) => true),
  ],
  fields: const [
    LogField('Linked Injury', type: LogFieldType.link, linkArea: 'injury'),
    LogField('Duration', hint: 'e.g. 30 minutes'),
    LogField('Practitioner / Clinic'),
    LogField('Exercises / Treatment', type: LogFieldType.multiline),
    LogField('Progress Notes', type: LogFieldType.multiline),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Completed']),
    LogField('Next Appointment', type: LogFieldType.date),
    LogField('Photos and Videos', type: LogFieldType.files),
  ],
);

final documentConfig = LogConfig(
  area: 'document',
  tabTitle: 'Documents',
  noun: 'Document',
  icon: Icons.folder_outlined,
  emptyTitle: 'No Documents Yet',
  emptyMessage: 'Upload vet reports, test results, certificates and other health documents.',
  addLabel: 'Add Document',
  nameLabel: 'Document Title',
  dateLabel: 'Original Document Date',
  sections: [LogSection('Documents', (l) => true)],
  fields: const [
    LogField('File', type: LogFieldType.files, required: true),
    LogField('Linked Health Records', type: LogFieldType.link, linkArea: '*'),
  ],
);

final heatCycleConfig = LogConfig(
  area: 'heat',
  tabTitle: 'Heat Cycles',
  noun: 'Heat Cycle',
  icon: Icons.event_repeat_outlined,
  emptyTitle: 'No Heat Cycles Yet',
  emptyMessage: 'Record your dog’s first heat cycle to build her reproductive history.',
  addLabel: 'Add Heat Cycle',
  dateLabel: 'Cycle Start Date',
  reminderFrom: 'Next Expected Season',
  reminderType: ReminderType.reproductiveHealth,
  sections: [LogSection('Heat Cycles', (l) => true)],
  fields: const [
    LogField('Cycle End Date', type: LogFieldType.date),
    LogField('Discharge / Bleeding', type: LogFieldType.multiline),
    LogField('Behavioural Changes', type: LogFieldType.multiline),
    LogField('Standing Heat Dates', hint: 'e.g. 12 Jun, 13 Jun'),
    LogField('Next Expected Season', type: LogFieldType.date),
    LogField('Photos', type: LogFieldType.files),
  ],
);

final matingConfig = LogConfig(
  area: 'mating',
  tabTitle: 'Mating Records',
  noun: 'Mating',
  icon: Icons.favorite_border,
  emptyTitle: 'No Mating Records Yet',
  emptyMessage: 'Add a mating record to keep her breeding history together.',
  addLabel: 'Add Mating Record',
  dateLabel: 'Mating Date',
  sections: [LogSection('Mating Records', (l) => true)],
  fields: const [
    LogField('Mating Time', type: LogFieldType.time),
    LogField('Mating Type', type: LogFieldType.choice, options: ['Natural', 'Artificial Insemination']),
    LogField('Other Dog Name'),
    LogField('Other Dog Breed'),
    LogField('Linked Heat Cycle', type: LogFieldType.link, linkArea: 'heat'),
    LogField('Additional Mating Dates', hint: 'e.g. 14 Jun, 15 Jun'),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final pregnancyConfig = LogConfig(
  area: 'pregnancy',
  tabTitle: 'Pregnancy',
  noun: 'Pregnancy',
  icon: Icons.pregnant_woman_outlined,
  emptyTitle: 'No Pregnancy Records Yet',
  emptyMessage: 'Add a pregnancy record and update it as things progress.',
  addLabel: 'Add Pregnancy Record',
  dateLabel: 'Mating / Start Date',
  reminderFrom: 'Expected Due Date',
  reminderType: ReminderType.reproductiveHealth,
  sections: [LogSection('Pregnancy Records', (l) => true)],
  fields: const [
    LogField('Status', type: LogFieldType.choice, options: ['Suspected', 'Confirmed', 'Completed', 'Unsuccessful']),
    LogField('Linked Mating Record', type: LogFieldType.link, linkArea: 'mating'),
    LogField('Confirmation Date', type: LogFieldType.date),
    LogField('Confirmation Method', hint: 'e.g. Ultrasound'),
    LogField('Expected Due Date', type: LogFieldType.date),
    LogField('Veterinary Appointments', type: LogFieldType.multiline),
    LogField('Photos and Documents', type: LogFieldType.files),
  ],
);

final whelpingConfig = LogConfig(
  area: 'whelping',
  tabTitle: 'Whelping',
  noun: 'Litter',
  icon: Icons.child_friendly_outlined,
  emptyTitle: 'No Whelping Records Yet',
  emptyMessage: 'Add one record per litter.',
  addLabel: 'Add Whelping Record',
  dateLabel: 'Whelping Date',
  sections: [LogSection('Whelping Records', (l) => true)],
  fields: const [
    LogField('Total Puppies Born', type: LogFieldType.number, required: true),
    LogField('Linked Pregnancy', type: LogFieldType.link, linkArea: 'pregnancy'),
    LogField('Sire', hint: 'Name and breed'),
    LogField('Male Puppies', type: LogFieldType.number),
    LogField('Female Puppies', type: LogFieldType.number),
    LogField('Live Births', type: LogFieldType.number),
    LogField('Stillbirths', type: LogFieldType.number),
    LogField('Complications / Veterinary Assistance', type: LogFieldType.multiline),
    LogField('Photos and Documents', type: LogFieldType.files),
  ],
);

final maleConfig = LogConfig(
  area: 'male',
  tabTitle: 'Male Reproductive Records',
  noun: 'Breeding',
  icon: Icons.male,
  emptyTitle: 'No Male Reproductive Records Yet',
  emptyMessage: 'Add a breeding record to keep his breeding history together.',
  addLabel: 'Add Breeding Record',
  dateLabel: 'Breeding Date',
  sections: [LogSection('Breeding Records', (l) => true)],
  fields: const [
    LogField('Mating Type', type: LogFieldType.choice, options: ['Natural', 'Artificial Insemination']),
    LogField('Dam Name'),
    LogField('Dam Breed'),
    LogField('Semen / Fertility Test Results', type: LogFieldType.multiline),
    LogField('Pregnancy Confirmed', type: LogFieldType.choice, options: ['Yes', 'No', 'Unknown']),
    LogField('Litter Outcome', type: LogFieldType.multiline),
    LogField('Linked Mating Record', type: LogFieldType.link, linkArea: 'mating'),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final spayNeuterConfig = LogConfig(
  area: 'spayneuter',
  tabTitle: 'Spaying & Neutering',
  noun: 'Procedure',
  icon: Icons.medical_services_outlined,
  emptyTitle: 'No Procedure Recorded',
  emptyMessage: 'Add the procedure details, including past ones from before you joined Ulvenik.',
  addLabel: 'Add Procedure',
  dateLabel: 'Procedure Date',
  reminderFrom: 'Follow-up Appointment',
  reminderType: ReminderType.vetAppointment,
  sections: [LogSection('Procedures', (l) => true)],
  fields: const [
    LogField('Procedure Type', type: LogFieldType.choice, options: ['Spay', 'Neuter']),
    LogField('Veterinary Practice'),
    LogField('Procedure Details', type: LogFieldType.multiline),
    LogField('Complications', type: LogFieldType.multiline),
    LogField('Recovery Notes', type: LogFieldType.multiline),
    LogField('Follow-up Appointment', type: LogFieldType.date),
    LogField('Documents', type: LogFieldType.files),
  ],
);

final otherConfig = LogConfig(
  area: 'other',
  tabTitle: 'Other Records',
  noun: 'Record',
  icon: Icons.note_alt_outlined,
  emptyTitle: 'No Other Records Yet',
  emptyMessage: 'Add anything health-related that doesn’t fit another category.',
  addLabel: 'Add Record',
  nameLabel: 'Record Title',
  dateLabel: 'Record Date',
  sections: [LogSection('Records', (l) => true)],
  fields: const [
    LogField('Description', type: LogFieldType.multiline),
    LogField('Photos, Videos and Documents', type: LogFieldType.files),
    LogField('Linked Health Record', type: LogFieldType.link, linkArea: '*'),
  ],
);

/// Every Health record config, by area key.
final List<LogConfig> allHealthConfigs = [
  parasiteConfig, medicationConfig, supplementConfig, vaccinationConfig, titreConfig, vetVisitConfig,
  allergyConfig, injuryConfig, rehabConfig, documentConfig, heatCycleConfig, matingConfig,
  pregnancyConfig, whelpingConfig, maleConfig, spayNeuterConfig, otherConfig,
];

/// The saved-record details screen for a Health record (used by Media links).
Widget healthLogDetails(String dogName, LogConfig config, String logId) =>
    _LogDetail(dogName: dogName, config: config, logId: logId);

/// A list screen for one or more related record configs (e.g. Injuries and
/// Rehabilitation share one category; Vaccinations include Titre Tests).
class HealthLogScreen extends StatefulWidget {
  final String dogName;
  final String title;
  final List<LogConfig> configs;
  const HealthLogScreen({super.key, required this.dogName, required this.title, required this.configs});

  @override
  State<HealthLogScreen> createState() => _HealthLogScreenState();
}

class _HealthLogScreenState extends State<HealthLogScreen> {
  final _store = HealthStore.instance;
  int _tab = 0;

  LogConfig get _cfg => widget.configs[_tab];

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openForm() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _LogForm(dogName: widget.dogName, config: _cfg)),
      );

  String _title(HealthLog l) => l.title.isNotEmpty ? l.title : _cfg.noun;

  Widget _tile(HealthLog l) {
    final cfg = _cfg;
    final first = cfg.fields
        .where((f) => f.type == LogFieldType.choice || f.type == LogFieldType.text)
        .map((f) => l.fields[f.label])
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HealthCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => _LogDetail(dogName: widget.dogName, config: cfg, logId: l.id)),
        ),
        child: Row(children: [
          Icon(cfg.icon, color: kHealthGreen, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(_title(l),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              UText(fmtDate(l.date) + (first == null ? '' : ' · $first'),
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ]),
          ),
          UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    final all = _store.logs(widget.dogName, cfg.area);

    // Each record goes into the first section that accepts it.
    final buckets = <LogSection, List<HealthLog>>{for (final s in cfg.sections) s: []};
    for (final l in all) {
      for (final s in cfg.sections) {
        if (s.test(l)) {
          buckets[s]!.add(l);
          break;
        }
      }
    }

    final tabs = widget.configs.length > 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ChoiceRow(
              options: [for (final c in widget.configs) c.tabTitle],
              value: cfg.tabTitle,
              onChanged: (v) => setState(() => _tab = widget.configs.indexWhere((c) => c.tabTitle == v)),
            ),
          )
        : const SizedBox.shrink();

    return HealthScaffold(
      title: widget.title,
      nav: true,
      bottom: all.isEmpty ? null : PrimaryButton(label: cfg.addLabel, icon: UlvenikIcons.add, onPressed: _openForm),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          tabs,
          if (all.isEmpty)
            EmptyState(
              icon: cfg.icon,
              title: cfg.emptyTitle,
              message: cfg.emptyMessage,
              actionLabel: cfg.addLabel,
              onAction: _openForm,
            )
          else
            for (final s in cfg.sections)
              if (buckets[s]!.isNotEmpty) ...[
                SectionLabel(s.title),
                for (final l in (s.soonestFirst ? (buckets[s]!.reversed.toList()) : buckets[s]!)) _tile(l),
                const SizedBox(height: 8),
              ],
        ],
      ),
    );
  }
}

class _LogDetail extends StatefulWidget {
  final String dogName;
  final LogConfig config;
  final String logId;
  const _LogDetail({required this.dogName, required this.config, required this.logId});

  @override
  State<_LogDetail> createState() => _LogDetailState();
}

class _LogDetailState extends State<_LogDetail> {
  final _store = HealthStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  HealthLog? get _log {
    for (final l in _store.allLogs(widget.dogName)) {
      if (l.id == widget.logId) return l;
    }
    return null;
  }

  void _dose(HealthLog l, String status) {
    final entries = (l.fields['_doses'] ?? '').split(';').where((e) => e.isNotEmpty).toList()
      ..add('${DateTime.now().toIso8601String().substring(0, 16)}|$status');
    l.fields['_doses'] = entries.join(';');
    _store.saveLog(widget.dogName, l);

    final rid = l.fields['_reminderId'] ?? '';
    if (rid.isNotEmpty) {
      final rem = _store.reminders(widget.dogName).where((r) => r.id == rid).firstOrNull;
      if (rem != null && !rem.completed) {
        if (rem.repeat == 'None') {
          rem.completed = true;
        } else {
          rem.due = switch (rem.repeat) {
            'Daily' => rem.due.add(const Duration(days: 1)),
            'Weekly' => rem.due.add(const Duration(days: 7)),
            'Monthly' => DateTime(rem.due.year, rem.due.month + 1, rem.due.day, rem.due.hour, rem.due.minute),
            _ => rem.due.add(const Duration(days: 1)),
          };
        }
        _store.saveReminder(widget.dogName, rem);
      }
    }
    AppSnackbar.show(context, message: 'Dose marked as $status', type: SnackbarType.success);
  }

  Future<void> _editDose(HealthLog l, int reversedIdx) async {
    final rawList = (l.fields['_doses'] ?? '').split(';').where((e) => e.isNotEmpty).toList();
    final actualIdx = rawList.length - 1 - reversedIdx;
    if (actualIdx < 0 || actualIdx >= rawList.length) return;
    final parts = rawList[actualIdx].split('|');
    var dt = DateTime.tryParse(parts.first) ?? DateTime.now();
    var status = parts.length > 1 ? parts.last : 'Given';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dlg) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: AppColors.cardsCarbon,
          title: UText('Edit Dose Entry', style: TextStyle(color: AppColors.primaryTextOffWhite)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceRow(
                options: const ['Given', 'Skipped'],
                value: status,
                onChanged: (v) => setDlg(() => status = v),
              ),
              const SizedBox(height: 12),
              DateField(
                value: dt,
                onChanged: (d) => setDlg(() => dt = DateTime(d.year, d.month, d.day, dt.hour, dt.minute)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final t = await pickTime24(ctx, TimeOfDay.fromDateTime(dt));
                  if (t != null) {
                    setDlg(() => dt = DateTime(dt.year, dt.month, dt.day, t.hour, t.minute));
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                ),
                child: UText('Time: ${fmtTime(dt)}'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlg, false),
              child: UText('Cancel', style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dlg, true),
              child: UText('Save', style: TextStyle(color: AppColors.primaryForestGreen)),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      rawList[actualIdx] = '${dt.toIso8601String().substring(0, 16)}|$status';
      l.fields['_doses'] = rawList.join(';');
      _store.saveLog(widget.dogName, l);
      setState(() {});
    }
  }

  Future<void> _deleteDose(HealthLog l, int reversedIdx) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete dose entry?',
      message: 'This dose entry will be removed from medication history.',
    );
    if (!ok || !mounted) return;
    final rawList = (l.fields['_doses'] ?? '').split(';').where((e) => e.isNotEmpty).toList();
    final actualIdx = rawList.length - 1 - reversedIdx;
    if (actualIdx < 0 || actualIdx >= rawList.length) return;
    rawList.removeAt(actualIdx);
    if (rawList.isEmpty) {
      l.fields.remove('_doses');
    } else {
      l.fields['_doses'] = rawList.join(';');
    }
    _store.saveLog(widget.dogName, l);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _log;
    final cfg = widget.config;
    if (l == null) return HealthScaffold(title: cfg.noun, body: const SizedBox.shrink());

    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(k, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            const SizedBox(height: 3),
            UText(v, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, height: 1.4)),
          ]),
        );

    final doses = (l.fields['_doses'] ?? '').split(';').where((e) => e.isNotEmpty).toList().reversed.toList();

    return HealthScaffold(
      title: cfg.noun,
      nav: true,
      actions: [
        RecordMenu(
          onEdit: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => _LogForm(dogName: widget.dogName, config: cfg, entry: l)),
          ),
          onDelete: () async {
            final ok = await confirmDelete(context,
                title: 'Delete record?', message: 'This record will be permanently deleted.');
            if (!ok || !context.mounted) return;
            final rid = l.fields['_reminderId'];
            if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
            MediaStore.instance.unlinkRecord(widget.dogName, 'health:${l.id}');
            _store.deleteLog(widget.dogName, l.id);
            AppSnackbar.show(context, message: 'Record deleted', type: SnackbarType.success);
            Navigator.pop(context);
          },
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          HealthCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (l.title.isNotEmpty) row(cfg.nameLabel ?? 'Name', l.title),
              row(cfg.dateLabel, fmtDate(l.date)),
              for (final f in cfg.fields)
                if ((l.fields[f.label] ?? '').isNotEmpty)
                  if (f.type == LogFieldType.files)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        UText(f.label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final fileName in l.fields[f.label]!.split('|').where((e) => e.isNotEmpty))
                              ActionChip(
                                avatar: Icon(Icons.attach_file, size: 15, color: AppColors.accentMint),
                                label: UText(
                                  fileName.trim(),
                                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13),
                                ),
                                backgroundColor: AppColors.surfaceElevated,
                                side: BorderSide(color: AppColors.cardBorder),
                                onPressed: () => _openAttachment(context, widget.dogName, l.id, fileName.trim()),
                              ),
                          ],
                        ),
                      ]),
                    )
                  else if (f.type == LogFieldType.link)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        UText(f.label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        Builder(builder: (_) {
                          final raw = l.fields[f.label]!;
                          final target = HealthStore.instance.allLogs(widget.dogName).where((x) => x.id == raw || x.title == raw).firstOrNull;
                          if (target == null) {
                            return UText(raw, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5));
                          }
                          final tCfg = allHealthConfigs.where((c) => c.area == target.area).firstOrNull;
                          final tLabel = target.title.isNotEmpty ? target.title : '${tCfg?.noun ?? target.area} · ${fmtDate(target.date)}';
                          return ActionChip(
                            avatar: Icon(tCfg?.icon ?? Icons.link, size: 15, color: AppColors.accentMint),
                            label: UText(tLabel, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                            backgroundColor: AppColors.surfaceElevated,
                            side: BorderSide(color: AppColors.cardBorder),
                            onPressed: tCfg == null
                                ? null
                                : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => healthLogDetails(widget.dogName, tCfg, target.id)),
                                    ),
                          );
                        }),
                      ]),
                    )
                  else
                    row(
                      f.label,
                      switch (f.type) {
                        LogFieldType.date => fmtDate(_parse(l.fields[f.label])!),
                        _ => l.fields[f.label]!,
                      },
                    ),
              if (l.notes.isNotEmpty) row('Notes', l.notes),
            ]),
          ),
          Builder(builder: (_) {
            final reverse = <HealthLog>[
              for (final other in HealthStore.instance.allLogs(widget.dogName))
                if (other.id != l.id &&
                    (other.fields.values.any((v) => v == l.id) ||
                        (cfg.area == 'spayneuter' &&
                            (other.area == 'heat' ||
                                other.area == 'mating' ||
                                other.area == 'pregnancy' ||
                                other.area == 'whelping' ||
                                other.area == 'male') &&
                            !other.date.isAfter(l.date))))
                  other,
            ];
            if (reverse.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 18),
              SectionLabel(cfg.area == 'spayneuter' ? 'Prior Breeding History' : 'Linked Records'),
              HealthCard(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final r in reverse)
                      Builder(builder: (_) {
                        final rCfg = allHealthConfigs.where((c) => c.area == r.area).firstOrNull;
                        final rLabel = r.title.isNotEmpty ? r.title : '${rCfg?.noun ?? r.area} · ${fmtDate(r.date)}';
                        return ActionChip(
                          avatar: Icon(rCfg?.icon ?? Icons.link, size: 15, color: AppColors.accentMint),
                          label: UText(rLabel, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                          backgroundColor: AppColors.surfaceElevated,
                          side: BorderSide(color: AppColors.cardBorder),
                          onPressed: rCfg == null
                              ? null
                              : () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => healthLogDetails(widget.dogName, rCfg, r.id)),
                                  ),
                        );
                      }),
                  ],
                ),
              ),
            ]);
          }),
          if (cfg.area == 'vet' && l.fields['Status'] != 'Completed') ...[
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Mark Completed',
              onPressed: () {
                l.fields['Status'] = 'Completed';
                final rid = l.fields.remove('_reminderId');
                if (rid != null && rid.isNotEmpty) {
                  _store.deleteReminder(widget.dogName, rid);
                }
                _store.saveLog(widget.dogName, l);
                AppSnackbar.show(context, message: 'Vet visit marked completed', type: SnackbarType.success);
                setState(() {});
              },
            ),
          ],
          if (cfg.doses) ...[
            const SizedBox(height: 18),
            const SectionLabel('Doses'),
            if (l.fields['Status'] != 'Completed')
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _dose(l, 'Given'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 46)),
                    child: const UText('Given'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _dose(l, 'Skipped'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 46)),
                    child: const UText('Skipped'),
                  ),
                ),
              ]),
            const SizedBox(height: 12),
            for (var i = 0; i < doses.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HealthCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    Expanded(
                      child: UText(
                        '${fmtDate(DateTime.parse(doses[i].split('|').first))} · ${fmtTime(DateTime.parse(doses[i].split('|').first))}',
                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
                      ),
                    ),
                    UText(doses[i].split('|').last,
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w600)),
                    PopupMenuButton<String>(
                      color: AppColors.cardsCarbon,
                      icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.secondaryTextStoneGrey, size: 18),
                      onSelected: (v) => v == 'edit' ? _editDose(l, i) : _deleteDose(l, i),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'edit', child: UText('Edit', style: TextStyle(color: AppColors.primaryTextOffWhite))),
                        PopupMenuItem(value: 'delete', child: UText('Delete', style: TextStyle(color: AppColors.destructiveText))),
                      ],
                    ),
                  ]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _openAttachment(BuildContext context, String dogName, String logId, String fileName) {
    final all = MediaStore.instance.items(dogName);
    final linked = all.where((i) => i.links.any((lk) => lk.key == 'health:$logId')).toList();
    final pool = linked.isNotEmpty ? linked : all;
    final idx = pool.indexWhere((i) => i.name == fileName || i.displayTitle == fileName);
    if (idx >= 0) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MediaViewerScreen(
            dogName: dogName,
            items: pool,
            initialIndex: idx,
            originRecordKey: 'health:$logId',
          ),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText('Attachment Preview',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              HealthCard(
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file_outlined, color: AppColors.accentMint, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText(fileName,
                              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          UText('Attached to $dogName Health record',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Close',
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogForm extends StatefulWidget {
  final String dogName;
  final LogConfig config;
  final HealthLog? entry;
  const _LogForm({required this.dogName, required this.config, this.entry});

  @override
  State<_LogForm> createState() => _LogFormState();
}

class _LogFormState extends State<_LogForm> {
  late final _name = TextEditingController(text: widget.entry?.title ?? '');
  late final _notes = TextEditingController(text: widget.entry?.notes ?? '');
  late DateTime? _date = widget.entry?.date ?? DateTime.now();
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.config.fields)
      if (f.type == LogFieldType.text || f.type == LogFieldType.multiline || f.type == LogFieldType.number)
        f.label: TextEditingController(text: widget.entry?.fields[f.label] ?? ''),
  };
  late final Map<String, String> _other = {
    for (final f in widget.config.fields)
      if (!_text.containsKey(f.label)) f.label: widget.entry?.fields[f.label] ?? '',
  };
  late bool _remind = (widget.entry?.fields['_reminderId'] ?? '').isNotEmpty;
  DateTime? _remDate;
  TimeOfDay? _remTime;
  String _remRepeat = 'None';

  @override
  void initState() {
    super.initState();
    final rid = widget.entry?.fields['_reminderId'] ?? '';
    if (rid.isNotEmpty) {
      final existing = HealthStore.instance.reminders(widget.dogName).where((r) => r.id == rid).firstOrNull;
      if (existing != null) {
        _remDate = DateTime(existing.due.year, existing.due.month, existing.due.day);
        if (existing.hasTime) {
          _remTime = TimeOfDay(hour: existing.due.hour, minute: existing.due.minute);
        }
        _remRepeat = existing.repeat;
      }
    }
  }
  final Map<String, MediaFile> _pickedFiles = {};
  String? _nameError;
  final Set<String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _value(LogField f) => _text[f.label]?.text.trim() ?? _other[f.label] ?? '';

  String? _validateWhelpingCounts(String Function(LogField) read) {
    int? parseWhole(String label) {
      final raw = read(LogField(label));
      if (raw.isEmpty) return null;
      final n = int.tryParse(raw);
      return (n == null || n < 0) ? -1 : n;
    }

    final total = parseWhole('Total Puppies Born');
    if (total == null || total < 0) {
      return 'Total Puppies Born must be a non-negative whole number.';
    }
    final male = parseWhole('Male Puppies');
    final female = parseWhole('Female Puppies');
    final live = parseWhole('Live Births');
    final still = parseWhole('Stillbirths');
    for (final e in [
      ('Male Puppies', male),
      ('Female Puppies', female),
      ('Live Births', live),
      ('Stillbirths', still),
    ]) {
      if (e.$2 == -1) return '${e.$1} must be a non-negative whole number.';
      if (e.$2 != null && e.$2! > total) {
        return '${e.$1} (${e.$2}) cannot exceed Total Puppies Born ($total).';
      }
    }
    if (male != null && female != null && male + female != total) {
      return 'Male ($male) + Female ($female) must equal Total Puppies Born ($total).';
    }
    if (live != null && still != null && live + still != total) {
      return 'Live Births ($live) + Stillbirths ($still) must equal Total Puppies Born ($total).';
    }
    return null;
  }

  void _save() {
    final cfg = widget.config;
    if (_saving) return;
    _errors.clear();
    for (final f in cfg.fields) {
      if (f.required && _value(f).isEmpty) _errors.add(f.label);
    }
    final nameBad = cfg.nameLabel != null && _name.text.trim().isEmpty;
    if (nameBad || _errors.isNotEmpty) {
      setState(() => _nameError = nameBad ? 'Please enter a ${cfg.nameLabel!.toLowerCase()}.' : null);
      return;
    }
    if (_date == null) return;
    if (cfg.area == 'whelping') {
      final err = _validateWhelpingCounts(_value);
      if (err != null) {
        AppSnackbar.show(context, title: 'Invalid Counts', message: err, type: SnackbarType.error);
        return;
      }
    }
    _saving = true;
    final store = HealthStore.instance;
    final fields = <String, String>{
      for (final e in _text.entries) e.key: e.value.text.trim(),
      ..._other,
    };
    // keep internal data (dose history, reminder link) when editing
    for (final k in ['_doses', '_reminderId']) {
      final v = widget.entry?.fields[k];
      if (v != null) fields[k] = v;
    }
    fields.removeWhere((k, v) => v.isEmpty);
    final title = cfg.nameLabel != null ? _name.text.trim() : '';

    // Optional reminder created from the record — no retyping.
    DateTime? due = _remDate;
    if (due == null && cfg.reminderFrom != null) {
      if (cfg.reminderFrom!.isEmpty) {
        due = _date;
        final t = fields[cfg.fields.firstWhere((f) => f.type == LogFieldType.time, orElse: () => const LogField('')).label];
        if (due != null && t != null && t.contains(':')) {
          final p = t.split(':');
          due = DateTime(due.year, due.month, due.day, int.parse(p[0]), int.parse(p[1]));
        }
      } else {
        due = _parse(fields[cfg.reminderFrom]);
      }
    }
    if (due != null && _remTime != null) {
      due = DateTime(due.year, due.month, due.day, _remTime!.hour, _remTime!.minute);
    }
    var reminderId = widget.entry?.fields['_reminderId'] ?? '';
    final status = fields['Status'] ?? '';
    final isResolvedStatus = status == 'Completed' ||
        status == 'Discontinued' ||
        status == 'Resolved' ||
        status == 'Unsuccessful';
    if (_remind && due != null && !isResolvedStatus) {
      reminderId = reminderId.isEmpty ? store.newId() : reminderId;
      store.saveReminder(
        widget.dogName,
        HealthReminder(
          id: reminderId,
          title: title.isNotEmpty ? title : cfg.noun,
          due: due,
          hasTime: _remTime != null || due.hour != 0 || due.minute != 0,
          type: cfg.reminderType,
          repeat: _remRepeat,
          linkedRecord: title.isNotEmpty ? title : cfg.tabTitle,
        ),
      );
      fields['_reminderId'] = reminderId;
    } else if (reminderId.isNotEmpty) {
      store.deleteReminder(widget.dogName, reminderId);
      fields.remove('_reminderId');
    }

    final logId = widget.entry?.id ?? store.newId();
    final attached = <String>{
      for (final f in cfg.fields)
        if (f.type == LogFieldType.files) ...(fields[f.label] ?? '').split('|').where((e) => e.isNotEmpty),
    };
    MediaStore.instance.attach(
      widget.dogName,
      [for (final n in attached) if (_pickedFiles[n] != null) _pickedFiles[n]!],
      MediaLinks.health(widget.dogName, cfg, logId),
      mediaDate: _date,
    );
    store.saveLog(
      widget.dogName,
      HealthLog(
        id: logId,
        area: cfg.area,
        title: title,
        date: _date!,
        fields: fields,
        notes: _notes.text.trim(),
      ),
    );
    AppSnackbar.show(context, message: 'Record saved', type: SnackbarType.success);
    Navigator.pop(context);
  }

  Future<void> _addFiles(LogField f) async {
    final r = await pickMediaFiles();
    if (r.isEmpty) return;
    for (final x in r) {
      _pickedFiles[x.name] = x;
    }
    final names = {..._other[f.label]!.split('|').where((e) => e.isNotEmpty), ...r.map((x) => x.name)};
    setState(() {
      _other[f.label] = names.join('|');
      _errors.remove(f.label);
    });
  }

  Widget _input(LogField f) {
    final err = _errors.contains(f.label) ? 'This field is required.' : null;
    switch (f.type) {
      case LogFieldType.date:
        return DateField(
          value: _parse(_other[f.label]),
          onChanged: (d) => setState(() => _other[f.label] = d.toIso8601String().substring(0, 10)),
        );
      case LogFieldType.time:
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final t = await pickTime24(context, TimeOfDay.now());
            if (t != null) {
              setState(() {
                _other[f.label] = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                _errors.remove(f.label);
              });
            }
          },
          child: InputDecorator(
            decoration: healthDecoration('Select time', error: err),
            child: UText(_other[f.label]!.isEmpty ? 'Select time' : _other[f.label]!,
                style: TextStyle(
                    color: _other[f.label]!.isEmpty ? AppColors.secondaryTextStoneGrey : AppColors.primaryTextOffWhite,
                    fontSize: 14.5)),
          ),
        );
      case LogFieldType.choice:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ChoiceRow(
            options: f.options,
            value: _other[f.label]!.isEmpty ? null : _other[f.label],
            onChanged: (v) => setState(() {
              _other[f.label] = _other[f.label] == v && !f.required ? '' : v;
              _errors.remove(f.label);
            }),
          ),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(err, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
        ]);
      case LogFieldType.multiChoice:
        final selected = _other[f.label]!
            .split(', ')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        final customOther = selected.where((s) => !f.options.contains(s) || s == 'Other').toList();
        final hasOther = selected.any((s) => s == 'Other' || s.startsWith('Other: '));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opt in f.options)
                FilterChip(
                  label: UText(opt, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5)),
                  selected: opt == 'Other' ? hasOther : selected.contains(opt),
                  selectedColor: AppColors.primaryForestGreen.withValues(alpha: 0.25),
                  backgroundColor: AppColors.cardsCarbon,
                  side: BorderSide(
                    color: (opt == 'Other' ? hasOther : selected.contains(opt))
                        ? AppColors.primaryForestGreen
                        : AppColors.cardBorder,
                  ),
                  onSelected: (on) {
                    setState(() {
                      if (opt == 'Other') {
                        selected.removeWhere((s) => s == 'Other' || s.startsWith('Other: '));
                        if (on) selected.add('Other');
                      } else {
                        if (on) {
                          if (!selected.contains(opt)) selected.add(opt);
                        } else {
                          selected.remove(opt);
                        }
                      }
                      _other[f.label] = selected.join(', ');
                      _errors.remove(f.label);
                    });
                  },
                ),
            ],
          ),
          if (hasOther) ...[
            const SizedBox(height: 8),
            TextFormField(
              initialValue: customOther
                  .where((s) => s.startsWith('Other: '))
                  .map((s) => s.substring(7))
                  .firstOrNull ??
                  '',
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Specify other treatment type'),
              onChanged: (txt) {
                final clean = txt.trim();
                selected.removeWhere((s) => s == 'Other' || s.startsWith('Other: '));
                selected.add(clean.isEmpty ? 'Other' : 'Other: $clean');
                _other[f.label] = selected.join(', ');
              },
            ),
          ],
        ]);
      case LogFieldType.link:
        final candidates = f.linkArea == '*'
            ? HealthStore.instance.allLogs(widget.dogName).where((l) => l.id != widget.entry?.id).toList()
            : HealthStore.instance.logs(widget.dogName, f.linkArea!);
        if (candidates.isEmpty) {
          return UText('Nothing to link yet.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13));
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in candidates)
              Builder(builder: (_) {
                final cCfg = allHealthConfigs.where((x) => x.area == c.area).firstOrNull;
                final label = c.title.isNotEmpty ? c.title : '${cCfg?.noun ?? c.area} · ${fmtDate(c.date)}';
                final isSelected = _other[f.label] == c.id || _other[f.label] == label;
                return FilterChip(
                  label: UText(label, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                  selected: isSelected,
                  selectedColor: AppColors.primaryForestGreen.withValues(alpha: 0.25),
                  backgroundColor: AppColors.cardsCarbon,
                  side: BorderSide(color: isSelected ? AppColors.primaryForestGreen : AppColors.cardBorder),
                  onSelected: (on) => setState(() => _other[f.label] = on ? c.id : ''),
                );
              }),
          ],
        );
      case LogFieldType.files:
        final names = _other[f.label]!.split('|').where((e) => e.isNotEmpty).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OutlinedButton.icon(
            onPressed: () => _addFiles(f),
            icon: const Icon(Icons.attach_file, size: 18),
            label: const UText('Add File'),
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryTextOffWhite,
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size(0, 44)),
          ),
          if (names.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final n in names)
                  InputChip(
                    label: UText(n, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5)),
                    backgroundColor: AppColors.cardsCarbon,
                    side: BorderSide(color: AppColors.cardBorder),
                    deleteIconColor: AppColors.secondaryTextStoneGrey,
                    onDeleted: () => setState(() => _other[f.label] = (names..remove(n)).join('|')),
                  ),
              ]),
            ),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(err, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
        ]);
      default:
        return TextField(
          controller: _text[f.label],
          keyboardType: f.type == LogFieldType.number ? TextInputType.number : null,
          minLines: f.type == LogFieldType.multiline ? 3 : 1,
          maxLines: f.type == LogFieldType.multiline ? 5 : 1,
          onChanged: (_) => _errors.contains(f.label) ? setState(() => _errors.remove(f.label)) : null,
          style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
          decoration: healthDecoration(f.hint.isEmpty ? 'Add ${f.label.toLowerCase()}' : f.hint, error: err),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    return HealthScaffold(
      title: widget.entry == null ? cfg.addLabel : 'Edit Record',
      bottom: PrimaryButton(label: 'Save', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (cfg.nameLabel != null) ...[
            FieldLabel(cfg.nameLabel!, required: true),
            TextField(
              controller: _name,
              onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Enter ${cfg.nameLabel!.toLowerCase()}', error: _nameError),
            ),
          ],
          FieldLabel(cfg.dateLabel, required: true),
          DateField(value: _date, onChanged: (d) => setState(() => _date = d)),
          for (final f in cfg.fields) ...[
            FieldLabel(f.label, required: f.required),
            _input(f),
          ],
          if (cfg.reminderFrom != null) ...[
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.primaryForestGreen,
              title: UText('Add a reminder',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
              subtitle: UText('Creates a Health Reminder linked to this record.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              value: _remind,
              onChanged: (v) => setState(() {
                _remind = v;
                if (v && _remDate == null) {
                  _remDate = (cfg.reminderFrom != null && cfg.reminderFrom!.isNotEmpty)
                      ? (_parse(_other[cfg.reminderFrom]) ?? _date)
                      : _date;
                }
              }),
            ),
            if (_remind) ...[
              const FieldLabel('Reminder Date'),
              DateField(value: _remDate ?? _date, onChanged: (d) => setState(() => _remDate = d)),
              const FieldLabel('Reminder Time'),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final t = await pickTime24(context, _remTime ?? TimeOfDay.now());
                  if (t != null) setState(() => _remTime = t);
                },
                child: InputDecorator(
                  decoration: healthDecoration('Optional time'),
                  child: Row(children: [
                    Expanded(
                      child: UText(
                        _remTime == null
                            ? 'Optional time'
                            : '${_remTime!.hour.toString().padLeft(2, '0')}:${_remTime!.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          color: _remTime == null ? AppColors.secondaryTextStoneGrey : AppColors.primaryTextOffWhite,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    if (_remTime != null)
                      GestureDetector(
                        onTap: () => setState(() => _remTime = null),
                        child: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                      ),
                  ]),
                ),
              ),
              const FieldLabel('Repeat'),
              ChoiceRow(
                options: const ['None', 'Daily', 'Weekly', 'Monthly'],
                value: _remRepeat,
                onChanged: (v) => setState(() => _remRepeat = v),
              ),
            ],
          ],
          const FieldLabel('Notes'),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Add notes...'),
          ),
        ],
      ),
    );
  }
}
