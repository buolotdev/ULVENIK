import '../data/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../widgets/ulvenik_icon.dart';
import 'homepage_screen.dart';
import 'my_dogs_screen.dart';
import 'training_screen.dart';
import 'timeline_screen.dart';
import 'more_hub_screen.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  // Training tab has its own navigator so pushed screens (e.g. Training
  // Session) keep the bottom nav visible with Training active.
  final GlobalKey<NavigatorState> _trainingNavKey = GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> _dogsNavKey = GlobalKey<NavigatorState>();

  late final List<Widget> _screens = [
    const HomepageScreen(key: ValueKey('home')),
    Navigator(
      key: _dogsNavKey,
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => const MyDogsScreen(key: ValueKey('dogs')),
      ),
    ),
    Navigator(
      key: _trainingNavKey,
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => const TrainingScreen(key: ValueKey('training')),
      ),
    ),
    const TimelineScreen(key: ValueKey('timeline')),
    const MoreHubScreen(key: ValueKey('more')),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = AppSettings.instance.isDark;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: isDark ? const Color(0xFF0C0F0D) : AppColors.cardsCarbon,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.backgroundObsidian,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final slideAnim = Tween<Offset>(
              begin: const Offset(0.0, 0.05),
              end: Offset.zero,
            ).animate(animation);
            final fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(animation);
            return FadeTransition(
              opacity: fadeAnim,
              child: SlideTransition(position: slideAnim, child: child),
            );
          },
          child: _screens[_currentIndex],
        ),
        bottomNavigationBar: _buildAnimatedBottomNav(),
      ),
    );
  }

  Widget _buildAnimatedBottomNav() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = AppSettings.instance.isDark;

    return Container(
      // Respect home indicator on iPhone / gesture bar on Android
      height: 64 + bottomPadding,
      padding: EdgeInsets.only(bottom: bottomPadding),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0C0F0D) : AppColors.cardsCarbon,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Row(
        children: [
          _buildNavItem(0, UlvenikIcons.home, 'Home'),
          _buildNavItem(1, UlvenikIcons.dogs, 'Dogs'),
          _buildNavItem(2, UlvenikIcons.training, 'Training'),
          _buildNavItem(3, UlvenikIcons.timeline, 'Timeline'),
          _buildNavItem(4, UlvenikIcons.more, 'More'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, String iconKey, String label) {
    final isActive = _currentIndex == index;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_currentIndex != index) {
            setState(() => _currentIndex = index);
          } else if (index == 2) {
            // Re-tapping the active Training tab returns to its root
            _trainingNavKey.currentState?.popUntil((r) => r.isFirst);
          } else if (index == 1) {
            _dogsNavKey.currentState?.popUntil((r) => r.isFirst);
          }
        },
        // Full-height container so the green bg fills the entire button
        child: Container(
          color: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primaryForestGreen.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: isActive ? 1.15 : 1.0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: UlvenikIcon(
                    iconKey,
                    color: isActive
                        ? AppColors.primaryForestGreen
                        : AppColors.secondaryTextStoneGrey,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: TextStyle(
                    color: isActive
                        ? AppColors.primaryForestGreen
                        : AppColors.secondaryTextStoneGrey,
                    fontSize: 10,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.4,
                  ),
                  child: Text(label.toUpperCase()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
