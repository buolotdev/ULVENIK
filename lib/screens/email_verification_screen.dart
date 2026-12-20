import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/ulvenik_logo.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../services/email_app.dart';
import 'login_screen.dart';
import 'main_layout.dart';
import '../widgets/custom_snackbar.dart';
import '../l10n/app_strings.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;

  const EmailVerificationScreen({
    super.key,
    this.email = 'olivia@email.com',
  });

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _isVerified = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  Timer? _resendTimer;
  int _countdown = 60;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );
  }

  void _startTimer() {
    setState(() {
      _countdown = 60;
    });
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdown > 0) {
        setState(() {
          _countdown--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  /// Coming back from the mail app: check quietly whether the link was used.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isVerified) _verifyEmail(quiet: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resendTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _verifyEmail({bool quiet = false}) async {
    try {
      final me = await UlvenikApiClient.instance.get('/users/me') as Map<String, dynamic>;
      if (!mounted) return;
      if (me['email_verified'] == true || me['emailVerified'] == true) {
        await AuthSessionStore.instance.updateUser(me);
        if (mounted) setState(() => _isVerified = true);
      } else if (!quiet) {
        AppSnackbar.show(
          context,
          title: 'Not Verified Yet',
          message: 'Please click the verification link in your inbox first, then tap again.',
          type: SnackbarType.warning,
        );
      }
    } on ApiException catch (e) {
      if (!mounted || quiet) return;
      AppSnackbar.show(
        context,
        title: e.isNetworkError ? 'Server Unreachable' : 'Check Failed',
        message: e.message,
        type: SnackbarType.error,
      );
    }
  }

  Future<void> _resendVerificationEmail() async {
    try {
      await UlvenikApiClient.instance.post('/auth/resend-verification');
      if (!mounted) return;
      _startTimer();
      AppSnackbar.show(
        context,
        message: 'Verification email resent to ${widget.email}',
        type: SnackbarType.success,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        title: e.isNetworkError ? 'Server Unreachable' : 'Resend Failed',
        message: e.message,
        type: SnackbarType.error,
      );
    }
  }

  Future<void> _openEmailApp() async {
    if (!await openEmailInbox() && mounted) _showEmailInboxSheet();
  }

  void _showEmailInboxSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UText(
                'Check Your Email',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              UText(
                'Open your email app on this device and look for the verification message sent to ${widget.email}. Check Spam or Promotions if it does not appear within a minute.',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _verifyEmail();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryForestGreen,
                  foregroundColor: AppColors.onForestGreen,
                  minimumSize: const Size(double.infinity, 48),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const UText('I Confirmed the Link'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _resendVerificationEmail();
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const UText('Resend Verification Email'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 600),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _isVerified ? _buildSuccessState() : _buildWaitingState(),
        ),
      ),
    );
  }

  Widget _buildWaitingState() {
    return CustomScrollView(
      key: const ValueKey('waiting_state'),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          // Logo
          Center(
            child: const UlvenikLogo.full(width: 150),
          ),
          
          const Spacer(flex: 1),
          
          // Icon & Heading
          Icon(Icons.mail_outline,
            size: 64,
            color: AppColors.primaryForestGreen,
          ),
          const SizedBox(height: 24),
          UText(
            'Verify Your Email',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: AppColors.primaryTextOffWhite,
              fontWeight: FontWeight.w600,
              fontSize: 28,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          UText(
            "We’ve sent a verification link to your email address. Follow the link to verify your account.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.secondaryTextStoneGrey,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 32),
          
          // Status Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        UlvenikIcon(UlvenikIcons.trainingTime,
                          size: 16,
                          color: AppColors.secondaryTextStoneGrey,
                        ),
                        const SizedBox(width: 8),
                        UText(
                          'AWAITING VERIFICATION',
                          style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    FadeTransition(
                      opacity: _pulseAnimation,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primaryForestGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(color: AppColors.cardBorder, height: 1),
                ),
                UText(
                  'Verification sent to',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  widget.email,
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                UText(
                  'Check your inbox and spam folder for an email from Ulvenik, then follow the link to verify your account.',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 32),
          const Spacer(flex: 2),
          
          // Actions
          ElevatedButton.icon(
            onPressed: _openEmailApp,
            icon: const Icon(Icons.mark_email_unread_outlined, size: 20),
            label: const UText('Open Email App'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryForestGreen,
              foregroundColor: AppColors.onForestGreen,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _verifyEmail(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryForestGreen,
              side: BorderSide(color: AppColors.primaryForestGreen, width: 1),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const UText(
              "I’ve Verified — Continue",
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Bottom links
          Column(
            children: [
              if (_countdown > 0) ...[
                UText(
                  'Resend Verification Email',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey.withValues(alpha: 0.5),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  'Available in ${_countdown}s',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                  ),
                ),
              ] else ...[
                TextButton.icon(
                  onPressed: _resendVerificationEmail,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const UText(
                    'Resend Verification Email',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      letterSpacing: 0.2,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryTextOffWhite,
                    backgroundColor: AppColors.surfaceElevated,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () async {
                  await UlvenikApiClient.instance.logout();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                },
                child: UText(
                  'Use a Different Email Address',
                  style: TextStyle(
                    color: AppColors.primaryForestGreen,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessState() {
    return CustomScrollView(
      key: const ValueKey('success_state'),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          // Logo
          Center(
            child: const UlvenikLogo.full(width: 150),
          ),
          
          const Spacer(flex: 1),
          
          // Icon & Heading (with explicit animated scale in)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: child,
              );
            },
            child: UlvenikIcon(UlvenikIcons.completed,
              size: 64,
              color: AppColors.primaryForestGreen,
            ),
          ),
          const SizedBox(height: 24),
          UText(
            'Email Verified',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: AppColors.primaryTextOffWhite,
              fontWeight: FontWeight.w600,
              fontSize: 28,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          UText(
            "Your email address has been successfully verified.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.secondaryTextStoneGrey,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 32),
          
          // Status Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check,
                      size: 16,
                      color: AppColors.primaryForestGreen,
                    ),
                    const SizedBox(width: 8),
                    UText(
                      'VERIFIED',
                      style: TextStyle(
                        color: AppColors.primaryForestGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(color: AppColors.cardBorder, height: 1),
                ),
                UText(
                  'Verified address',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  widget.email,
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 32),
          const Spacer(flex: 2),
          
          // Continue Button
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const MainLayout()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryForestGreen,
              foregroundColor: AppColors.onForestGreen,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const UText(
              'Continue',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 48), // Padding equivalent to bottom content in waiting state
        ],
      ),
          ),
        ),
      ],
    );
  }
}
