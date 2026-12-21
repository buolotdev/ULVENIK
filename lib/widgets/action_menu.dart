import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import 'ulvenik_icon.dart';

class MenuAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;
  const MenuAction(this.label, this.icon, this.onTap, {this.destructive = false});
}

const archiveIcon = Icons.inventory_2_outlined;

/// Vertical ⋮ header button opening a bottom sheet of icon + label actions.
Widget overflowButton(BuildContext context, List<MenuAction> actions) => IconButton(
      tooltip: AppStrings.tr('More'),
      icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final a in actions)
                ListTile(
                  leading: Icon(a.icon, color: a.destructive ? AppColors.destructiveText : AppColors.primaryTextOffWhite),
                  title: UText(a.label,
                      style: TextStyle(
                          color: a.destructive ? AppColors.destructiveText : AppColors.primaryTextOffWhite)),
                  onTap: () {
                    Navigator.pop(ctx);
                    a.onTap();
                  },
                ),
            ]),
          ),
        ),
      ),
    );

/// Asks before leaving a form that has unsaved edits.
class DiscardGuard extends StatelessWidget {
  final bool Function() dirty;
  final Widget child;
  const DiscardGuard({super.key, required this.dirty, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final nav = Navigator.of(context);
          if (!dirty()) {
            nav.pop(result);
            return;
          }
          final leave = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.cardsCarbon,
              title: UText('Discard your changes?', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: UText('Keep Editing', style: TextStyle(color: AppColors.primaryTextOffWhite))),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: UText('Discard', style: TextStyle(color: AppColors.destructiveText))),
              ],
            ),
          );
          if (leave == true) nav.pop();
        },
        child: child,
      );
}

/// 24-hour time picker.
Future<TimeOfDay?> pickTime24(BuildContext context, TimeOfDay initial) => showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) =>
          MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
