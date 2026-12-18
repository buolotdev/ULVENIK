import 'package:flutter/material.dart';

import '../screens/homepage_screen.dart' show HomeGreetings;
import '../screens/main_layout.dart';
import '../services/api_client.dart';
import '../services/social_auth_service.dart';
import 'custom_snackbar.dart';

/// Runs Firebase-backed social sign-in (Google or Apple), toggles the caller's
/// loading indicator, displays contextual errors, and navigates into [MainLayout].
Future<void> runSocialAuthFlow({
  required BuildContext context,
  required SocialAuthProvider provider,
  required bool Function() isMounted,
  required ValueChanged<bool> setLoading,
}) async {
  setLoading(true);
  try {
    final completed = await SocialAuthService.instance.signInWithProvider(provider);
    if (!completed || !isMounted() || !context.mounted) return;
    HomeGreetings.advance();
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const MainLayout(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
      (route) => false,
    );
  } on ApiException catch (e) {
    if (!isMounted() || !context.mounted) return;
    final isWarning = e.isNetworkError || e.errorCode == 'FIREBASE_NOT_CONFIGURED';
    AppSnackbar.show(
      context,
      title: e.errorCode == 'FIREBASE_NOT_CONFIGURED'
          ? 'Firebase Setup Required'
          : (e.isNetworkError ? 'Server Unreachable' : 'Sign-In Failed'),
      message: e.message,
      type: isWarning ? SnackbarType.warning : SnackbarType.error,
    );
  } catch (_) {
    if (!isMounted() || !context.mounted) return;
    AppSnackbar.show(
      context,
      title: 'Sign-In Failed',
      message: 'Unable to complete social sign-in right now. Please try again.',
      type: SnackbarType.error,
    );
  } finally {
    if (isMounted()) {
      setLoading(false);
    }
  }
}
