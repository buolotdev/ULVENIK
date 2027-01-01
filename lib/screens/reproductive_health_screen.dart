import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/health_store.dart';
import '../data/sample_data.dart';
import '../theme/app_colors.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import 'health_log_screen.dart';
import '../l10n/app_strings.dart';

/// Reproductive Health: five internal areas (not five extra Health cards).
/// Female dogs see cycles / mating / pregnancy / whelping; male dogs see
/// male reproductive records; both see sex-scoped Spaying / Neutering.
class ReproductiveHealthScreen extends StatelessWidget {
  final String dogName;
  const ReproductiveHealthScreen({super.key, required this.dogName});

  @override
  Widget build(BuildContext context) {
    final dog = SampleData.dogNamed(dogName);
    final sex = dog.sex.toLowerCase();
    final male = sex == 'male';
    final areas = <(LogConfig, String)>[
      if (!male) ...[
        (heatCycleConfig, ''),
        (matingConfig, ''),
        (pregnancyConfig, ''),
        (whelpingConfig, ''),
      ] else
        (maleConfig, ''),
      (spayConfigForSex(male), ''),
    ];
    final store = HealthStore.instance;

    return HealthScaffold(
      title: 'Reproductive Health',
      nav: true,
      body: ListenableBuilder(
        listenable: Listenable.merge([store, DogsStore.instance]),
        builder: (context, _) {
          final currentDog = DogsStore.instance.dogNamed(dogName) ?? dog;
          final repStatus = currentDog.reproductiveStatus;
          final repDate = currentDog.reproductiveStatusDate;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              HealthCard(
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: AppColors.cardsCarbon,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                  builder: (ctx) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText('Reproductive Status',
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 10),
                          for (final opt in [
                            'Intact',
                            if (male) 'Neutered' else 'Spayed',
                            'Unknown',
                          ])
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: UText(opt, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                              trailing: repStatus == opt ? Icon(Icons.check, color: kHealthGreen) : null,
                              onTap: () {
                                DogsStore.instance.setReproductiveStatus(dogName, opt, date: DateTime.now());
                                Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_user_outlined, color: kHealthGreen, size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText('Reproductive Status',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                          const SizedBox(height: 2),
                          UText(
                            repStatus + (repDate != null && repStatus != 'Unknown' ? ' · ${fmtDate(repDate)}' : ''),
                            style: TextStyle(
                                color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    UlvenikIcon(UlvenikIcons.edit, size: 18, color: AppColors.secondaryTextStoneGrey),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final a in areas) ...[
                HealthCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => HealthLogScreen(dogName: dogName, title: a.$1.tabTitle, configs: [a.$1])),
                  ),
                  child: Row(children: [
                    a.$1.iconWidget(size: 26),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        UText(a.$1.tabTitle,
                            style: TextStyle(
                                color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        UText(
                          '${store.logs(dogName, a.$1.area).length} ${store.logs(dogName, a.$1.area).length == 1 ? 'record' : 'records'}',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5),
                        ),
                      ]),
                    ),
                    UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}
