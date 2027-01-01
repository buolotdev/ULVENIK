import 'package:flutter/material.dart';
import '../data/health_store.dart';
import '../theme/app_colors.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import 'add_health_record_screen.dart';
import 'body_condition_screen.dart';
import 'health_log_screen.dart';
import 'reproductive_health_screen.dart';
import 'weight_records_screen.dart';
import '../l10n/app_strings.dart';

/// Health Records: the approved 12 categories, six rows of two, always
/// visible. Scoped to the dog whose profile is open.
class HealthRecordsHubScreen extends StatelessWidget {
  final String dogName;
  const HealthRecordsHubScreen({super.key, required this.dogName});

  void _go(BuildContext context, Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  int _catCount(HealthStore store, String label) => switch (label) {
        'Weight' => store.weights(dogName).length,
        'Body Condition' => store.bcs(dogName).length,
        'Medications' => store.logs(dogName, 'medication').length,
        'Supplements' => store.logs(dogName, 'supplement').length,
        'Vaccinations' => store.logs(dogName, 'vaccination').length + store.logs(dogName, 'titre').length,
        'Parasite Prevention' => store.logs(dogName, 'parasite').length,
        'Vet Visits' => store.logs(dogName, 'vet').length,
        'Allergies & Medical Conditions' => store.logs(dogName, 'allergy').length,
        'Injuries & Rehabilitation' => store.logs(dogName, 'injury').length + store.logs(dogName, 'rehab').length,
        'Reproductive Health' => store.logs(dogName, 'heat').length +
            store.logs(dogName, 'mating').length +
            store.logs(dogName, 'pregnancy').length +
            store.logs(dogName, 'whelping').length +
            store.logs(dogName, 'male').length +
            store.logs(dogName, 'spayneuter').length,
        'Documents' => store.logs(dogName, 'document').length,
        'Other Records' => store.logs(dogName, 'other').length,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final cats = <(IconData, String, Widget)>[
      (Icons.monitor_weight_outlined, 'Weight', WeightRecordsScreen(dogName: dogName)),
      (Icons.accessibility_new_outlined, 'Body Condition', BodyConditionScreen(dogName: dogName)),
      (Icons.medication_outlined, 'Medications', HealthLogScreen(dogName: dogName, title: 'Medications', configs: [medicationConfig])),
      (Icons.medication_liquid_outlined, 'Supplements', HealthLogScreen(dogName: dogName, title: 'Supplements', configs: [supplementConfig])),
      (Icons.vaccines_outlined, 'Vaccinations', HealthLogScreen(dogName: dogName, title: 'Vaccinations', configs: [vaccinationConfig, titreConfig])),
      (Icons.bug_report_outlined, 'Parasite Prevention', HealthLogScreen(dogName: dogName, title: 'Parasite Prevention', configs: [parasiteConfig])),
      (Icons.local_hospital_outlined, 'Vet Visits', HealthLogScreen(dogName: dogName, title: 'Vet Visits', configs: [vetVisitConfig])),
      (Icons.coronavirus_outlined, 'Allergies & Medical Conditions', HealthLogScreen(dogName: dogName, title: 'Allergies & Medical Conditions', configs: [allergyConfig])),
      (Icons.healing_outlined, 'Injuries & Rehabilitation', HealthLogScreen(dogName: dogName, title: 'Injuries & Rehabilitation', configs: [injuryConfig, rehabConfig])),
      (Icons.favorite_border, 'Reproductive Health', ReproductiveHealthScreen(dogName: dogName)),
      (Icons.folder_outlined, 'Documents', HealthLogScreen(dogName: dogName, title: 'Documents', configs: [documentConfig])),
      (Icons.note_alt_outlined, 'Other Records', HealthLogScreen(dogName: dogName, title: 'Other Records', configs: [otherConfig])),
    ];
    final store = HealthStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final count = store.recordCount(dogName);
        return HealthScaffold(
          title: 'Health Records',
          nav: true,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              PrimaryButton(
                label: 'Add Health Record',
                icon: UlvenikIcons.add,
                onPressed: () => _go(context, const AddHealthRecordScreen()),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.95,
                children: [
                  for (final c in cats)
                    Builder(builder: (_) {
                      final catCount = _catCount(store, c.$2);
                      return HealthCard(
                        onTap: () => _go(context, c.$3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(
                            children: [
                              c.$2 == 'Body Condition'
                                  ? bcsDogIcon(size: 20)
                                  : Icon(c.$1, color: kHealthGreen, size: 20),
                              const Spacer(),
                              UText(
                                '$catCount',
                                style: TextStyle(
                                  color: catCount == 0 ? AppColors.secondaryTextStoneGrey : kHealthGreen,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          UText(c.$2,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 13, fontWeight: FontWeight.w600)),
                        ]),
                      );
                    }),
                ],
              ),
              if (count == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: EmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'No Health Records Yet',
                    message: 'Start building your dog’s health history by adding their first record.',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
