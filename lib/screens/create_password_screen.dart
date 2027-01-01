import 'package:flutter/material.dart';
import '../widgets/ulvenik_logo.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../services/api_client.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/password_strength_indicator.dart';
import 'password_updated_screen.dart';
import '../l10n/app_strings.dart';

class CreatePasswordScreen extends StatefulWidget {
  final String? resetToken;
  const CreatePasswordScreen({super.key, this.resetToken});

  @override
  State<CreatePasswordScreen> createState() => _CreatePasswordScreenState();
}

class _CreatePasswordScreenState extends State<CreatePasswordScreen> {
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  
  // Track strength
  PasswordStrength _currentStrength = PasswordStrength.empty;

  @override
  void initState() {
    super.initState();
    if (widget.resetToken != null && widget.resetToken!.isNotEmpty) {
      _tokenController.text = widget.resetToken!;
    }
    _tokenController.addListener(() => setState(() {}));
    _passwordController.addListener(_onPasswordChanged);
    _confirmController.addListener(() => setState(() {}));
  }

  void _onPasswordChanged() {
    setState(() {
      _currentStrength = PasswordStrengthIndicator.evaluate(_passwordController.text);
    });
  }

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isButtonEnabled {
    final bool hasToken = _tokenController.text.trim().isNotEmpty;
    final bool strongEnough = _currentStrength == PasswordStrength.good || _currentStrength == PasswordStrength.strong;
    final bool passwordsMatch = _passwordController.text == _confirmController.text;
    final bool isNotEmpty = _passwordController.text.isNotEmpty;
    
    // Check checklist requirements explicitly just in case
    final p = _passwordController.text;
    final bool hasLength = p.length >= 8;
    final bool hasUpper = RegExp(r'[A-Z]').hasMatch(p);
    final bool hasLower = RegExp(r'[a-z]').hasMatch(p);
    final bool hasNumber = RegExp(r'[0-9]').hasMatch(p);
    final bool hasSpecial = RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-+=\[\]\\\/`~;]').hasMatch(p);
    
    final bool allReqsMet = hasLength && hasUpper && hasLower && hasNumber && hasSpecial;
    
    return hasToken && isNotEmpty && strongEnough && allReqsMet && passwordsMatch;
  }

  bool _isSubmitting = false;

  Future<void> _handleUpdatePassword() async {
    if (_isSubmitting) return;
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      AppSnackbar.show(
        context,
        title: 'Reset Code Required',
        message: 'Open the reset link in your email or paste the reset code below.',
        type: SnackbarType.warning,
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await UlvenikApiClient.instance.post(
        '/auth/reset-password',
        authenticated: false,
        body: {
          'token': token,
          'newPassword': _passwordController.text,
        },
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const PasswordUpdatedScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.show(
        context,
        title: 'Password Reset Failed',
        message: e.message,
        type: SnackbarType.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: const UlvenikLogo.full(width: 150),
                ),
              ),
              const SizedBox(height: 32),

              // Headings
              UText(
                'Create a New Password',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: AppColors.primaryTextOffWhite,
                  fontWeight: FontWeight.w700,
                  fontSize: 28,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              UText(
                'Choose a strong password to keep your Ulvenik account secure.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              
              const SizedBox(height: 32),

              // Main Card
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.cardsCarbon,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.resetToken == null || widget.resetToken!.isEmpty) ...[
                      UText(
                        'Reset Code from Email',
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _tokenController,
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('Paste reset code or use the email link'),
                          hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                          filled: true,
                          fillColor: AppColors.cardsCarbon,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.cardBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.cardBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.primaryForestGreen),
                          ),
                          prefixIcon: Icon(Icons.key_outlined, color: AppColors.secondaryTextStoneGrey, size: 20),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // New Password Section
                    UText(
                      'New Password',
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.tr('Enter new password'),
                        hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                        filled: true,
                        fillColor: AppColors.cardsCarbon,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.primaryForestGreen),
                        ),
                        prefixIcon: Icon(Icons.lock_outline, color: AppColors.secondaryTextStoneGrey, size: 20),
                        suffixIcon: IconButton(
                          icon: UlvenikIcon.fromMaterial(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: AppColors.secondaryTextStoneGrey,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Strength Indicator & Checklist
                    PasswordStrengthIndicator(
                      password: _passwordController.text,
                      isVisible: true,
                    ),
                    
                    const SizedBox(height: 24),
                    Divider(color: AppColors.cardBorder, height: 1),
                    const SizedBox(height: 24),
                    
                    // Confirm Password Section
                    UText(
                      'Confirm Password',
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _confirmController,
                      obscureText: _obscureConfirm,
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.tr('Confirm your new password'),
                        hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                        filled: true,
                        fillColor: AppColors.cardsCarbon,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.primaryForestGreen),
                        ),
                        prefixIcon: Icon(Icons.lock_outline, color: AppColors.secondaryTextStoneGrey, size: 20),
                        suffixIcon: IconButton(
                          icon: UlvenikIcon.fromMaterial(
                            _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: AppColors.secondaryTextStoneGrey,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirm = !_obscureConfirm;
                            });
                          },
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Update Button
                    ElevatedButton(
                      onPressed: _isButtonEnabled ? _handleUpdatePassword : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryForestGreen,
                        foregroundColor: AppColors.onForestGreen,
                        disabledBackgroundColor: AppColors.primaryForestGreen.withValues(alpha: 0.3),
                        disabledForegroundColor: AppColors.primaryTextOffWhite.withValues(alpha: 0.4),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 52),
                      ),
                      child: const UText(
                        'Update Password',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              // Back to Login
              Center(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: UText(
                      'Back to Login',
                      style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
