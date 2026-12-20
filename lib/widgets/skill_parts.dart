import 'package:flutter/material.dart';
import '../data/goals_store.dart';
import '../data/skill_library.dart';
import '../screens/create_goal_screen.dart';
import '../screens/goal_details_screen.dart';
import '../theme/app_colors.dart';
import '../l10n/app_strings.dart';
import 'animated_progress_bar.dart';
import 'ulvenik_icon.dart';

/// Pieces shared by the Skill and Exercise detail screens.

BoxDecoration skillCardDecoration() => BoxDecoration(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.cardBorder),
    );

Widget sectionTitle(String text, {Widget? trailing}) => Row(children: [
      Expanded(
        child: UText(text,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      ?trailing,
    ]);

Widget emptyCard(String text) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: skillCardDecoration(),
      child: UText(text, style: TextStyle(fontSize: 13, color: AppColors.secondaryTextStoneGrey)),
    );

/// The goals actually linked to [name]; "Add Goal" when there are none.
class LinkedGoals extends StatelessWidget {
  final String dogName;
  final String name;
  final String title;
  const LinkedGoals({super.key, required this.dogName, required this.name, required this.title});

  void _add(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CreateGoalScreen(initialDogName: dogName, initialLinked: [name])),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: GoalsStore.instance,
      builder: (context, _) {
        final goals = SkillLibrary.goals(dogName, name);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionTitle(title,
              trailing: TextButton.icon(
                onPressed: () => goals.isEmpty
                    ? _add(context)
                    : Navigator.push(
                        context, MaterialPageRoute(builder: (_) => GoalDetailsScreen.fromGoal(goals.first))),
                icon: UlvenikIcon(goals.isEmpty ? UlvenikIcons.add : UlvenikIcons.edit,
                    size: 16, color: AppColors.secondarySage),
                label: UText(goals.isEmpty ? 'Add Goal' : 'Update Progress',
                    style: TextStyle(color: AppColors.secondarySage, fontSize: 13, fontWeight: FontWeight.w600)),
              )),
          const SizedBox(height: 8),
          if (goals.isEmpty)
            emptyCard('No goal set')
          else
            for (final g in goals)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => GoalDetailsScreen.fromGoal(g))),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: skillCardDecoration(),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      UText(g.title,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                      if (g.progress != null) ...[
                        const SizedBox(height: 12),
                        AnimatedProgressBar(value: g.progress!),
                        const SizedBox(height: 6),
                        UText('${(g.progress! * 100).round()}%',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                      ],
                    ]),
                  ),
                ),
              ),
        ]);
      },
    );
  }
}

/// Bottom-sheet confirmation; true only when the user confirms.
Future<bool> confirmSkillAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
  String? deleted,
  String? retained,
}) async {
  Widget list(String heading, String body) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UText(heading,
              style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          UText(body, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, height: 1.4)),
        ]),
      );
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardsCarbon,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          UText(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: destructive ? AppColors.destructiveText : AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          UText(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45)),
          if (deleted != null) list('Will be deleted', deleted),
          if (retained != null) list('Will be retained', retained),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: destructive ? const Color(0xFFBA1A1A) : AppColors.primaryForestGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: UText(action, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryTextOffWhite,
              side: BorderSide(color: AppColors.cardBorder),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const UText('Cancel'),
          ),
        ]),
      ),
    ),
  );
  return ok ?? false;
}
