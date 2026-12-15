import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../widgets/ulvenik_logo.dart';
import '../theme/app_colors.dart';
import 'welcome_screen.dart';
import '../l10n/app_strings.dart';

class OnboardingData {
  final String title;
  final String body;
  final String videoAsset;

  const OnboardingData({
    required this.title,
    required this.body,
    required this.videoAsset,
  });
}

/// Three-step introduction with seamless looping background videos.
///
/// One consistent layout: muted 720p H.264 video loop on a subtle dark gradient,
/// centred white Ulvenik mountain mark at the top, a stable lower content area,
/// a full-width primary action, and centred step indicators. Users can skip or
/// continue at any moment without waiting for a clip to finish.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const List<OnboardingData> pages = [
    OnboardingData(
      title: 'Welcome to Ulvenik',
      body: "Keep your dog's training, records and progress together in one place.",
      videoAsset: 'assets/videos/onboarding_1.mp4',
    ),
    OnboardingData(
      title: 'Train your way',
      body: 'Create your own skills, exercises, rewards and equipment to suit you and your dog.',
      videoAsset: 'assets/videos/onboarding_2.mp4',
    ),
    OnboardingData(
      title: 'Record the work. See the progress.',
      body:
          "Bring sessions, health records, notes and media together to review your dog's progress over time.",
      videoAsset: 'assets/videos/onboarding_3.mp4',
    ),
  ];

  final PageController _pageController = PageController();
  double _pageValue = 0.0;
  late final AnimationController _fadeIn;
  late final List<VideoPlayerController?> _controllers;
  bool _navigatedAway = false;
  bool _disposed = false;

  int get _page => _pageValue.round();
  bool get _isLast => _page == pages.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controllers = List<VideoPlayerController?>.filled(pages.length, null);
    _pageController.addListener(() {
      if (!mounted) return;
      final next = _pageController.page ?? 0.0;
      if (next != _pageValue) {
        setState(() => _pageValue = next);
        _syncPlayback();
      }
    });
    _fadeIn = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))
      ..forward();
    unawaited(_initVideos());
  }

  bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _initVideos() async {
    if (_isFlutterTest) return;
    // Initialize the first screen's video immediately, then warm remaining clips
    // sequentially so transitions between onboarding screens stay seamless.
    await _initController(0);
    for (var i = 1; i < pages.length; i++) {
      if (_disposed) return;
      await _initController(i);
    }
  }

  Future<void> _initController(int index) async {
    if (_disposed) return;
    final controller = VideoPlayerController.asset(
      pages[index].videoAsset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controllers[index] = controller;
    try {
      await controller.initialize();
      if (_disposed) {
        await controller.dispose();
        return;
      }
      await controller.setVolume(0.0);
      await controller.setLooping(true);
      if (!mounted) return;
      setState(() {});
      _syncPlayback();
    } catch (_) {
      await controller.dispose();
      if (_controllers[index] == controller) {
        _controllers[index] = null;
      }
    }
  }

  void _syncPlayback() {
    if (_disposed) return;
    for (var i = 0; i < _controllers.length; i++) {
      final c = _controllers[i];
      if (c == null || !c.value.isInitialized) continue;
      final isVisible = !_navigatedAway && (_pageValue - i).abs() < 1.0;
      if (isVisible && !c.value.isPlaying) {
        c.play();
      } else if (!isVisible && c.value.isPlaying) {
        c.pause();
      }
    }
  }

  void _pauseAll() {
    for (final c in _controllers) {
      if (c != null && c.value.isInitialized && c.value.isPlaying) {
        c.pause();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncPlayback();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _pauseAll();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _fadeIn.dispose();
    for (final c in _controllers) {
      c?.dispose();
    }
    super.dispose();
  }

  void _goToAccountEntry() {
    _navigatedAway = true;
    _pauseAll();
    // push (not replace) so Back returns to the step the user was on.
    Navigator.of(context)
        .push(
          PageRouteBuilder(
            pageBuilder: (_, _, _) => const WelcomeScreen(),
            transitionsBuilder: (_, animation, _, child) => FadeTransition(
              opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
              child: child,
            ),
            transitionDuration: const Duration(milliseconds: 400),
          ),
        )
        .then((_) {
          if (!mounted) return;
          _navigatedAway = false;
          _syncPlayback();
        });
  }

  void _onPrimary() {
    if (_isLast) {
      _goToAccountEntry();
    } else {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: FadeTransition(
        opacity: _fadeIn,
        child: Stack(
          children: [
            // Seamless looping background videos cross-fading with swipe.
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFF121212),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      if ((_pageValue - i).abs() < 1)
                        Opacity(
                          key: ValueKey('onboarding_bg_$i'),
                          opacity: 1 - (_pageValue - i).abs().clamp(0.0, 1.0),
                          child: _buildVideoBackdrop(_controllers[i]),
                        ),
                  ],
                ),
              ),
            ),

            // Subtle top & bottom black gradients: preserves the footage while
            // keeping the centred mark, text and navigation clearly legible.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.16, 0.48, 0.64, 0.80, 1.0],
                    colors: [
                      Color(0x40000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x59000000),
                      Color(0xB3000000),
                      Color(0xEB000000),
                    ],
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header: centred mountain-only logo + Skip (hidden on last step).
                    SizedBox(
                      height: 64,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Center(
                            child: UlvenikLogo.mountain(width: 96, forceLight: true),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: _isLast ? 0 : 1,
                              child: IgnorePointer(
                                ignoring: _isLast,
                                child: TextButton(
                                  onPressed: _goToAccountEntry,
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFF5F6F2),
                                    minimumSize: const Size(48, 44),
                                  ),
                                  child: const UText(
                                    'Skip',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      shadows: [
                                        Shadow(
                                          color: Color(0x66000000),
                                          blurRadius: 6,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    // Stable lower content area: heading/paragraph positions
                    // match across steps; shorter copy leaves more space.
                    SizedBox(
                      height: _contentHeight(context),
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: pages.length,
                        itemBuilder: (context, i) => SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UText(
                                pages[i].title,
                                style: TextStyle(
                                  color: const Color(0xFFF5F6F2),
                                  fontSize: 30,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                  letterSpacing: -0.4,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x66000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              UText(
                                pages[i].body,
                                style: TextStyle(
                                  color: const Color(0xFFF5F6F2).withValues(alpha: 0.90),
                                  fontSize: 16,
                                  height: 1.55,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x66000000),
                                      blurRadius: 6,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Full-width primary action.
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _onPrimary,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryForestGreen,
                          foregroundColor: const Color(0xFFF5F6F2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: UText(
                          _isLast ? 'Get started' : 'Continue',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Centred step indicators beneath the action.
                    Semantics(
                      label: 'Step ${_page + 1} of ${pages.length}',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < pages.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: _page == i ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _page == i
                                    ? AppColors.primaryForestGreen
                                    : const Color(0xFFA7B0AB).withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoBackdrop(VideoPlayerController? controller) {
    final ready = controller != null && controller.value.isInitialized;
    final size = ready ? controller.value.size : const Size(720, 1280);
    return AnimatedOpacity(
      opacity: ready ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      child: ready
          ? ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.center,
                child: SizedBox(
                  width: size.width > 0 ? size.width : 720,
                  height: size.height > 0 ? size.height : 1280,
                  child: VideoPlayer(controller),
                ),
              ),
            )
          : const ColoredBox(color: Color(0xFF121212)),
    );
  }

  /// Fixed text area height so content doesn't jump between steps; grows
  /// with the user's text scale and stays scrollable on short screens.
  double _contentHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final screenH = MediaQuery.sizeOf(context).height;
    return (190 * scale).clamp(150.0, screenH * 0.42);
  }
}
