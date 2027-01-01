import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/health_store.dart';
import '../data/media_store.dart';
import '../data/sample_data.dart';
import '../theme/app_colors.dart';
import '../widgets/action_menu.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/reminder_schedule_fields.dart';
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
  final bool multiSelect; // for [LogFieldType.link]: allow selecting multiple records
  final bool allowCustom; // for [LogFieldType.choice]: adds 'Other' custom text option
  final List<String> unitOptions; // for structured amount + unit inputs
  final bool allowFutureDate; // for [LogFieldType.date]
  const LogField(this.label,
      {this.type = LogFieldType.text,
      this.options = const [],
      this.hint = '',
      this.required = false,
      this.linkArea,
      this.multiSelect = false,
      this.allowCustom = false,
      this.unitOptions = const [],
      this.allowFutureDate = true});
}

class LogSection {
  final String title;
  final bool Function(HealthLog l) test;
  final bool soonestFirst;
  final bool exclusive; // false lets the same record appear in both Upcoming and History
  const LogSection(this.title, this.test, {this.soonestFirst = false, this.exclusive = true});
}

/// Describes one dated Health record category. Drives list, form and detail.
class LogConfig {
  final String area;
  final String tabTitle; // shown on the switcher when a screen has several configs
  final String noun;
  final IconData icon;
  final Widget Function(double size)? iconBuilder;
  final String emptyTitle;
  final String emptyMessage;
  final String addLabel;
  final String? saveLabel;
  final String? nameLabel; // required name field, null → no name
  final String dateLabel; // required date
  final bool allowFutureMainDate;
  final String? defaultStatus;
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
    this.iconBuilder,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.addLabel,
    this.saveLabel,
    required this.dateLabel,
    this.allowFutureMainDate = true,
    this.defaultStatus,
    required this.fields,
    this.nameLabel,
    this.sections = const [],
    this.reminderFrom,
    this.reminderType = ReminderType.other,
    this.doses = false,
  });

  Widget iconWidget({double size = 22, Color? color}) =>
      iconBuilder != null ? iconBuilder!(size) : Icon(icon, size: size, color: color ?? kHealthGreen);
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

bool _hasDueField(HealthLog l, String f) {
  final d = _parse(l.fields[f]);
  return d != null;
}

// ── Configs (field lists follow the approved Health handover) ───────────────
final parasiteConfig = LogConfig(
  area: 'parasite',
  tabTitle: 'Parasite Prevention',
  noun: 'Treatment',
  icon: Icons.bug_report_outlined,
  emptyTitle: 'No Treatments Recorded Yet',
  emptyMessage: 'Record your dog’s parasite prevention treatments and track upcoming due dates.',
  addLabel: 'Add Treatment',
  saveLabel: 'Save Treatment',
  nameLabel: 'Treatment Name',
  dateLabel: 'Date Administered',
  allowFutureMainDate: false,
  reminderFrom: 'Next Due Date',
  reminderType: ReminderType.parasite,
  sections: [
    LogSection('Upcoming Treatments', (l) => _hasDueField(l, 'Next Due Date'), soonestFirst: true, exclusive: false),
    LogSection('Treatment History', (l) => true),
  ],
  fields: const [
    LogField('Treatment Type', type: LogFieldType.multiChoice, options: ['Flea', 'Tick', 'Worming', 'Other']),
    LogField('Product / Brand', hint: 'Product or brand name'),
    LogField('Next Due Date', type: LogFieldType.date),
    LogField('Dosage / Amount', hint: 'e.g. 1', unitOptions: ['ml', 'mg', 'tablet', 'pipette', 'collar', 'scoop']),
    LogField('Administration Method',
        type: LogFieldType.choice,
        options: ['Oral', 'Spot-on', 'Collar', 'Injection', 'Topical'],
        allowCustom: true),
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
  saveLabel: 'Save Medication',
  nameLabel: 'Medication Name',
  dateLabel: 'Start Date',
  allowFutureMainDate: false,
  defaultStatus: 'Active',
  reminderFrom: '',
  reminderType: ReminderType.medication,
  doses: true,
  sections: [
    LogSection('Active Medications', (l) => !_fieldIs(l, 'Status', 'Completed')),
    LogSection('Medication History', (l) => true),
  ],
  fields: const [
    LogField('Dosage', hint: 'Amount', unitOptions: ['mg', 'ml', 'tablet', 'capsule', 'drop', 'scoop']),
    LogField('Frequency',
        type: LogFieldType.choice,
        options: ['Once daily', 'Twice daily', 'Three times daily', 'Every other day', 'Weekly', 'As needed'],
        allowCustom: true),
    LogField('End Date', type: LogFieldType.date),
    LogField('Administration Method',
        type: LogFieldType.choice,
        options: ['Oral', 'Topical', 'Injection', 'Eye drops', 'Ear drops'],
        allowCustom: true),
    LogField('Prescribed By', hint: 'Veterinarian or practice'),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Completed']),
  ],
);

final supplementConfig = LogConfig(
  area: 'supplement',
  tabTitle: 'Supplements',
  noun: 'Supplement',
  icon: Icons.medication_liquid_outlined,
  emptyTitle: 'No Supplements Yet',
  emptyMessage: 'Add your dog’s first supplement to build their history.',
  addLabel: 'Add Supplement',
  saveLabel: 'Save Supplement',
  nameLabel: 'Supplement Name',
  dateLabel: 'Start Date',
  allowFutureMainDate: false,
  defaultStatus: 'Active',
  reminderFrom: '',
  reminderType: ReminderType.supplement,
  sections: [
    LogSection('Active Supplements', (l) => !_fieldIs(l, 'Status', 'Discontinued')),
    LogSection('Supplement History', (l) => true),
  ],
  fields: const [
    LogField('Dosage / Amount', hint: 'Amount', unitOptions: ['scoop', 'ml', 'mg', 'tablet', 'capsule', 'drop']),
    LogField('Frequency',
        type: LogFieldType.choice,
        options: ['Daily', 'Twice daily', 'Every other day', 'Weekly', 'As needed'],
        allowCustom: true),
    LogField('End Date', type: LogFieldType.date),
    LogField('Brand', hint: 'Brand name'),
    LogField('Purpose', hint: 'e.g. Joint support'),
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
  saveLabel: 'Save Vaccination',
  nameLabel: 'Vaccine Name',
  dateLabel: 'Date Administered',
  allowFutureMainDate: false,
  reminderFrom: 'Next Due Date',
  reminderType: ReminderType.vaccination,
  sections: [
    LogSection('Upcoming Vaccinations', (l) => _hasDueField(l, 'Next Due Date'), soonestFirst: true, exclusive: false),
    LogSection('Vaccination History', (l) => true),
  ],
  fields: const [
    LogField('Next Due Date', type: LogFieldType.date),
    LogField('Veterinary Practice', hint: 'Clinic or practice name'),
    LogField('Batch / Lot Number', hint: 'Batch or lot number'),
    LogField('Vaccination Certificate', type: LogFieldType.files, hint: 'Upload Certificate'),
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
  saveLabel: 'Save Titre Test',
  nameLabel: 'Diseases Tested',
  dateLabel: 'Test Date',
  allowFutureMainDate: false,
  reminderFrom: 'Next Test Date',
  reminderType: ReminderType.titreTest,
  sections: [
    LogSection('Upcoming / Overdue Titre Tests', (l) => _hasDueField(l, 'Next Test Date'),
        soonestFirst: true, exclusive: false),
    LogSection('Titre Test History', (l) => true),
  ],
  fields: const [
    LogField('Test Results', type: LogFieldType.multiline, hint: 'As supplied by the laboratory', required: true),
    LogField('Veterinary Practice / Laboratory'),
    LogField('Next Test Date', type: LogFieldType.date),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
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
  saveLabel: 'Save Vet Visit',
  nameLabel: 'Reason for Visit',
  dateLabel: 'Appointment Date',
  reminderFrom: '',
  reminderType: ReminderType.vetAppointment,
  sections: [
    LogSection(
      'Upcoming Appointments',
      (l) => !_fieldIs(l, 'Status', 'Completed') && !_fieldIs(l, 'Status', 'Cancelled') && !l.date.isBefore(_today()),
      soonestFirst: true,
    ),
    LogSection('Visit History', (l) => true),
  ],
  fields: const [
    LogField('Appointment Time', type: LogFieldType.time),
    LogField('Veterinary Practice'),
    LogField('Veterinarian'),
    LogField('Diagnosis / Findings', type: LogFieldType.multiline),
    LogField('Treatment / Recommendations', type: LogFieldType.multiline),
    LogField('Follow-up Date', type: LogFieldType.date),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
  ],
);

final allergyConfig = LogConfig(
  area: 'allergy',
  tabTitle: 'Allergies & Medical Conditions',
  noun: 'Allergy / Condition',
  icon: Icons.coronavirus_outlined,
  emptyTitle: 'No Allergies or Conditions Recorded',
  emptyMessage: 'Add an allergy, sensitivity or medical condition.',
  addLabel: 'Add Allergy or Condition',
  saveLabel: 'Save Record',
  nameLabel: 'Name',
  dateLabel: 'Date Identified',
  allowFutureMainDate: false,
  defaultStatus: 'Active',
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
    LogField('Date Resolved', type: LogFieldType.date, allowFutureDate: false),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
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
  saveLabel: 'Save Injury',
  nameLabel: 'Injury Name',
  dateLabel: 'Date of Injury',
  allowFutureMainDate: false,
  defaultStatus: 'Active',
  sections: [
    LogSection('Active Injuries', (l) => !_fieldIs(l, 'Status', 'Resolved')),
    LogSection('Injury History', (l) => true),
  ],
  fields: const [
    LogField('Body Area',
        type: LogFieldType.choice,
        options: [
          'Front Leg',
          'Hind Leg',
          'Paw / Pad',
          'Spine / Back',
          'Neck / Shoulder',
          'Hip / Pelvis',
          'Head / Ear / Eye',
          'Tail',
          'Abdomen / Chest',
        ],
        allowCustom: true),
    LogField('Side / Laterality', type: LogFieldType.choice, options: ['Left', 'Right', 'Bilateral', 'Central', 'N/A']),
    LogField('Injury Description', type: LogFieldType.multiline),
    LogField('Diagnosis'),
    LogField('Severity', type: LogFieldType.choice, options: ['Mild', 'Moderate', 'Severe']),
    LogField('Treatment / Management', type: LogFieldType.multiline),
    LogField('Veterinary Practice'),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Recovering', 'Resolved']),
    LogField('Status Date', type: LogFieldType.date, allowFutureDate: false),
    LogField('Photos and Documents', type: LogFieldType.files, hint: 'Upload Photos or Documents'),
  ],
);

final rehabConfig = LogConfig(
  area: 'rehab',
  tabTitle: 'Rehabilitation',
  noun: 'Rehabilitation',
  icon: Icons.healing_outlined,
  iconBuilder: (s) => rehabDogIcon(size: s),
  emptyTitle: 'No Rehabilitation Records Yet',
  emptyMessage: 'Add a rehabilitation session, optionally linked to an injury.',
  addLabel: 'Add Rehabilitation Record',
  saveLabel: 'Save Rehabilitation Record',
  nameLabel: 'Rehabilitation Activity',
  dateLabel: 'Session Date',
  defaultStatus: 'Active',
  reminderFrom: 'Next Appointment',
  reminderType: ReminderType.rehabAppointment,
  sections: [
    LogSection('Active Rehabilitation Programmes', (l) => !_fieldIs(l, 'Status', 'Completed')),
    LogSection('Completed Rehabilitation', (l) => true),
  ],
  fields: const [
    LogField('Linked Injury', type: LogFieldType.link, linkArea: 'injury'),
    LogField('Duration', hint: 'Duration (hours / minutes)'),
    LogField('Practitioner / Clinic'),
    LogField('Exercises / Treatment', type: LogFieldType.multiline),
    LogField('Progress Notes', type: LogFieldType.multiline),
    LogField('Status', type: LogFieldType.choice, options: ['Active', 'Completed']),
    LogField('Next Appointment', type: LogFieldType.date),
    LogField('Next Appointment Time', type: LogFieldType.time),
    LogField('Photos and Videos', type: LogFieldType.files, hint: 'Upload Photos or Videos'),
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
  saveLabel: 'Save Document',
  nameLabel: 'Document Title',
  dateLabel: 'Original Document Date',
  allowFutureMainDate: false,
  sections: [LogSection('Documents', (l) => true)],
  fields: const [
    LogField('File', type: LogFieldType.files, required: true, hint: 'Upload Document'),
    LogField('Linked Health Records', type: LogFieldType.link, linkArea: '*', multiSelect: true),
  ],
);

final heatCycleConfig = LogConfig(
  area: 'heat',
  tabTitle: 'Heat Cycles',
  noun: 'Heat Cycle',
  icon: Icons.event_repeat_outlined,
  emptyTitle: 'No Heat Cycles Recorded',
  emptyMessage: 'Record past or ongoing heat cycles to build her reproductive history.',
  addLabel: 'Add Heat Cycle',
  saveLabel: 'Save Heat Cycle',
  dateLabel: 'Cycle Start Date',
  allowFutureMainDate: false,
  reminderFrom: 'Next Expected Season',
  reminderType: ReminderType.reproductiveHealth,
  sections: [LogSection('Heat Cycles', (l) => true)],
  fields: const [
    LogField('Cycle End Date', type: LogFieldType.date, allowFutureDate: false),
    LogField('Discharge / Bleeding', type: LogFieldType.multiline),
    LogField('Behavioural Changes', type: LogFieldType.multiline),
    LogField('Receptive to Mating Dates', hint: 'Select receptive dates'),
    LogField('Next Expected Season', type: LogFieldType.date),
    LogField('Photos', type: LogFieldType.files, hint: 'Upload Photos'),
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
  saveLabel: 'Save Mating Record',
  dateLabel: 'Mating Date',
  allowFutureMainDate: false,
  sections: [LogSection('Mating Records', (l) => true)],
  fields: const [
    LogField('Mating Time', type: LogFieldType.time),
    LogField('Mating Type', type: LogFieldType.choice, options: ['Natural', 'Artificial Insemination']),
    LogField('Sire Name', hint: 'Select existing male dog or enter name'),
    LogField('Sire Breed'),
    LogField('Linked Heat Cycle', type: LogFieldType.link, linkArea: 'heat'),
    LogField('Additional Mating Dates', hint: 'Select additional dates'),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
  ],
);

final pregnancyConfig = LogConfig(
  area: 'pregnancy',
  tabTitle: 'Pregnancy',
  noun: 'Pregnancy',
  icon: Icons.favorite_outline,
  iconBuilder: (s) => pregnancyDogIcon(size: s),
  emptyTitle: 'No Pregnancy Records Yet',
  emptyMessage: 'Add a pregnancy record and update it as things progress.',
  addLabel: 'Add Pregnancy Record',
  saveLabel: 'Save Pregnancy Record',
  dateLabel: 'Mating / Start Date',
  defaultStatus: 'Suspected',
  reminderFrom: 'Expected Due Date',
  reminderType: ReminderType.reproductiveHealth,
  sections: [LogSection('Pregnancy Records', (l) => true)],
  fields: const [
    LogField('Status', type: LogFieldType.choice, options: ['Suspected', 'Confirmed', 'Completed', 'Unsuccessful']),
    LogField('Linked Mating Record', type: LogFieldType.link, linkArea: 'mating'),
    LogField('Sire'),
    LogField('Confirmation Date', type: LogFieldType.date, allowFutureDate: false),
    LogField('Confirmation Method', type: LogFieldType.choice, options: ['Ultrasound', 'Palpation', 'Blood Test', 'X-Ray'], allowCustom: true),
    LogField('Expected Due Date', type: LogFieldType.date),
    LogField('Veterinary Appointments', type: LogFieldType.multiline),
    LogField('Progress Notes', type: LogFieldType.multiline),
    LogField('Photos and Documents', type: LogFieldType.files, hint: 'Upload Photos or Documents'),
  ],
);

final whelpingConfig = LogConfig(
  area: 'whelping',
  tabTitle: 'Whelping',
  noun: 'Litter',
  icon: Icons.pets_outlined,
  iconBuilder: (s) => whelpingDogIcon(size: s),
  emptyTitle: 'No Whelping Records Yet',
  emptyMessage: 'Add one record per litter.',
  addLabel: 'Add Whelping Record',
  saveLabel: 'Save Litter',
  dateLabel: 'Whelping Date',
  allowFutureMainDate: false,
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
    LogField('Photos and Documents', type: LogFieldType.files, hint: 'Upload Photos or Documents'),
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
  saveLabel: 'Save Breeding Record',
  dateLabel: 'Breeding Date',
  allowFutureMainDate: false,
  sections: [LogSection('Breeding Records', (l) => true)],
  fields: const [
    LogField('Mating Type', type: LogFieldType.choice, options: ['Natural', 'Artificial Insemination']),
    LogField('Dam Name', hint: 'Select existing female dog or enter name'),
    LogField('Dam Breed'),
    LogField('Semen / Fertility Test Results', type: LogFieldType.multiline),
    LogField('Pregnancy Confirmed', type: LogFieldType.choice, options: ['Yes', 'No', 'Unknown']),
    LogField('Litter Date', type: LogFieldType.date, allowFutureDate: false),
    LogField('Total Puppies', type: LogFieldType.number),
    LogField('Male Puppies', type: LogFieldType.number),
    LogField('Female Puppies', type: LogFieldType.number),
    LogField('Live Births', type: LogFieldType.number),
    LogField('Stillbirths', type: LogFieldType.number),
    LogField('Litter Outcome', type: LogFieldType.multiline),
    LogField('Linked Mating Record', type: LogFieldType.link, linkArea: 'mating'),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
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
  saveLabel: 'Save Procedure',
  dateLabel: 'Procedure Date',
  allowFutureMainDate: false,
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
    LogField('Follow-up Time', type: LogFieldType.time),
    LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
  ],
);

LogConfig spayConfigForSex(bool isMale) => LogConfig(
      area: 'spayneuter',
      tabTitle: isMale ? 'Neutering' : 'Spaying',
      noun: isMale ? 'Neutering' : 'Spaying',
      icon: Icons.medical_services_outlined,
      emptyTitle: isMale ? 'No Neutering Recorded' : 'No Spaying Recorded',
      emptyMessage: 'Add the procedure details, including past ones from before you joined Ulvenik.',
      addLabel: isMale ? 'Add Neutering Procedure' : 'Add Spaying Procedure',
      saveLabel: isMale ? 'Save Neutering Procedure' : 'Save Spaying Procedure',
      dateLabel: 'Procedure Date',
      allowFutureMainDate: false,
      reminderFrom: 'Follow-up Appointment',
      reminderType: ReminderType.vetAppointment,
      sections: [LogSection('Procedures', (l) => true)],
      fields: [
        LogField('Procedure Type', type: LogFieldType.choice, options: [isMale ? 'Neuter' : 'Spay']),
        const LogField('Veterinary Practice'),
        const LogField('Procedure Details', type: LogFieldType.multiline),
        const LogField('Complications', type: LogFieldType.multiline),
        const LogField('Recovery Notes', type: LogFieldType.multiline),
        const LogField('Follow-up Appointment', type: LogFieldType.date),
        const LogField('Follow-up Time', type: LogFieldType.time),
        const LogField('Documents', type: LogFieldType.files, hint: 'Upload Documents'),
      ],
    );

final otherConfig = LogConfig(
  area: 'other',
  tabTitle: 'Other Health Records',
  noun: 'Other Health Record',
  icon: Icons.note_alt_outlined,
  emptyTitle: 'No Other Health Records Yet',
  emptyMessage: 'Add anything health-related that doesn’t fit another category.',
  addLabel: 'Add Other Health Record',
  saveLabel: 'Save Other Health Record',
  nameLabel: 'Record Title',
  dateLabel: 'Record Date',
  allowFutureMainDate: false,
  sections: [LogSection('Other Health Records', (l) => true)],
  fields: const [
    LogField('Description', type: LogFieldType.multiline),
    LogField('Photos, Videos and Documents', type: LogFieldType.files, hint: 'Upload Photos, Videos or Documents'),
    LogField('Linked Health Records', type: LogFieldType.link, linkArea: '*', multiSelect: true),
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
  String _docQuery = '';
  bool _docNewestFirst = true;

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

  String _title(HealthLog l) {
    if (l.title.isNotEmpty) return l.title;
    if (_cfg.area == 'whelping') return 'Litter · ${fmtDate(l.date)}';
    if (_cfg.area == 'mating') {
      final sire = l.fields['Sire Name'] ?? l.fields['Other Dog Name'] ?? '';
      return sire.isNotEmpty ? 'Mating with $sire' : 'Mating · ${fmtDate(l.date)}';
    }
    if (_cfg.area == 'male') {
      final dam = l.fields['Dam Name'] ?? '';
      return dam.isNotEmpty ? 'Breeding with $dam' : 'Breeding · ${fmtDate(l.date)}';
    }
    if (_cfg.area == 'pregnancy') {
      final st = l.fields['Status'] ?? '';
      return st.isNotEmpty ? 'Pregnancy ($st)' : 'Pregnancy · ${fmtDate(l.date)}';
    }
    if (_cfg.area == 'heat') {
      final end = _parse(l.fields['Cycle End Date']);
      return end == null ? 'Ongoing Heat Cycle' : 'Heat Cycle (${end.difference(l.date).inDays + 1} days)';
    }
    return _cfg.noun;
  }

  String _subtitle(HealthLog l, LogSection section) {
    final cfg = _cfg;
    if (cfg.area == 'vaccination') {
      if (!section.exclusive && (l.fields['Next Due Date'] ?? '').isNotEmpty) {
        final d = _parse(l.fields['Next Due Date'])!;
        final overdue = d.isBefore(_today());
        return '${overdue ? 'Overdue' : 'Next Due'}: ${fmtDate(d)} · Administered: ${fmtDate(l.date)}';
      }
      final due = _parse(l.fields['Next Due Date']);
      return 'Administered: ${fmtDate(l.date)}${due != null ? ' · Next Due: ${fmtDate(due)}' : ''}';
    }
    if (cfg.area == 'titre') {
      final next = _parse(l.fields['Next Test Date']);
      if (!section.exclusive && next != null) {
        final overdue = next.isBefore(_today());
        return '${overdue ? 'Overdue' : 'Next Test'}: ${fmtDate(next)} · Tested: ${fmtDate(l.date)}';
      }
      return 'Tested: ${fmtDate(l.date)}${next != null ? ' · Next Test: ${fmtDate(next)}' : ''}';
    }
    if (cfg.area == 'parasite') {
      final types = l.fields['Treatment Type'] ?? '';
      final dose = l.fields['Dosage / Amount'] ?? '';
      final method = l.fields['Administration Method'] ?? '';
      final extra = [if (types.isNotEmpty) types, if (dose.isNotEmpty) dose, if (method.isNotEmpty) method].join(' · ');
      final due = _parse(l.fields['Next Due Date']);
      if (!section.exclusive && due != null) {
        final overdue = due.isBefore(_today());
        return '${overdue ? 'Overdue' : 'Next Due'}: ${fmtDate(due)} · Administered: ${fmtDate(l.date)}${extra.isNotEmpty ? ' · $extra' : ''}';
      }
      return 'Administered: ${fmtDate(l.date)}${due != null ? ' · Next Due: ${fmtDate(due)}' : ''}${extra.isNotEmpty ? ' · $extra' : ''}';
    }
    if (cfg.area == 'supplement') {
      final freq = l.fields['Frequency'] ?? '';
      final st = l.fields['Status'] ?? 'Active';
      return [fmtDate(l.date), if (freq.isNotEmpty) freq, st].join(' · ');
    }
    if (cfg.area == 'vet') {
      final t = l.fields['Appointment Time'] ?? '';
      final st = l.fields['Status'] ?? (l.date.isBefore(_today()) ? 'Past' : 'Scheduled');
      final clinic = l.fields['Veterinary Practice'] ?? l.fields['Veterinarian'] ?? '';
      final fu = _parse(l.fields['Follow-up Date']);
      return [
        fmtDate(l.date) + (t.isNotEmpty ? ' · $t' : ''),
        st,
        if (clinic.isNotEmpty) clinic,
        if (fu != null) 'Follow-up ${fmtDate(fu)}',
      ].join(' · ');
    }
    if (cfg.area == 'injury') {
      final area = l.fields['Body Area'] ?? '';
      final side = l.fields['Side / Laterality'] ?? '';
      final sev = l.fields['Severity'] ?? '';
      final st = l.fields['Status'] ?? 'Active';
      final rehabCount = _store.logs(widget.dogName, 'rehab').where((r) => r.fields['Linked Injury'] == l.id).length;
      return [
        fmtDate(l.date),
        if (area.isNotEmpty) (side.isNotEmpty && side != 'N/A' ? '$side $area' : area),
        if (sev.isNotEmpty) sev,
        st,
        if (rehabCount > 0) '$rehabCount rehab',
      ].join(' · ');
    }
    if (cfg.area == 'rehab') {
      final injId = l.fields['Linked Injury'] ?? '';
      final inj = injId.isEmpty ? null : _store.logs(widget.dogName, 'injury').where((x) => x.id == injId).firstOrNull;
      final dur = l.fields['Duration'] ?? '';
      final next = _parse(l.fields['Next Appointment']);
      final st = l.fields['Status'] ?? 'Active';
      return [
        fmtDate(l.date),
        if (dur.isNotEmpty) dur,
        if (inj != null && inj.title.isNotEmpty) 'Injury: ${inj.title}',
        if (next != null && st != 'Completed') 'Next: ${fmtDate(next)}',
        st,
      ].join(' · ');
    }
    if (cfg.area == 'heat') {
      final end = _parse(l.fields['Cycle End Date']);
      return end == null ? '${fmtDate(l.date)} · Ongoing' : '${fmtDate(l.date)} – ${fmtDate(end)}';
    }
    if (cfg.area == 'whelping') {
      final tot = l.fields['Total Puppies Born'] ?? '';
      final m = l.fields['Male Puppies'] ?? '';
      final f = l.fields['Female Puppies'] ?? '';
      final sire = l.fields['Sire'] ?? '';
      return [
        fmtDate(l.date),
        if (tot.isNotEmpty) '$tot puppies',
        if (m.isNotEmpty || f.isNotEmpty) '${m.isEmpty ? '0' : m}M / ${f.isEmpty ? '0' : f}F',
        if (sire.isNotEmpty) 'Sire: $sire',
      ].join(' · ');
    }
    if (cfg.area == 'other') {
      final hasMedia = (l.fields['Photos, Videos and Documents'] ?? '').isNotEmpty;
      return '${fmtDate(l.date)}${hasMedia ? ' · Attachment' : ''}';
    }
    final first = cfg.fields
        .where((f) => f.type == LogFieldType.choice || f.type == LogFieldType.text)
        .map((f) => l.fields[f.label])
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    return fmtDate(l.date) + (first == null ? '' : ' · $first');
  }

  Widget _tile(HealthLog l, LogSection section) {
    final cfg = _cfg;
    Widget leading = cfg.iconWidget(size: 22);
    Color? badgeColor;
    String? badgeText;
    if (cfg.area == 'allergy') {
      final isCond = l.fields['Record Type'] == 'Medical Condition';
      leading = Icon(isCond ? Icons.medical_information_outlined : Icons.warning_amber_rounded,
          color: kHealthGreen, size: 22);
      final sev = l.fields['Severity'] ?? '';
      final st = l.fields['Status'] ?? 'Active';
      if (sev == 'Severe' && st != 'Resolved') {
        badgeColor = Colors.redAccent;
        badgeText = 'Severe · $st';
      } else if (sev == 'Moderate' && st != 'Resolved') {
        badgeColor = Colors.amber;
        badgeText = 'Moderate · $st';
      } else {
        badgeColor = st == 'Resolved' ? AppColors.secondaryTextStoneGrey : kHealthGreen;
        badgeText = sev.isNotEmpty ? '$sev · $st' : st;
      }
    } else if (cfg.area == 'injury') {
      final sev = l.fields['Severity'] ?? '';
      final st = l.fields['Status'] ?? 'Active';
      badgeColor = sev == 'Severe' ? Colors.redAccent : (sev == 'Moderate' ? Colors.amber : kHealthGreen);
      badgeText = st;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HealthCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => _LogDetail(dogName: widget.dogName, config: cfg, logId: l.id)),
        ),
        child: Row(children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(
                children: [
                  Expanded(
                    child: UText(_title(l),
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  if (badgeText != null && badgeColor != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                      ),
                      child: UText(badgeText,
                          style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              UText(_subtitle(l, section),
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 6),
          UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    var all = _store.logs(widget.dogName, cfg.area);
    if (cfg.area == 'allergy') {
      all.sort((a, b) {
        final aRes = (a.fields['Status'] ?? 'Active') == 'Resolved' ? 1 : 0;
        final bRes = (b.fields['Status'] ?? 'Active') == 'Resolved' ? 1 : 0;
        if (aRes != bRes) return aRes.compareTo(bRes);
        return b.date.compareTo(a.date);
      });
    } else if (cfg.area == 'document') {
      if (_docQuery.trim().isNotEmpty) {
        final q = _docQuery.trim().toLowerCase();
        all = all.where((d) => d.title.toLowerCase().contains(q) || (d.fields['File'] ?? '').toLowerCase().contains(q)).toList();
      }
      all.sort((a, b) => _docNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date));
    }

    final buckets = <LogSection, List<HealthLog>>{for (final s in cfg.sections) s: []};
    for (final l in all) {
      for (final s in cfg.sections) {
        if (s.test(l)) {
          buckets[s]!.add(l);
          if (s.exclusive) break;
        }
      }
    }

    final tabs = widget.configs.length > 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                for (var i = 0; i < widget.configs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: _tab == i ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
                          border: Border.all(
                            color: _tab == i ? AppColors.primaryForestGreen : AppColors.cardBorder,
                          ),
                        ),
                        child: UText(
                          widget.configs[i].tabTitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _tab == i ? Colors.white : AppColors.primaryTextOffWhite,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
        : const SizedBox.shrink();

    return HealthScaffold(
      title: widget.title,
      nav: true,
      bottom: all.isEmpty && _docQuery.isEmpty
          ? null
          : PrimaryButton(label: cfg.addLabel, icon: UlvenikIcons.add, onPressed: _openForm),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          tabs,
          if (cfg.area == 'document' && _store.logs(widget.dogName, 'document').isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _docQuery = v),
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                    decoration: healthDecoration('Search documents...'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: _docNewestFirst ? 'Newest first' : 'Oldest first',
                  onPressed: () => setState(() => _docNewestFirst = !_docNewestFirst),
                  icon: Icon(_docNewestFirst ? Icons.arrow_downward : Icons.arrow_upward, color: kHealthGreen),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (all.isEmpty)
            EmptyState(
              icon: cfg.icon,
              iconWidget: cfg.iconBuilder != null ? cfg.iconBuilder!(36) : null,
              title: cfg.emptyTitle,
              message: cfg.emptyMessage,
              actionLabel: cfg.addLabel,
              onAction: _openForm,
            )
          else
            for (final s in cfg.sections)
              if (buckets[s]!.isNotEmpty) ...[
                SectionLabel(s.title),
                for (final l in (s.soonestFirst ? (buckets[s]!.reversed.toList()) : buckets[s]!)) _tile(l, s),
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

    String detailTitle = cfg.noun;
    if (cfg.area == 'allergy') {
      detailTitle = l.fields['Record Type'] == 'Medical Condition' ? 'Medical Condition' : 'Allergy / Sensitivity';
    } else if (cfg.area == 'spayneuter') {
      detailTitle = l.fields['Procedure Type'] == 'Neuter' ? 'Neutering' : 'Spaying';
    }
    final linkedRem = (l.fields['_reminderId'] ?? '').isEmpty
        ? null
        : _store.reminders(widget.dogName).where((r) => r.id == l.fields['_reminderId']).firstOrNull;

    Future<void> deleteRecord() async {
      final msg = cfg.area == 'injury'
          ? 'Deleting this injury will keep any linked rehabilitation records, and simply remove their link to this injury.'
          : 'This record will be permanently deleted.';
      final ok = await confirmDelete(context,
          title: cfg.area == 'injury' ? 'Delete injury?' : 'Delete record?', message: msg);
      if (!ok || !context.mounted) return;
      final rid = l.fields['_reminderId'];
      if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
      MediaStore.instance.unlinkRecord(widget.dogName, 'health:${l.id}');
      _store.deleteLog(widget.dogName, l.id);
      AppSnackbar.show(context, message: 'Record deleted', type: SnackbarType.success);
      Navigator.pop(context);
    }

    Future<void> promptCompleteMed() async {
      DateTime doneDate = DateTime.now();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlg) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            backgroundColor: AppColors.cardsCarbon,
            title: UText('Mark Medication Completed', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FieldLabel('Completion Date'),
              DateField(value: doneDate, allowFuture: false, onChanged: (d) => setDlg(() => doneDate = d)),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlg, false), child: const UText('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(dlg, true),
                  child: UText('Mark Completed', style: TextStyle(color: kHealthGreen))),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      l.fields['Status'] = 'Completed';
      l.fields['End Date'] = doneDate.toIso8601String().substring(0, 10);
      final rid = l.fields.remove('_reminderId');
      if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
      _store.saveLog(widget.dogName, l);
      AppSnackbar.show(context, message: 'Medication marked as completed', type: SnackbarType.success);
    }

    Future<void> promptCompleteRehab() async {
      final hasNext = (l.fields['Next Appointment'] ?? '').isNotEmpty || linkedRem != null;
      bool cancelFollowUp = true;
      if (hasNext) {
        final choice = await showDialog<bool>(
          context: context,
          builder: (dlg) => StatefulBuilder(
            builder: (ctx, setDlg) => AlertDialog(
              backgroundColor: AppColors.cardsCarbon,
              title: UText('Complete Rehabilitation', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText('Would you like to cancel any upcoming linked follow-up appointment/reminder?',
                    style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                const SizedBox(height: 10),
                ChoiceRow(
                  options: const ['Cancel Follow-up', 'Keep Follow-up'],
                  value: cancelFollowUp ? 'Cancel Follow-up' : 'Keep Follow-up',
                  onChanged: (v) => setDlg(() => cancelFollowUp = v == 'Cancel Follow-up'),
                ),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dlg, null), child: const UText('Back')),
                TextButton(
                    onPressed: () => Navigator.pop(dlg, cancelFollowUp),
                    child: UText('Complete', style: TextStyle(color: kHealthGreen))),
              ],
            ),
          ),
        );
        if (choice == null || !mounted) return;
        cancelFollowUp = choice;
      }
      l.fields['Status'] = 'Completed';
      if (cancelFollowUp) {
        l.fields.remove('Next Appointment');
        l.fields.remove('Next Appointment Time');
        final rid = l.fields.remove('_reminderId');
        if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
      }
      _store.saveLog(widget.dogName, l);
      AppSnackbar.show(context, message: 'Rehabilitation marked as completed', type: SnackbarType.success);
    }

    Future<void> promptCompleteVet() async {
      DateTime actualDate = l.date;
      final diagCtrl = TextEditingController(text: l.fields['Diagnosis / Findings'] ?? '');
      final treatCtrl = TextEditingController(text: l.fields['Treatment / Recommendations'] ?? '');
      DateTime? followUp = _parse(l.fields['Follow-up Date']);
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlg) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            backgroundColor: AppColors.cardsCarbon,
            title: UText('Complete Vet Visit', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('Actual Visit Date'),
                DateField(value: actualDate, allowFuture: false, onChanged: (d) => setDlg(() => actualDate = d)),
                const FieldLabel('Diagnosis / Findings (Optional)'),
                TextField(
                    controller: diagCtrl,
                    minLines: 2,
                    maxLines: 3,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                    decoration: healthDecoration('Optional findings')),
                const FieldLabel('Treatment / Recommendations (Optional)'),
                TextField(
                    controller: treatCtrl,
                    minLines: 2,
                    maxLines: 3,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                    decoration: healthDecoration('Optional treatment')),
                const FieldLabel('Follow-up Date (Optional)'),
                DateField(value: followUp, onChanged: (d) => setDlg(() => followUp = d)),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlg, false), child: const UText('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(dlg, true),
                  child: UText('Mark Completed', style: TextStyle(color: kHealthGreen))),
            ],
          ),
        ),
      );
      if (ok == true && mounted) {
        if (followUp != null && followUp!.isBefore(DateTime(actualDate.year, actualDate.month, actualDate.day))) {
          AppSnackbar.show(context,
              message: 'Follow-up date cannot be earlier than visit date.', type: SnackbarType.error);
          diagCtrl.dispose();
          treatCtrl.dispose();
          return;
        }
        l.date = actualDate;
        l.fields['Status'] = 'Completed';
        if (diagCtrl.text.trim().isNotEmpty) l.fields['Diagnosis / Findings'] = diagCtrl.text.trim();
        if (treatCtrl.text.trim().isNotEmpty) l.fields['Treatment / Recommendations'] = treatCtrl.text.trim();
        if (followUp != null) l.fields['Follow-up Date'] = followUp!.toIso8601String().substring(0, 10);
        final rid = l.fields.remove('_reminderId');
        if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
        _store.saveLog(widget.dogName, l);
        AppSnackbar.show(context, message: 'Vet visit marked completed', type: SnackbarType.success);
      }
      diagCtrl.dispose();
      treatCtrl.dispose();
    }

    Future<void> promptRescheduleVet() async {
      DateTime newDate = l.date;
      TimeOfDay? newTime;
      final tStr = l.fields['Appointment Time'] ?? '';
      if (tStr.contains(':')) {
        final p = tStr.split(':');
        newTime = TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: int.tryParse(p[1]) ?? 0);
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlg) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            backgroundColor: AppColors.cardsCarbon,
            title: UText('Reschedule Appointment', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FieldLabel('New Date'),
              DateField(value: newDate, onChanged: (d) => setDlg(() => newDate = d)),
              const FieldLabel('New Time (Optional)'),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await pickTime24(ctx, newTime ?? TimeOfDay.now());
                  if (picked != null) setDlg(() => newTime = picked);
                },
                icon: Icon(Icons.access_time, size: 16, color: kHealthGreen),
                label: UText(newTime == null
                    ? 'Select time'
                    : '${newTime!.hour.toString().padLeft(2, '0')}:${newTime!.minute.toString().padLeft(2, '0')}'),
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlg, false), child: const UText('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(dlg, true),
                  child: UText('Reschedule', style: TextStyle(color: kHealthGreen))),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      l.date = newDate;
      l.fields['Status'] = 'Scheduled';
      if (newTime != null) {
        final hhmm = '${newTime!.hour.toString().padLeft(2, '0')}:${newTime!.minute.toString().padLeft(2, '0')}';
        l.fields['Appointment Time'] = hhmm;
      }
      if (linkedRem != null) {
        linkedRem.due = newTime == null
            ? newDate
            : DateTime(newDate.year, newDate.month, newDate.day, newTime!.hour, newTime!.minute);
        linkedRem.hasTime = newTime != null;
        if (newTime != null) {
          linkedRem.reminderTimes = [
            '${newTime!.hour.toString().padLeft(2, '0')}:${newTime!.minute.toString().padLeft(2, '0')}'
          ];
        }
        _store.saveReminder(widget.dogName, linkedRem);
      }
      _store.saveLog(widget.dogName, l);
      AppSnackbar.show(context, message: 'Appointment rescheduled', type: SnackbarType.success);
    }

    final extraActions = <PopupMenuEntry<String>>[
      PopupMenuItem(value: 'edit', child: UText('Edit Record', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'medication' && l.fields['Status'] != 'Completed')
        PopupMenuItem(
            value: 'complete_med',
            child: UText('Mark as Completed', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'medication' && l.fields['Status'] == 'Completed')
        PopupMenuItem(
            value: 'reactivate_med',
            child: UText('Reactivate Medication', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'supplement' && l.fields['Status'] != 'Discontinued')
        PopupMenuItem(
            value: 'discontinue_sup',
            child: UText('Discontinue Supplement', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'supplement' && l.fields['Status'] == 'Discontinued')
        PopupMenuItem(
            value: 'reactivate_sup',
            child: UText('Reactivate Supplement', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'vet' && l.fields['Status'] != 'Completed' && l.fields['Status'] != 'Cancelled') ...[
        PopupMenuItem(
            value: 'reschedule_vet',
            child: UText('Reschedule Appointment', style: TextStyle(color: AppColors.primaryTextOffWhite))),
        PopupMenuItem(
            value: 'cancel_vet',
            child: UText('Cancel Appointment', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      ],
      if (cfg.area == 'allergy' && l.fields['Status'] != 'Resolved')
        PopupMenuItem(
            value: 'resolve_allergy',
            child: UText('Mark Resolved', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'allergy' && l.fields['Status'] == 'Resolved')
        PopupMenuItem(
            value: 'reactivate_allergy',
            child: UText('Reactivate', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'rehab' && l.fields['Status'] != 'Completed')
        PopupMenuItem(
            value: 'complete_rehab',
            child: UText('Mark Completed', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      if (cfg.area == 'heat' && (l.fields['Cycle End Date'] ?? '').isEmpty)
        PopupMenuItem(
            value: 'end_heat', child: UText('End Season', style: TextStyle(color: AppColors.primaryTextOffWhite))),
      PopupMenuItem(
          value: 'delete', child: UText('Delete Record', style: TextStyle(color: AppColors.destructiveText))),
    ];

    return HealthScaffold(
      title: detailTitle,
      nav: true,
      actions: [
        PopupMenuButton<String>(
          color: AppColors.cardsCarbon,
          icon: Icon(Icons.more_vert, color: AppColors.primaryTextOffWhite),
          onSelected: (v) async {
            if (v == 'edit') {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => _LogForm(dogName: widget.dogName, config: cfg, entry: l)),
              );
            } else if (v == 'delete') {
              await deleteRecord();
            } else if (v == 'complete_med') {
              await promptCompleteMed();
            } else if (v == 'reactivate_med') {
              l.fields['Status'] = 'Active';
              l.fields.remove('End Date');
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Medication reactivated', type: SnackbarType.success);
            } else if (v == 'discontinue_sup') {
              l.fields['Status'] = 'Discontinued';
              l.fields['End Date'] = DateTime.now().toIso8601String().substring(0, 10);
              final rid = l.fields.remove('_reminderId');
              if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Supplement discontinued', type: SnackbarType.success);
            } else if (v == 'reactivate_sup') {
              l.fields['Status'] = 'Active';
              l.fields.remove('End Date');
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Supplement reactivated', type: SnackbarType.success);
            } else if (v == 'reschedule_vet') {
              await promptRescheduleVet();
            } else if (v == 'cancel_vet') {
              l.fields['Status'] = 'Cancelled';
              final rid = l.fields.remove('_reminderId');
              if (rid != null && rid.isNotEmpty) _store.deleteReminder(widget.dogName, rid);
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Appointment cancelled', type: SnackbarType.success);
            } else if (v == 'resolve_allergy') {
              l.fields['Status'] = 'Resolved';
              l.fields['Date Resolved'] = DateTime.now().toIso8601String().substring(0, 10);
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Marked as resolved', type: SnackbarType.success);
            } else if (v == 'reactivate_allergy') {
              l.fields['Status'] = 'Active';
              l.fields.remove('Date Resolved');
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Reactivated', type: SnackbarType.success);
            } else if (v == 'complete_rehab') {
              await promptCompleteRehab();
            } else if (v == 'end_heat') {
              l.fields['Cycle End Date'] = DateTime.now().toIso8601String().substring(0, 10);
              _store.saveLog(widget.dogName, l);
              AppSnackbar.show(context, message: 'Heat cycle ended', type: SnackbarType.success);
            }
          },
          itemBuilder: (_) => extraActions,
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          HealthCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (l.title.isNotEmpty) row(cfg.nameLabel ?? 'Name', l.title),
              row(cfg.dateLabel, fmtDate(l.date)),
              if (cfg.area == 'supplement' && (l.fields['End Date'] ?? '').isEmpty)
                row('Course', 'Ongoing'),
              if (cfg.area == 'allergy' && (l.fields['Severity'] ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      UText('Severity: ', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: (l.fields['Severity'] == 'Severe'
                                  ? Colors.redAccent
                                  : (l.fields['Severity'] == 'Moderate' ? Colors.amber : kHealthGreen))
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: UText(
                          l.fields['Severity']!,
                          style: TextStyle(
                            color: l.fields['Severity'] == 'Severe'
                                ? Colors.redAccent
                                : (l.fields['Severity'] == 'Moderate' ? Colors.amber : kHealthGreen),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              for (final f in cfg.fields)
                if ((l.fields[f.label] ?? '').isNotEmpty && !(cfg.area == 'allergy' && f.label == 'Severity'))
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
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final rawId in l.fields[f.label]!.split('|').where((e) => e.isNotEmpty))
                              Builder(builder: (_) {
                                final target = HealthStore.instance
                                    .allLogs(widget.dogName)
                                    .where((x) => x.id == rawId || x.title == rawId)
                                    .firstOrNull;
                                if (target == null) {
                                  return UText(rawId,
                                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5));
                                }
                                final tCfg = allHealthConfigs.where((c) => c.area == target.area).firstOrNull;
                                final tLabel = target.title.isNotEmpty
                                    ? target.title
                                    : '${tCfg?.noun ?? target.area} · ${fmtDate(target.date)}';
                                return ActionChip(
                                  avatar: tCfg?.iconWidget(size: 15) ??
                                      Icon(Icons.link, size: 15, color: AppColors.accentMint),
                                  label: UText('$tLabel (${fmtDate(target.date)})',
                                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                                  backgroundColor: AppColors.surfaceElevated,
                                  side: BorderSide(color: AppColors.cardBorder),
                                  onPressed: tCfg == null
                                      ? null
                                      : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) => healthLogDetails(widget.dogName, tCfg, target.id)),
                                          ),
                                );
                              }),
                          ],
                        ),
                      ]),
                    )
                  else
                    row(
                      f.label,
                      switch (f.type) {
                        LogFieldType.date => fmtDate(_parse(l.fields[f.label])!),
                        _ => (cfg.area == 'allergy' &&
                                f.label == 'Veterinary Confirmation' &&
                                l.fields[f.label] == 'Not confirmed')
                            ? 'Suspected (Not confirmed)'
                            : l.fields[f.label]!,
                      },
                    ),
              if (linkedRem != null)
                row('Linked Reminder', '${linkedRem.title} · ${fmtDate(linkedRem.due)} · ${linkedRem.scheduleSummary}'),
              if (l.notes.isNotEmpty) row('Notes', l.notes),
            ]),
          ),
          Builder(builder: (_) {
            final allReverse = <HealthLog>[
              for (final other in HealthStore.instance.allLogs(widget.dogName))
                if (other.id != l.id &&
                    (other.fields.values.any((v) => v == l.id || v.split('|').contains(l.id)) ||
                        (cfg.area == 'spayneuter' &&
                            (other.area == 'heat' ||
                                other.area == 'mating' ||
                                other.area == 'pregnancy' ||
                                other.area == 'whelping' ||
                                other.area == 'male') &&
                            !other.date.isAfter(l.date))))
                  other,
            ];
            final reverseDocs = allReverse.where((x) => x.area == 'document').toList();
            final reverseOther = allReverse.where((x) => x.area != 'document').toList();
            if (reverseDocs.isEmpty && reverseOther.isEmpty) return const SizedBox.shrink();
            Widget buildChipGroup(String heading, List<HealthLog> items) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 18),
                    SectionLabel(heading),
                    HealthCard(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final r in items)
                            Builder(builder: (_) {
                              final rCfg = allHealthConfigs.where((c) => c.area == r.area).firstOrNull;
                              final rLabel = r.title.isNotEmpty
                                  ? r.title
                                  : '${rCfg?.noun ?? r.area} · ${fmtDate(r.date)}';
                              return ActionChip(
                                avatar: rCfg?.iconWidget(size: 15) ??
                                    Icon(Icons.link, size: 15, color: AppColors.accentMint),
                                label: UText(rLabel,
                                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                                backgroundColor: AppColors.surfaceElevated,
                                side: BorderSide(color: AppColors.cardBorder),
                                onPressed: rCfg == null
                                    ? null
                                    : () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) => healthLogDetails(widget.dogName, rCfg, r.id)),
                                        ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (reverseOther.isNotEmpty)
                  buildChipGroup(
                      cfg.area == 'spayneuter' ? 'Prior Breeding History' : 'Linked Records', reverseOther),
                if (reverseDocs.isNotEmpty) buildChipGroup('Linked Documents', reverseDocs),
              ],
            );
          }),
          if (cfg.area == 'injury') ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (l.fields['Status'] != 'Recovering')
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        l.fields['Status'] = 'Recovering';
                        l.fields['Status Date'] = DateTime.now().toIso8601String().substring(0, 10);
                        _store.saveLog(widget.dogName, l);
                        AppSnackbar.show(context, message: 'Injury marked Recovering', type: SnackbarType.success);
                      },
                      style: OutlinedButton.styleFrom(
                          foregroundColor: kHealthGreen,
                          side: BorderSide(color: kHealthGreen),
                          minimumSize: const Size(0, 44)),
                      child: const UText('Mark Recovering'),
                    ),
                  ),
                if (l.fields['Status'] != 'Recovering' && l.fields['Status'] != 'Resolved')
                  const SizedBox(width: 10),
                if (l.fields['Status'] != 'Resolved')
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        l.fields['Status'] = 'Resolved';
                        l.fields['Status Date'] = DateTime.now().toIso8601String().substring(0, 10);
                        _store.saveLog(widget.dogName, l);
                        AppSnackbar.show(context, message: 'Injury marked Resolved', type: SnackbarType.success);
                      },
                      style: OutlinedButton.styleFrom(
                          foregroundColor: kHealthGreen,
                          side: BorderSide(color: kHealthGreen),
                          minimumSize: const Size(0, 44)),
                      child: const UText('Mark Resolved'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Add Rehabilitation',
              icon: UlvenikIcons.add,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _LogForm(
                    dogName: widget.dogName,
                    config: rehabConfig,
                    initialFields: {'Linked Injury': l.id},
                  ),
                ),
              ),
            ),
          ],
          if (cfg.area == 'vet' && l.fields['Status'] != 'Completed' && l.fields['Status'] != 'Cancelled') ...[
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Mark Completed',
              onPressed: promptCompleteVet,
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
  final Map<String, String>? initialFields;
  const _LogForm({required this.dogName, required this.config, this.entry, this.initialFields});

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
        f.label: TextEditingController(text: widget.entry?.fields[f.label] ?? widget.initialFields?[f.label] ?? ''),
  };
  late final Map<String, String> _other = {
    for (final f in widget.config.fields)
      if (!_text.containsKey(f.label))
        f.label: widget.entry?.fields[f.label] ??
            widget.initialFields?[f.label] ??
            (widget.entry == null && f.label == 'Status' && widget.config.defaultStatus != null
                ? widget.config.defaultStatus!
                : (widget.entry == null && widget.config.area == 'male' && f.label == 'Pregnancy Confirmed'
                    ? 'Unknown'
                    : (widget.entry == null && widget.config.area == 'spayneuter' && f.label == 'Procedure Type' && f.options.isNotEmpty
                        ? f.options.first
                        : ''))),
  };
  late bool _remind = (widget.entry?.fields['_reminderId'] ?? '').isNotEmpty;
  DateTime? _remDate;
  List<String> _remTimes = [];
  String _remRepeat = 'None';
  int _remCustomInterval = 1;
  String _remCustomUnit = 'Days';
  List<int> _remCustomWeekdays = [];
  DateTime? _remEndDate;
  String? _remEndDateError;
  bool _remNotifyOn = false;
  String _remNotifyChoice = 'At Scheduled Time';
  int _remCustomNotifyAmount = 15;
  String _remCustomNotifyUnit = 'Minutes';
  String? _remCustomNotifyError;

  // Structured Titre pairs (Disease + Result) & Rehab duration (hours + mins) & Dose units
  final List<(TextEditingController, TextEditingController)> _titrePairs = [];
  late final TextEditingController _rehabHours = TextEditingController();
  late final TextEditingController _rehabMins = TextEditingController();
  final Map<String, String> _fieldUnits = {};
  final List<MediaItem> _linkedLibraryMedia = [];

  @override
  void initState() {
    super.initState();
    final rid = widget.entry?.fields['_reminderId'] ?? '';
    if (rid.isNotEmpty) {
      final existing = HealthStore.instance.reminders(widget.dogName).where((r) => r.id == rid).firstOrNull;
      if (existing != null) {
        _remDate = DateTime(existing.due.year, existing.due.month, existing.due.day);
        _remTimes = List<String>.from(existing.reminderTimes);
        _remRepeat = existing.repeat;
        _remCustomInterval = existing.customInterval;
        _remCustomUnit = existing.customUnit;
        _remCustomWeekdays = List<int>.from(existing.customWeekdays);
        _remEndDate = existing.repeatEndDate;
        _remNotifyOn = existing.notify != null;
        _remNotifyChoice = existing.notify ?? 'At Scheduled Time';
        _remCustomNotifyAmount = existing.customNotifyAmount ?? 15;
        _remCustomNotifyUnit = existing.customNotifyUnit ?? 'Minutes';
      }
    }
    if (widget.config.area == 'titre') {
      final diseases = (widget.entry?.title ?? '').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      final results = (widget.entry?.fields['Test Results'] ?? '').split(';').map((s) => s.trim()).toList();
      if (diseases.isEmpty) {
        _titrePairs.add((TextEditingController(), TextEditingController()));
      } else {
        for (var i = 0; i < diseases.length; i++) {
          var res = i < results.length ? results[i] : '';
          if (res.startsWith('${diseases[i]}:')) res = res.substring(diseases[i].length + 1).trim();
          _titrePairs.add((TextEditingController(text: diseases[i]), TextEditingController(text: res)));
        }
      }
    }
    if (widget.config.area == 'rehab') {
      final rawDur = widget.entry?.fields['Duration'] ?? '';
      final hMatch = RegExp(r'(\d+)\s*h').firstMatch(rawDur);
      final mMatch = RegExp(r'(\d+)\s*m').firstMatch(rawDur);
      if (hMatch != null) _rehabHours.text = hMatch.group(1)!;
      if (mMatch != null) _rehabMins.text = mMatch.group(1)!;
      if (hMatch == null && mMatch == null && rawDur.isNotEmpty) {
        final digits = RegExp(r'-?\d+').firstMatch(rawDur)?.group(0);
        if (digits != null) _rehabMins.text = digits;
      }
    }
    for (final f in widget.config.fields) {
      if (f.unitOptions.isNotEmpty) {
        final raw = widget.entry?.fields[f.label] ?? '';
        var matchedUnit = f.unitOptions.first;
        for (final u in f.unitOptions) {
          if (raw.endsWith(' $u')) {
            matchedUnit = u;
            _text[f.label]?.text = raw.substring(0, raw.length - u.length - 1).trim();
            break;
          }
        }
        _fieldUnits[f.label] = matchedUnit;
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
    _rehabHours.dispose();
    _rehabMins.dispose();
    for (final p in _titrePairs) {
      p.$1.dispose();
      p.$2.dispose();
    }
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

  Future<void> _save() async {
    final cfg = widget.config;
    if (_saving) return;
    _errors.clear();
    if (cfg.area == 'titre') {
      final validPairs = _titrePairs.where((p) => p.$1.text.trim().isNotEmpty).toList();
      if (validPairs.isEmpty) {
        setState(() => _nameError = 'Please enter at least one disease tested.');
        return;
      }
      if (validPairs.any((p) => p.$2.text.trim().isEmpty)) {
        setState(() => _errors.add('Test Results'));
        AppSnackbar.show(context, message: 'Please enter a test result for each disease.', type: SnackbarType.error);
        return;
      }
      _name.text = validPairs.map((p) => p.$1.text.trim()).join(', ');
      _text['Test Results']?.text = validPairs.map((p) => '${p.$1.text.trim()}: ${p.$2.text.trim()}').join('; ');
    }
    if (cfg.area == 'rehab') {
      final hStr = _rehabHours.text.trim();
      final mStr = _rehabMins.text.trim();
      if (hStr.isNotEmpty || mStr.isNotEmpty) {
        final h = hStr.isEmpty ? 0 : (int.tryParse(hStr) ?? -1);
        final m = mStr.isEmpty ? 0 : (int.tryParse(mStr) ?? -1);
        if (h < 0 || m < 0 || (h == 0 && m == 0)) {
          AppSnackbar.show(context,
              title: 'Invalid Duration',
              message: 'Duration must be a positive number of hours or minutes.',
              type: SnackbarType.error);
          return;
        }
        final parts = [if (h > 0) '${h}h', if (m > 0) '${m}m'];
        _text['Duration']?.text = parts.join(' ');
      }
    }
    for (final f in cfg.fields) {
      if (f.required && _value(f).isEmpty) _errors.add(f.label);
    }
    final nameBad = cfg.nameLabel != null && _name.text.trim().isEmpty;
    if (nameBad || _errors.isNotEmpty) {
      setState(() => _nameError = nameBad ? 'Please enter a ${cfg.nameLabel!.toLowerCase()}.' : null);
      return;
    }
    if (_date == null) return;
    final mainDay = DateTime(_date!.year, _date!.month, _date!.day);
    if (!cfg.allowFutureMainDate && mainDay.isAfter(_today())) {
      AppSnackbar.show(context,
          title: 'Invalid Date',
          message: '${cfg.dateLabel} cannot be in the future.',
          type: SnackbarType.error);
      return;
    }
    // Chronology checks against main date
    for (final fLabel in [
      'Next Due Date',
      'Next Test Date',
      'End Date',
      'Follow-up Date',
      'Next Appointment',
      'Cycle End Date',
    ]) {
      final d = _parse(_other[fLabel]);
      if (d != null && DateTime(d.year, d.month, d.day).isBefore(mainDay)) {
        AppSnackbar.show(context,
            title: 'Invalid Date',
            message: '$fLabel cannot be earlier than ${cfg.dateLabel}.',
            type: SnackbarType.error);
        return;
      }
    }
    if (cfg.area == 'whelping') {
      final err = _validateWhelpingCounts(_value);
      if (err != null) {
        AppSnackbar.show(context, title: 'Invalid Counts', message: err, type: SnackbarType.error);
        return;
      }
      final linkedPregId = _other['Linked Pregnancy'] ?? '';
      if (linkedPregId.isNotEmpty) {
        final preg = HealthStore.instance.logs(widget.dogName, 'pregnancy').where((p) => p.id == linkedPregId).firstOrNull;
        if (preg != null && mainDay.isBefore(DateTime(preg.date.year, preg.date.month, preg.date.day))) {
          AppSnackbar.show(context,
              title: 'Invalid Date',
              message: 'Whelping date cannot be earlier than the linked pregnancy start date.',
              type: SnackbarType.error);
          return;
        }
        final dup = HealthStore.instance
            .logs(widget.dogName, 'whelping')
            .where((w) => w.id != widget.entry?.id && w.fields['Linked Pregnancy'] == linkedPregId)
            .firstOrNull;
        if (dup != null) {
          AppSnackbar.show(context,
              title: 'Duplicate Litter',
              message: 'A whelping record already exists for this pregnancy.',
              type: SnackbarType.error);
          return;
        }
      }
    }
    // Validate inline reminder end date & custom notify before saving.
    final remStart = _remDate ?? _date;
    if (_remind && _remRepeat != 'None' && remStart != null && _remEndDate != null) {
      final sDay = DateTime(remStart.year, remStart.month, remStart.day);
      final eDay = DateTime(_remEndDate!.year, _remEndDate!.month, _remEndDate!.day);
      if (eDay.isBefore(sDay)) {
        setState(() => _remEndDateError = 'End date cannot be earlier than reminder start date.');
        return;
      }
    }
    if (_remind && _remNotifyOn && _remNotifyChoice == 'Custom' && _remCustomNotifyAmount <= 0) {
      setState(() => _remCustomNotifyError = 'Enter > 0');
      return;
    }
    _saving = true;
    final store = HealthStore.instance;
    final logId = widget.entry?.id ?? store.newId();
    final fields = <String, String>{
      for (final e in _text.entries)
        e.key: (e.value.text.trim().isNotEmpty && _fieldUnits.containsKey(e.key))
            ? '${e.value.text.trim()} ${_fieldUnits[e.key]}'
            : e.value.text.trim(),
      ..._other,
    };
    // keep internal data (dose history, reminder link, completed vet status) when editing
    for (final k in ['_doses', '_reminderId']) {
      final v = widget.entry?.fields[k];
      if (v != null) fields[k] = v;
    }
    if (cfg.area == 'vet' && (widget.entry?.fields['Status'] ?? '').isNotEmpty && (fields['Status'] ?? '').isEmpty) {
      fields['Status'] = widget.entry!.fields['Status']!;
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
    bool remHasTime = _remTimes.isNotEmpty || (due != null && (due.hour != 0 || due.minute != 0));
    if (due != null && _remTimes.isNotEmpty) {
      final p = _remTimes.first.split(':');
      final hh = int.tryParse(p[0]) ?? 0;
      final mm = p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0;
      due = DateTime(due.year, due.month, due.day, hh, mm);
    }
    var reminderId = widget.entry?.fields['_reminderId'] ?? '';
    final status = fields['Status'] ?? '';
    final isResolvedStatus = status == 'Completed' ||
        status == 'Discontinued' ||
        status == 'Resolved' ||
        status == 'Unsuccessful';
    if (_remind && due != null && !isResolvedStatus) {
      reminderId = reminderId.isEmpty ? store.newId() : reminderId;
      final reminderTitle = switch (cfg.area) {
        'heat' => 'Next Expected Season',
        'pregnancy' => 'Expected Whelping Date',
        _ => title.isNotEmpty ? title : cfg.noun,
      };
      final courseEnd = _remEndDate ?? _parse(fields['End Date']);
      store.saveReminder(
        widget.dogName,
        HealthReminder(
          id: reminderId,
          title: reminderTitle,
          due: due,
          hasTime: remHasTime,
          reminderTimes: _remTimes,
          type: cfg.reminderType,
          repeat: _remRepeat,
          repeatEndDate: _remRepeat == 'None' ? null : courseEnd,
          customInterval: _remCustomInterval,
          customUnit: _remCustomUnit,
          customWeekdays: _remCustomWeekdays,
          linkedRecord: title.isNotEmpty ? title : cfg.tabTitle,
          linkedRecordId: logId,
          notify: _remNotifyOn ? _remNotifyChoice : null,
          customNotifyAmount: (_remNotifyOn && _remNotifyChoice == 'Custom') ? _remCustomNotifyAmount : null,
          customNotifyUnit: (_remNotifyOn && _remNotifyChoice == 'Custom') ? _remCustomNotifyUnit : null,
        ),
      );
      fields['_reminderId'] = reminderId;
    } else if (reminderId.isNotEmpty) {
      store.deleteReminder(widget.dogName, reminderId);
      fields.remove('_reminderId');
    }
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
    for (final item in _linkedLibraryMedia) {
      MediaStore.instance.link(item, MediaLinks.health(widget.dogName, cfg, logId));
    }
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
    if (cfg.area == 'spayneuter') {
      final proc = fields['Procedure Type'] ?? 'Spay';
      final newStatus = proc == 'Neuter' ? 'Neutered' : 'Spayed';
      if (proc == 'Spay') {
        final heatRems = store
            .reminders(widget.dogName)
            .where((r) => !r.completed && r.type == ReminderType.reproductiveHealth)
            .toList();
        if (heatRems.isNotEmpty && mounted) {
          final cancelHeat = await showDialog<bool>(
            context: context,
            builder: (dlg) => AlertDialog(
              backgroundColor: AppColors.cardsCarbon,
              title: UText('Cancel Future Season Reminders?',
                  style: TextStyle(color: AppColors.primaryTextOffWhite)),
              content: UText(
                'Spaying has been recorded. Cancel ${heatRems.length} future heat/season reminder(s) while keeping history?',
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dlg, false), child: const UText('Keep')),
                TextButton(
                    onPressed: () => Navigator.pop(dlg, true),
                    child: UText('Cancel Reminders', style: TextStyle(color: kHealthGreen))),
              ],
            ),
          );
          if (cancelHeat == true) {
            for (final hr in heatRems) {
              store.deleteReminder(widget.dogName, hr.id);
            }
          }
        }
      }
      if (mounted) {
        final updateDog = await showDialog<bool>(
          context: context,
          builder: (dlg) => AlertDialog(
            backgroundColor: AppColors.cardsCarbon,
            title: UText('Update Dog Profile Status?', style: TextStyle(color: AppColors.primaryTextOffWhite)),
            content: UText(
              'Set ${widget.dogName}’s reproductive status to $newStatus?',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlg, false), child: const UText('No')),
              TextButton(
                  onPressed: () => Navigator.pop(dlg, true),
                  child: UText('Update', style: TextStyle(color: kHealthGreen))),
            ],
          ),
        );
        if (updateDog == true) {
          DogsStore.instance.setReproductiveStatus(widget.dogName, newStatus, date: _date);
        }
      }
    }
    if (!mounted) return;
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

  Future<void> _pickFromMediaLibrary(LogField f) async {
    final pool = MediaStore.instance.items(widget.dogName);
    if (pool.isEmpty) {
      AppSnackbar.show(context,
          message: 'No existing items in Media Library for ${widget.dogName}.', type: SnackbarType.info);
      return;
    }
    final qCtrl = TextEditingController();
    final picked = await showModalBottomSheet<MediaItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = qCtrl.text.trim().toLowerCase();
          final filtered = pool.where((m) => q.isEmpty || m.displayTitle.toLowerCase().contains(q) || m.name.toLowerCase().contains(q)).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText('Select from Media Library',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                TextField(
                  controller: qCtrl,
                  onChanged: (_) => setSheet(() {}),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                  decoration: healthDecoration('Search media...'),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in filtered)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                              m.type == MediaType.photo
                                  ? Icons.image_outlined
                                  : (m.type == MediaType.video ? Icons.videocam_outlined : Icons.description_outlined),
                              color: kHealthGreen),
                          title: UText(m.displayTitle, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
                          subtitle: UText(fmtDate(m.mediaDate), style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                          onTap: () => Navigator.pop(ctx, m),
                        ),
                    ],
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
    qCtrl.dispose();
    if (picked != null && mounted) {
      if (!_linkedLibraryMedia.any((x) => x.id == picked.id)) {
        _linkedLibraryMedia.add(picked);
      }
      final names = {..._other[f.label]!.split('|').where((e) => e.isNotEmpty), picked.name};
      setState(() {
        _other[f.label] = names.join('|');
        _errors.remove(f.label);
      });
    }
  }

  Future<void> _openLinkPicker(LogField f, List<HealthLog> candidates) async {
    final qCtrl = TextEditingController();
    final selectedIds = _other[f.label]!.split('|').where((e) => e.isNotEmpty).toSet();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = qCtrl.text.trim().toLowerCase();
          final filtered = candidates.where((c) {
            if (q.isEmpty) return true;
            final cCfg = allHealthConfigs.where((x) => x.area == c.area).firstOrNull;
            final text = '${c.title} ${cCfg?.noun ?? c.area} ${fmtDate(c.date)}'.toLowerCase();
            return text.contains(q);
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText('Select ${f.label}',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                TextField(
                  controller: qCtrl,
                  onChanged: (_) => setSheet(() {}),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                  decoration: healthDecoration('Search by title, type or date...'),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      if (!f.required)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: UText('No link', style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
                          onTap: () {
                            selectedIds.clear();
                            setState(() => _other[f.label] = '');
                            Navigator.pop(ctx);
                          },
                        ),
                      for (final c in filtered)
                        Builder(builder: (_) {
                          final cCfg = allHealthConfigs.where((x) => x.area == c.area).firstOrNull;
                          final title = c.title.isNotEmpty ? c.title : (cCfg?.noun ?? c.area);
                          final sub = [
                            cCfg?.tabTitle ?? c.area,
                            fmtDate(c.date),
                            if ((c.fields['Body Area'] ?? '').isNotEmpty) c.fields['Body Area']!,
                            if ((c.fields['Status'] ?? '').isNotEmpty) c.fields['Status']!,
                          ].join(' · ');
                          final isSel = selectedIds.contains(c.id);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(isSel ? Icons.check_box : Icons.check_box_outline_blank,
                                color: isSel ? kHealthGreen : AppColors.secondaryTextStoneGrey),
                            title: UText(title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
                            subtitle: UText(sub, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                            onTap: () {
                              if (f.multiSelect) {
                                setSheet(() {
                                  if (isSel) {
                                    selectedIds.remove(c.id);
                                  } else {
                                    selectedIds.add(c.id);
                                  }
                                });
                                setState(() => _other[f.label] = selectedIds.join('|'));
                              } else {
                                setState(() {
                                  _other[f.label] = isSel ? '' : c.id;
                                  if (!isSel) {
                                    if (widget.config.area == 'pregnancy' && f.label == 'Linked Mating Record') {
                                      _date = c.date;
                                      final sire = c.fields['Sire Name'] ?? c.fields['Other Dog Name'] ?? '';
                                      final breed = c.fields['Sire Breed'] ?? c.fields['Other Dog Breed'] ?? '';
                                      if (sire.isNotEmpty) {
                                        _text['Sire']?.text = breed.isNotEmpty ? '$sire ($breed)' : sire;
                                      }
                                    }
                                    if (widget.config.area == 'whelping' && f.label == 'Linked Pregnancy') {
                                      final pSire = c.fields['Sire'] ?? '';
                                      if (pSire.isNotEmpty) {
                                        _text['Sire']?.text = pSire;
                                      } else {
                                        final matId = c.fields['Linked Mating Record'] ?? '';
                                        final mat = HealthStore.instance
                                            .logs(widget.dogName, 'mating')
                                            .where((m) => m.id == matId)
                                            .firstOrNull;
                                        if (mat != null) {
                                          final sName = mat.fields['Sire Name'] ?? mat.fields['Other Dog Name'] ?? '';
                                          final sBreed = mat.fields['Sire Breed'] ?? mat.fields['Other Dog Breed'] ?? '';
                                          if (sName.isNotEmpty) {
                                            _text['Sire']?.text = sBreed.isNotEmpty ? '$sName ($sBreed)' : sName;
                                          }
                                        }
                                      }
                                    }
                                  }
                                });
                                Navigator.pop(ctx);
                              }
                            },
                          );
                        }),
                    ],
                  ),
                ),
                if (f.multiSelect) ...[
                  const SizedBox(height: 10),
                  PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(ctx)),
                ],
              ]),
            ),
          );
        },
      ),
    );
    qCtrl.dispose();
  }

  Widget _input(LogField f) {
    final err = _errors.contains(f.label) ? 'This field is required.' : null;
    if (widget.config.area == 'rehab' && f.label == 'Duration') {
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _rehabHours,
              keyboardType: TextInputType.number,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Hours (e.g. 0)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _rehabMins,
              keyboardType: TextInputType.number,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Minutes (e.g. 30)'),
            ),
          ),
        ],
      );
    }
    if (widget.config.area == 'titre' && f.label == 'Test Results') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _titrePairs.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titrePairs[i].$1,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                      decoration: healthDecoration('Disease (e.g. Parvovirus)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _titrePairs[i].$2,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14),
                      decoration: healthDecoration('Lab result (e.g. 1:160)'),
                    ),
                  ),
                  if (_titrePairs.length > 1)
                    IconButton(
                      onPressed: () => setState(() {
                        final removed = _titrePairs.removeAt(i);
                        removed.$1.dispose();
                        removed.$2.dispose();
                      }),
                      icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                    ),
                ],
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => setState(() => _titrePairs.add((TextEditingController(), TextEditingController()))),
            icon: Icon(Icons.add, size: 18, color: kHealthGreen),
            label: UText('Add Disease & Result', style: TextStyle(color: kHealthGreen, fontSize: 13.5)),
            style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.cardBorder)),
          ),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(err, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
        ],
      );
    }
    if ((widget.config.area == 'heat' && f.label == 'Receptive to Mating Dates') ||
        (widget.config.area == 'mating' && f.label == 'Additional Mating Dates')) {
      final dates = (_text[f.label]?.text ?? '').split(', ').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final ds in dates)
            InputChip(
              label: UText(ds, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
              backgroundColor: AppColors.cardsCarbon,
              deleteIconColor: AppColors.secondaryTextStoneGrey,
              onDeleted: () => setState(() {
                dates.remove(ds);
                _text[f.label]?.text = dates.join(', ');
              }),
            ),
          ActionChip(
            avatar: Icon(Icons.calendar_today, size: 15, color: kHealthGreen),
            label: UText('Add Date', style: TextStyle(color: kHealthGreen, fontSize: 13)),
            backgroundColor: AppColors.cardsCarbon,
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _date ?? now,
                firstDate: DateTime(1990),
                lastDate: now,
              );
              if (picked != null) {
                final label = fmtDate(picked);
                if (!dates.contains(label)) {
                  setState(() {
                    dates.add(label);
                    _text[f.label]?.text = dates.join(', ');
                  });
                }
              }
            },
          ),
        ],
      );
    }
    if ((widget.config.area == 'mating' && f.label == 'Sire Name') ||
        (widget.config.area == 'male' && f.label == 'Dam Name')) {
      final wantSex = widget.config.area == 'mating' ? 'male' : 'female';
      final breedLabel = widget.config.area == 'mating' ? 'Sire Breed' : 'Dam Breed';
      final matchingDogs = DogsStore.instance.all.where((d) => d.sex.toLowerCase() == wantSex && d.name != widget.dogName).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (matchingDogs.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in matchingDogs)
                  ActionChip(
                    avatar: Icon(Icons.pets, size: 15, color: kHealthGreen),
                    label: UText('${d.name} (${d.breed})',
                        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5)),
                    backgroundColor: AppColors.cardsCarbon,
                    onPressed: () => setState(() {
                      _text[f.label]?.text = d.name;
                      if (d.breed.isNotEmpty) _text[breedLabel]?.text = d.breed;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _text[f.label],
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration(f.hint.isEmpty ? 'Enter name' : f.hint, error: err),
          ),
        ],
      );
    }
    switch (f.type) {
      case LogFieldType.date:
        return DateField(
          value: _parse(_other[f.label]),
          allowFuture: f.allowFutureDate,
          onChanged: (d) => setState(() {
            _other[f.label] = d.toIso8601String().substring(0, 10);
            _errors.remove(f.label);
            if (_remind && widget.config.reminderFrom == f.label) {
              _remDate = d;
            }
            if (_remind && f.label == 'End Date') {
              _remEndDate = d;
              _remEndDateError = null;
            }
          }),
        );
      case LogFieldType.time:
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final t = await pickTime24(context, TimeOfDay.now());
            if (t != null) {
              final hhmm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
              setState(() {
                _other[f.label] = hhmm;
                _errors.remove(f.label);
                if (_remind && widget.config.reminderFrom == '') {
                  _remTimes = [hhmm];
                }
              });
            }
          },
          child: InputDecorator(
            decoration: healthDecoration('Select time', error: err),
            child: Row(
              children: [
                Icon(Icons.access_time, size: 18, color: kHealthGreen),
                const SizedBox(width: 8),
                Expanded(
                  child: UText(_other[f.label]!.isEmpty ? 'Select time (optional)' : _other[f.label]!,
                      style: TextStyle(
                          color: _other[f.label]!.isEmpty
                              ? AppColors.secondaryTextStoneGrey
                              : AppColors.primaryTextOffWhite,
                          fontSize: 14.5)),
                ),
                if (_other[f.label]!.isNotEmpty)
                  GestureDetector(
                    onTap: () => setState(() => _other[f.label] = ''),
                    child: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                  ),
              ],
            ),
          ),
        );
      case LogFieldType.choice:
        final cur = _other[f.label]!;
        final isCustom = f.allowCustom && cur.isNotEmpty && !f.options.contains(cur);
        final displayOptions = f.allowCustom ? [...f.options, 'Other'] : f.options;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ChoiceRow(
            options: displayOptions,
            value: cur.isEmpty ? null : (isCustom ? 'Other' : cur),
            onChanged: (v) => setState(() {
              if (v == 'Other') {
                _other[f.label] = isCustom ? '' : 'Other';
              } else {
                _other[f.label] = cur == v && !f.required ? '' : v;
              }
              _errors.remove(f.label);
            }),
          ),
          if (f.allowCustom && (cur == 'Other' || isCustom)) ...[
            const SizedBox(height: 8),
            TextFormField(
              initialValue: cur == 'Other' ? '' : cur,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration('Specify ${f.label.toLowerCase()}'),
              onChanged: (txt) => _other[f.label] = txt.trim().isEmpty ? 'Other' : txt.trim(),
            ),
          ],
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
        final selIds = _other[f.label]!.split('|').where((e) => e.isNotEmpty).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: () => _openLinkPicker(f, candidates),
              icon: Icon(Icons.link, size: 18, color: kHealthGreen),
              label: UText(
                selIds.isEmpty
                    ? (f.multiSelect ? 'Select Linked Records' : 'Select ${f.label}')
                    : '${selIds.length} selected (Tap to change)',
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size(0, 44),
              ),
            ),
            if (selIds.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final id in selIds)
                    Builder(builder: (_) {
                      final c = candidates.where((x) => x.id == id || x.title == id).firstOrNull;
                      if (c == null) return const SizedBox.shrink();
                      final cCfg = allHealthConfigs.where((x) => x.area == c.area).firstOrNull;
                      final title = c.title.isNotEmpty ? c.title : (cCfg?.noun ?? c.area);
                      return InputChip(
                        label: UText('$title (${cCfg?.noun ?? c.area} · ${fmtDate(c.date)})',
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5)),
                        backgroundColor: AppColors.cardsCarbon,
                        deleteIconColor: AppColors.secondaryTextStoneGrey,
                        onDeleted: () => setState(() {
                          selIds.remove(id);
                          _other[f.label] = selIds.join('|');
                        }),
                      );
                    }),
                ],
              ),
            ],
          ],
        );
      case LogFieldType.files:
        final names = _other[f.label]!.split('|').where((e) => e.isNotEmpty).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _addFiles(f),
                icon: const Icon(Icons.attach_file, size: 18),
                label: UText(f.hint.isNotEmpty ? f.hint : 'Add File'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryTextOffWhite,
                    side: BorderSide(color: AppColors.cardBorder),
                    minimumSize: const Size(0, 44)),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickFromMediaLibrary(f),
                icon: Icon(Icons.photo_library_outlined, size: 18, color: kHealthGreen),
                label: const UText('Media Library'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryTextOffWhite,
                    side: BorderSide(color: AppColors.cardBorder),
                    minimumSize: const Size(0, 44)),
              ),
            ],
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
        if (f.unitOptions.isNotEmpty) {
          final curUnit = _fieldUnits[f.label] ?? f.unitOptions.first;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _text[f.label],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                decoration: healthDecoration(f.hint.isEmpty ? 'Amount' : f.hint, error: err),
              ),
              const SizedBox(height: 8),
              ChoiceRow(
                options: f.unitOptions,
                value: curUnit,
                onChanged: (v) => setState(() => _fieldUnits[f.label] = v),
              ),
            ],
          );
        }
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
    final showField = (LogField f) {
      if (cfg.area == 'allergy' && f.label == 'Date Resolved') {
        return _other['Status'] == 'Resolved';
      }
      if (cfg.area == 'male' &&
          const ['Litter Date', 'Total Puppies', 'Male Puppies', 'Female Puppies', 'Live Births', 'Stillbirths', 'Litter Outcome']
              .contains(f.label)) {
        return _other['Pregnancy Confirmed'] == 'Yes';
      }
      return true;
    };
    final orderedFields = cfg.area == 'allergy'
        ? cfg.fields.where((f) => f.label != 'Record Type').toList()
        : cfg.fields;
    final allergyTypeField = cfg.area == 'allergy'
        ? cfg.fields.where((f) => f.label == 'Record Type').firstOrNull
        : null;
    final nameHint = cfg.area == 'allergy'
        ? (_other['Record Type'] == 'Medical Condition' ? 'e.g. Hip dysplasia' : 'e.g. Chicken, pollen')
        : 'Enter ${cfg.nameLabel?.toLowerCase() ?? 'name'}';

    return HealthScaffold(
      title: widget.entry == null ? cfg.addLabel : 'Edit ${cfg.noun}',
      nav: true,
      bottom: PrimaryButton(label: cfg.saveLabel ?? 'Save', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (allergyTypeField != null) ...[
            FieldLabel(allergyTypeField.label, required: allergyTypeField.required),
            _input(allergyTypeField),
          ],
          if (cfg.nameLabel != null && cfg.area != 'titre') ...[
            FieldLabel(cfg.nameLabel!, required: true),
            TextField(
              controller: _name,
              onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
              decoration: healthDecoration(nameHint, error: _nameError),
            ),
          ],
          FieldLabel(cfg.dateLabel, required: true),
          DateField(
            value: _date,
            allowFuture: cfg.allowFutureMainDate,
            onChanged: (d) => setState(() {
              _date = d;
              if (_remind && cfg.reminderFrom == '') _remDate = d;
            }),
          ),
          for (final f in orderedFields)
            if (showField(f)) ...[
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
                if (v && _remEndDate == null) {
                  _remEndDate = _parse(_other['End Date']);
                }
              }),
            ),
            if (_remind) ...[
              const FieldLabel('Reminder Date'),
              DateField(
                value: _remDate ?? _date,
                onChanged: (d) => setState(() {
                  _remDate = d;
                  _remEndDateError = null;
                }),
              ),
              ReminderScheduleFields(
                startDate: _remDate ?? _date,
                times: _remTimes,
                onTimesChanged: (v) => setState(() => _remTimes = v),
                repeat: _remRepeat,
                onRepeatChanged: (v) => setState(() {
                  _remRepeat = v;
                  if (v == 'None') _remEndDateError = null;
                }),
                customInterval: _remCustomInterval,
                onCustomIntervalChanged: (v) => setState(() => _remCustomInterval = v),
                customUnit: _remCustomUnit,
                onCustomUnitChanged: (v) => setState(() => _remCustomUnit = v),
                customWeekdays: _remCustomWeekdays,
                onCustomWeekdaysChanged: (v) => setState(() => _remCustomWeekdays = v),
                endDate: _remEndDate,
                onEndDateChanged: (d) => setState(() {
                  _remEndDate = d;
                  _remEndDateError = null;
                }),
                endDateError: _remEndDateError,
                notifyOn: _remNotifyOn,
                onNotifyOnChanged: (v) => setState(() => _remNotifyOn = v),
                notifyChoice: _remNotifyChoice,
                onNotifyChoiceChanged: (v) => setState(() {
                  _remNotifyChoice = v;
                  _remCustomNotifyError = null;
                }),
                customNotifyAmount: _remCustomNotifyAmount,
                onCustomNotifyAmountChanged: (v) => setState(() {
                  _remCustomNotifyAmount = v;
                  _remCustomNotifyError = null;
                }),
                customNotifyUnit: _remCustomNotifyUnit,
                onCustomNotifyUnitChanged: (v) => setState(() => _remCustomNotifyUnit = v),
                customNotifyError: _remCustomNotifyError,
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
