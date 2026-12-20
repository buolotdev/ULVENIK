import '../data/app_settings.dart';
import '../services/auth_session_store.dart';
import '../l10n/app_strings.dart';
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
  static int _mounted = 0;
  static bool get isMounted => _mounted > 0;
  static final ValueNotifier<int?> tabRequest = ValueNotifier<int?>(null);

  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  // Not const: the tabs must rebuild when the account's packs change.
  // ignore_for_file: prefer_const_constructors
  List<Widget> get _screens => [
        HomepageScreen(key: const ValueKey('home')),
        MyDogsScreen(key: const ValueKey('dogs')),
        TrainingScreen(key: const ValueKey('training')),
        TimelineScreen(key: const ValueKey('timeline')),
        MoreHubScreen(key: const ValueKey('more')),
      ];

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AuthSessionStore.instance.addListener(_onSessionChanged);
    MainLayout._mounted++;
    MainLayout.tabRequest.addListener(_onTabRequest);
  }

  void _onTabRequest() {
    final index = MainLayout.tabRequest.value;
    if (index == null || !mounted) return;
    setState(() => _currentIndex = index);
    MainLayout.tabRequest.value = null;
  }

  @override
  void dispose() {
    AuthSessionStore.instance.removeListener(_onSessionChanged);
    MainLayout._mounted--;
    MainLayout.tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // If on another bottom tab, return to Home tab instead of closing app
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
          return;
        }
        // Only exit the app when already at the Home tab
        SystemNavigator.pop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: AppColors.backgroundObsidian,
          body: IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          bottomNavigationBar: _buildAnimatedBottomNav(),
        ),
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
          _buildNavItem(0, UlvenikIcons.home, context.tr('Home')),
          _buildNavItem(1, UlvenikIcons.dogs, context.tr('Dogs')),
          _buildNavItem(2, UlvenikIcons.training, context.tr('Training')),
          _buildNavItem(3, UlvenikIcons.timeline, context.tr('Timeline')),
          _buildNavItem(4, UlvenikIcons.more, context.tr('More')),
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
          }
        },
        // Full-height container so the green bg fills the entire button
        child: Container(
          color: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 3),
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
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 250),
                      style: TextStyle(
                        color: isActive
                            ? AppColors.primaryForestGreen
                            : AppColors.secondaryTextStoneGrey,
                        fontSize: 10,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                        letterSpacing: 0.25,
                      ),
                      child: UText(
                        label.toUpperCase(),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
