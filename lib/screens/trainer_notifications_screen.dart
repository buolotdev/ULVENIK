import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/custom_snackbar.dart';
import '../l10n/app_strings.dart';

/// Screen: Trainer Notifications Hub
/// Live stream of trainer alerts, homework submissions awaiting review,
/// client invitation acceptances, and daily session reminders.
class TrainerNotificationsScreen extends StatefulWidget {
  const TrainerNotificationsScreen({super.key});

  @override
  State<TrainerNotificationsScreen> createState() =>
      _TrainerNotificationsScreenState();
}

class _TrainerNotificationsScreenState
    extends State<TrainerNotificationsScreen> {
  // Brand tokens
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _cardBg => AppColors.cardsCarbon;
  static Color get _mint => AppColors.accentMint;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _cardBorder => AppColors.cardBorder;

  String _selectedTab = 'All';
  final List<String> _tabs = ['All', 'Action Required', 'Read'];

  void _markAllAsRead() {
    AppSnackbar.show(
      context,
      title: 'Notifications Updated',
      message: 'All trainer notifications marked as read.',
      type: SnackbarType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidian,
      appBar: AppBar(
        backgroundColor: _obsidian,
        elevation: 0,
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back,
            color: _offWhite,
            size: 18,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: UText(
          'Notifications',
          style: TextStyle(
            color: _offWhite,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _markAllAsRead,
            child: UText(
              'Mark All Read',
              style: TextStyle(
                color: _mint,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── TABS ROW ───────────────────────────────────────────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _tabs.map((tab) {
                final isSelected = _selectedTab == tab;
                return GestureDetector(
                  onTap: () => setState(() => _selectedTab = tab),
                  child: Container(
                    margin: const EdgeInsets.only(right: 24),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: isSelected ? _mint : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: UText(
                      tab,
                      style: TextStyle(
                        color: isSelected ? _mint : _stoneGrey,
                        fontSize: 14,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder),
              ),
              child: Column(
                children: [
                  Icon(Icons.notifications_none_rounded, color: _stoneGrey, size: 32),
                  const SizedBox(height: 10),
                  UText(
                    'No notifications yet',
                    style: TextStyle(
                      color: _offWhite,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  UText(
                    'Client homework completions, invitations, and session updates will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _stoneGrey,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }
}
