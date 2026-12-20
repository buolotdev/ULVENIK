import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../data/persist.dart';
import '../services/auth_session_store.dart';
import 'email_verification_screen.dart';
import 'login_screen.dart';
import '../widgets/ulvenik_logo.dart';
import '../theme/app_colors.dart';
import 'main_layout.dart';
import 'onboarding_screen.dart';
import '../l10n/app_strings.dart';

/// Launch screen (client review 13 Nov 2026).
///
/// Shows the approved logo with "Train. Record. Progress." and an honest,
/// indeterminate loading state. It moves on as soon as start-up work is
/// finished (no artificial delay) and offers Try Again if that work fails.
///
/// First run shows the introduction; later launches go straight to Log In,
/// or into the app when a session is saved.
class SplashScreen extends StatefulWidget {
  /// Start-up work to run before leaving the splash. Defaults to preloading
  /// the brand and introduction images so the next screen appears complete.
  final Future<void> Function(BuildContext context)? loader;

  const SplashScreen({super.key, this.loader});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _failed = false;
  bool _started = false;

  static const _startupSvgs = [
    'assets/images/logo_full.svg',
    'assets/images/logo_mountain_white.svg',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _defaultLoader(BuildContext context) async {
    await Future.wait(_startupSvgs.map(
      (path) => SvgAssetLoader(path).loadBytes(context),
    ));
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      await Future.wait([
        (widget.loader ?? _defaultLoader)(context),
        // Keep the logo on screen long enough to be seen.
        if (widget.loader == null) Future<void>.delayed(const Duration(seconds: 2)),
      ]);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final session = AuthSessionStore.instance;
    final Widget destination;
    if (session.isAuthenticated) {
      final user = session.user;
      destination = user?['email_verified'] == false
          ? EmailVerificationScreen(email: '${user?['email'] ?? ''}')
          : const MainLayout();
    } else {
      final seenIntro = await Persist.read('launch.seenIntro') == true;
      destination = seenIntro ? const LoginScreen() : const OnboardingScreen();
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => destination,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const UlvenikLogo.full(width: 240),
                const SizedBox(height: 20),
                UText(
                  'Train. Record. Progress.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 15,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 48),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _failed ? _buildError() : _buildLoading(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Semantics(
      key: const ValueKey('loading'),
      liveRegion: true,
      label: 'Loading Ulvenik',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.primaryForestGreen,
            ),
          ),
          SizedBox(height: 14),
          UText(
            'Loading Ulvenik...',
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Column(
      key: const ValueKey('error'),
      mainAxisSize: MainAxisSize.min,
      children: [
        UText(
          "Couldn't load Ulvenik",
          style: TextStyle(
            color: AppColors.primaryTextOffWhite,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        UText(
          'Check your connection and try again.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _load,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryForestGreen,
            foregroundColor: AppColors.onForestGreen,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: const UText('Try Again'),
        ),
      ],
    );
  }
}
