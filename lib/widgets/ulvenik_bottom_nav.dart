import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import 'ulvenik_icon.dart';
import '../screens/homepage_screen.dart';
import '../screens/main_layout.dart';
import '../screens/more_hub_screen.dart';
import '../screens/my_dogs_screen.dart';
import '../screens/timeline_screen.dart';
import '../screens/training_screen.dart';

enum UlvenikNavTab { home, dogs, training, timeline, more }

/// Canonical bottom navigation bar for post-Timeline-Insights screens.
/// Automatically hides itself if already hosted inside [MainLayout] so two
/// bottom navigation bars never stack on top of each other.
class UlvenikBottomNav extends StatelessWidget {
  final UlvenikNavTab activeTab;
  final WidgetBuilder? moreScreenBuilder;

  const UlvenikBottomNav({
    super.key,
    required this.activeTab,
    this.moreScreenBuilder,
  });

  static WidgetBuilder? globalMoreScreenBuilder;

  static Color get _bg => AppColors.cardsCarbon;
  static Color get _border => AppColors.cardBorder;
  static Color get _active => AppColors.primaryForestGreen;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;

  @override
  Widget build(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<MainLayout>() != null) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: _bg,
        border: Border(
          top: BorderSide(color: _border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildItem(
                context,
                tab: UlvenikNavTab.home,
                iconKey: UlvenikIcons.home,
                label: context.tr('Home'),
                onTap: () => _navigateToTab(context, UlvenikNavTab.home),
              ),
              _buildItem(
                context,
                tab: UlvenikNavTab.dogs,
                iconKey: UlvenikIcons.dogs,
                label: context.tr('Dogs'),
                onTap: () => _navigateToTab(context, UlvenikNavTab.dogs),
              ),
              _buildItem(
                context,
                tab: UlvenikNavTab.training,
                iconKey: UlvenikIcons.training,
                label: context.tr('Training'),
                onTap: () => _navigateToTab(context, UlvenikNavTab.training),
              ),
              _buildItem(
                context,
                tab: UlvenikNavTab.timeline,
                iconKey: UlvenikIcons.timeline,
                label: context.tr('Timeline'),
                onTap: () => _navigateToTab(context, UlvenikNavTab.timeline),
              ),
              _buildItem(
                context,
                tab: UlvenikNavTab.more,
                iconKey: UlvenikIcons.more,
                label: context.tr('More'),
                onTap: () => _navigateToTab(context, UlvenikNavTab.more),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToTab(BuildContext context, UlvenikNavTab target) {
    final nav = Navigator.of(context);
    // Inside the signed-in app: unwind to the tab shell and switch tabs there.
    // Replacing routes would drop the shell and make system back exit the app.
    if (MainLayout.isMounted && target != activeTab) {
      nav.popUntil((route) => route.isFirst);
      MainLayout.tabRequest.value = UlvenikNavTab.values.indexOf(target);
      return;
    }
    if (target == activeTab && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
      return;
    }

    Widget destination;
    switch (target) {
      case UlvenikNavTab.home:
        if (nav.canPop()) {
          nav.popUntil((route) => route.isFirst);
          return;
        }
        destination = const HomepageScreen();
        break;
      case UlvenikNavTab.dogs:
        destination = const MyDogsScreen();
        break;
      case UlvenikNavTab.training:
        destination = const TrainingScreen();
        break;
      case UlvenikNavTab.timeline:
        destination = const TimelineScreen();
        break;
      case UlvenikNavTab.more:
        final builder = moreScreenBuilder ?? globalMoreScreenBuilder;
        destination = builder != null ? builder(context) : const MoreHubScreen();
        break;
    }

    nav.pushReplacement(MaterialPageRoute(builder: (_) => destination));
  }

  Widget _buildItem(
    BuildContext context, {
    required UlvenikNavTab tab,
    required String iconKey,
    required String label,
    required VoidCallback onTap,
  }) {
    final isSelected = activeTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UlvenikIcon(
                iconKey,
                color: isSelected ? _active : _stoneGrey,
                size: 22,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: UText(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: isSelected ? _active : _stoneGrey,
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

