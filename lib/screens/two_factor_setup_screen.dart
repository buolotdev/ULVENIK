import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../widgets/custom_snackbar.dart';
import '../l10n/app_strings.dart';

class TwoFactorSetupScreen extends StatefulWidget {
  final bool initialEnabled;

  const TwoFactorSetupScreen({
    super.key,
    this.initialEnabled = false,
  });

  @override
  State<TwoFactorSetupScreen> createState() => _TwoFactorSetupScreenState();
}

class _TwoFactorSetupScreenState extends State<TwoFactorSetupScreen> {
  late bool _is2FAEnabled;
  bool _inSetupFlow = false;
  int _currentStep = 0;

  // Only ever holds codes the server has just issued.
  bool _recoveryCodesRevealed = false;
  final List<String> _recoveryCodes = [];
  final List<Map<String, String>> _trustedDevices = [];

  String _secret = '';
  String _otpAuthUri = '';
  final TextEditingController _code = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _is2FAEnabled = widget.initialEnabled;
    _loadLiveSecurityState();
  }

  Future<void> _loadLiveSecurityState() async {
    if (!AuthSessionStore.instance.isAuthenticated) return;
    try {
      final me = await UlvenikApiClient.instance.get('/users/me') as Map<String, dynamic>;
      final rawDevices = await UlvenikApiClient.instance.get('/auth/devices');
      if (!mounted) return;
      setState(() {
        final totpVal = me['totp_enabled'] ?? me['totpEnabled'];
        if (totpVal is bool) {
          _is2FAEnabled = totpVal;
        }
        if (rawDevices is List && rawDevices.isNotEmpty) {
          _trustedDevices
            ..clear()
            ..addAll([
              for (final d in rawDevices.whereType<Map>())
                {
                  'id': '${d['id'] ?? ''}',
                  'name': (d['deviceName'] as String?)?.isNotEmpty == true
                      ? d['deviceName'] as String
                      : 'ULVENIK Device',
                  'location': '${d['platform'] ?? 'UNKNOWN'}',
                  'active': d['id'] == AuthSessionStore.instance.deviceId
                      ? 'Active now (This device)'
                      : 'Signed in',
                },
            ]);
        }
      });
    } catch (_) {
      // Fall back gracefully when offline
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _showError(String title, String message) =>
      AppSnackbar.show(context, title: title, message: message, type: SnackbarType.error);

  Future<void> _startSetupFlow() async {
    if (_busy) return;
    if (!AuthSessionStore.instance.isAuthenticated) {
      _showError('Sign In Required', 'Sign in to set up two-factor authentication.');
      return;
    }
    _busy = true;
    try {
      final res = await UlvenikApiClient.instance.post('/auth/2fa/setup') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _secret = '${res['secret'] ?? ''}';
        _otpAuthUri = '${res['otpauth_uri'] ?? ''}';
        _code.clear();
        _inSetupFlow = true;
        _currentStep = 0;
      });
    } on ApiException catch (e) {
      if (mounted) _showError('2FA Setup Error', e.message);
    } finally {
      _busy = false;
    }
  }

  void _cancelSetupFlow() {
    setState(() {
      _inSetupFlow = false;
      _currentStep = 0;
    });
  }

  Future<void> _verifyAndEnable() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      _showError('Code Required', 'Enter the 6-digit code from your authenticator app.');
      return;
    }
    if (_busy) return;
    _busy = true;
    try {
      final res = await UlvenikApiClient.instance.post('/auth/2fa/enable', body: {'totpCode': code})
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _recoveryCodes
          ..clear()
          ..addAll([for (final c in (res['recovery_codes'] as List? ?? [])) '$c']);
        _is2FAEnabled = true;
        _currentStep = 1;
      });
    } on ApiException catch (e) {
      if (mounted) _showError('Verification Failed', e.message);
    } finally {
      _busy = false;
    }
  }

  Future<void> _openAuthenticator() async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(_otpAuthUri), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) {
      _showError('No Authenticator App Found', 'Install an authenticator app, then enter the setup key by hand.');
    }
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppSnackbar.show(context, message: message, type: SnackbarType.success);
  }

  void _confirmDisable2FA() {
    final passwordCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.cardsCarbon,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.cardBorder),
          ),
          title: UText(
            'Disable Two-Factor Authentication?',
            style: TextStyle(
              color: AppColors.primaryTextOffWhite,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Inter',
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(
                'Disabling two-factor authentication reduces your account security. Confirm your password and 6-digit authenticator code to turn it off.',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13.5,
                  height: 1.45,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordCtrl,
                obscureText: true,
                style: TextStyle(color: AppColors.primaryTextOffWhite),
                decoration: InputDecoration(
                  hintText: AppStrings.tr('Current password'),
                  hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(color: AppColors.primaryTextOffWhite),
                decoration: InputDecoration(
                  hintText: AppStrings.tr('6-digit code or recovery code'),
                  hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: UText(
                'Keep Enabled',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.errorDestructive,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () async {
                final pwd = passwordCtrl.text;
                final code = codeCtrl.text.trim();
                try {
                  if (AuthSessionStore.instance.isAuthenticated) {
                    await UlvenikApiClient.instance.post(
                      '/auth/2fa/disable',
                      body: {
                        'currentPassword': pwd,
                        if (code.length == 6) 'totpCode': code else 'recoveryCode': code,
                      },
                    );
                  }
                  if (!mounted) return;
                  if (ctx.mounted) Navigator.pop(ctx);
                  setState(() {
                    _is2FAEnabled = false;
                    _recoveryCodesRevealed = false;
                  });
                  AppSnackbar.show(
                    context,
                    title: 'Two-Factor Disabled',
                    message: 'Two-factor authentication has been turned off.',
                    type: SnackbarType.warning,
                  );
                } on ApiException catch (e) {
                  if (!mounted) return;
                  AppSnackbar.show(
                    context,
                    title: 'Disable Failed',
                    message: e.message,
                    type: SnackbarType.error,
                  );
                }
              },
              child: const UText(
                'Disable 2FA',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _requestViewRecoveryCodes() {
    final passwordCtrl = TextEditingController();
    final totpCtrl = TextEditingController();
    bool obscure = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      UText(
                        'Security Verification',
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close,
                          color: AppColors.secondaryTextStoneGrey,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  UText(
                    'Enter your password and authenticator code to create new recovery codes. Your old codes will stop working.',
                    style: TextStyle(
                      color: AppColors.secondaryTextStoneGrey,
                      fontSize: 14,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    style: TextStyle(
                      color: AppColors.primaryTextOffWhite,
                      fontFamily: 'Inter',
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('Enter account password'),
                      hintStyle: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                      ),
                      filled: true,
                      fillColor: AppColors.backgroundObsidian,
                      suffixIcon: IconButton(
                        icon: UlvenikIcon.fromMaterial(
                          obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.secondaryTextStoneGrey,
                          size: 20,
                        ),
                        onPressed: () {
                          setSheetState(() => obscure = !obscure);
                        },
                      ),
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
                        borderSide: BorderSide(
                          color: AppColors.primaryForestGreen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: totpCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: AppColors.primaryTextOffWhite),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('6-digit code'),
                      hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryForestGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        final password = passwordCtrl.text;
                        final code = totpCtrl.text.trim();
                        if (password.isEmpty || code.length != 6) {
                          _showError('Details Required', 'Enter your password and 6-digit code.');
                          return;
                        }
                        try {
                          final res = await UlvenikApiClient.instance.post(
                            '/auth/2fa/recovery-codes/regenerate',
                            body: {'currentPassword': password, 'totpCode': code},
                          ) as Map<String, dynamic>;
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (!mounted) return;
                          setState(() {
                            _recoveryCodes
                              ..clear()
                              ..addAll([for (final c in (res['recovery_codes'] as List? ?? [])) '$c']);
                            _recoveryCodesRevealed = true;
                          });
                        } on ApiException catch (e) {
                          if (mounted) _showError('Couldn’t Create Codes', e.message);
                        }
                      },
                      child: const UText(
                        'Create New Codes',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_inSetupFlow,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelSetupFlow();
      },
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        elevation: 0,
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back,
            color: AppColors.primaryTextOffWhite,
            size: 18,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: UText(
          'Two-Factor Authentication',
          style: TextStyle(
            color: AppColors.primaryTextOffWhite,
            fontWeight: FontWeight.w700,
            fontSize: 18,
            fontFamily: 'Inter',
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: AppColors.cardBorder,
            height: 1.0,
          ),
        ),
      ),
      body: _inSetupFlow
          ? _buildSetupFlowBody()
          : (_is2FAEnabled ? _buildEnabledState() : _buildNotEnabledState()),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // NOT ENABLED STATE (Image 3)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildNotEnabledState() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      'SECURITY STATUS',
                      style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(18),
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
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(Icons.shield_outlined,
                                      color: AppColors.secondaryTextStoneGrey,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Flexible(
                                      child: UText(
                                        'Two-Factor Authentication',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: AppColors.primaryTextOffWhite,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: false,
                                activeTrackColor: AppColors.primaryForestGreen,
                                onChanged: (val) {
                                  if (val) _startSetupFlow();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC75D5D)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const UText(
                              'NOT ENABLED',
                              style: TextStyle(
                                color: Color(0xFFE57373),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          UText(
                            'Add an extra layer of security to help protect your account if your password is ever compromised.',
                            style: TextStyle(
                              color: AppColors.secondaryTextStoneGrey,
                              fontSize: 13,
                              height: 1.45,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    UText(
                      'VERIFICATION METHOD',
                      style: TextStyle(
                        color: AppColors.secondaryTextStoneGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.cardsCarbon,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            leading: Icon(Icons.phone_android_rounded,
                              color: AppColors.secondarySage,
                            ),
                            title: UText(
                              'Authentication App',
                              style: TextStyle(
                                color: AppColors.primaryTextOffWhite,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryForestGreen
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: AppColors.primaryForestGreen
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: UText(
                                    'RECOMMENDED',
                                    style: TextStyle(
                                      color: AppColors.secondarySage,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                UlvenikIcon(UlvenikIcons.details,
                                  color: AppColors.secondaryTextStoneGrey,
                                  size: 20,
                                ),
                              ],
                            ),
                            onTap: _startSetupFlow,
                          ),
                          Divider(color: AppColors.cardBorder, height: 1),
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            leading: Icon(Icons.key_rounded,
                              color: AppColors.secondaryTextStoneGrey,
                            ),
                            title: UText(
                              'Passkey / Security Key',
                              style: TextStyle(
                                color: AppColors.secondaryTextStoneGrey,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                fontFamily: 'Inter',
                              ),
                            ),
                            subtitle: UText(
                              'Coming soon',
                              style: TextStyle(
                                color: AppColors.secondaryTextStoneGrey,
                                fontSize: 12,
                                fontFamily: 'Inter',
                              ),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: UText(
                                'SOON',
                                style: TextStyle(
                                  color: AppColors.secondaryTextStoneGrey,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryForestGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _startSetupFlow,
                icon: const Icon(Icons.shield_outlined, size: 20),
                label: const UText(
                  'Set Up Two-Factor Authentication',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // ENABLED STATE (Image 4)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildEnabledState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Security Status Card
          Container(
            padding: const EdgeInsets.all(18),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryForestGreen
                            .withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: AppColors.primaryForestGreen
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: UText(
                        'ENABLED',
                        style: TextStyle(
                          color: AppColors.secondarySage,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: true,
                      activeTrackColor: AppColors.primaryForestGreen,
                      onChanged: (val) {
                        if (!val) _confirmDisable2FA();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                UText(
                  'Your account is protected with an additional layer of security. A verification code is required when signing in from an unrecognised device.',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                    height: 1.45,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          // Recovery Codes Section
          UText(
            'RECOVERY CODES',
            style: TextStyle(
              color: AppColors.secondaryTextStoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UText(
                  'Store these codes securely. They can be used to access your account if you lose your authentication device.',
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 13,
                    height: 1.45,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 16),
                if (!_recoveryCodesRevealed)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: AppColors.primaryForestGreen),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _requestViewRecoveryCodes,
                        icon: Icon(Icons.lock_open_rounded,
                          color: AppColors.secondarySage,
                          size: 18,
                        ),
                        label: UText(
                          'Get New Recovery Codes',
                          style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ),
                  )
                else ...[
                  // Grid of codes
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _recoveryCodes.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 3.6,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 8,
                    ),
                    itemBuilder: (context, index) {
                      return Row(
                        children: [
                          Expanded(
                            child: UText(
                              _recoveryCodes[index],
                              style: TextStyle(
                                color: AppColors.primaryTextOffWhite,
                                fontSize: 14,
                                fontFamily: 'monospace',
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(Icons.check,
                            size: 14,
                            color: AppColors.secondarySage,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _copy(_recoveryCodes.join('\n'), 'Recovery codes copied.'),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const UText('Copy'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),

          // Signed-in devices (managed from Signed In Devices)
          if (_trustedDevices.isNotEmpty) ...[
          UText(
            'SIGNED-IN DEVICES',
            style: TextStyle(
              color: AppColors.secondaryTextStoneGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: _trustedDevices.map((dev) {
                final isLast = _trustedDevices.indexOf(dev) ==
                    _trustedDevices.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          UlvenikIcon.fromMaterial(
                            dev['name']!.contains('Mac')
                                ? Icons.laptop_mac_rounded
                                : Icons.phone_iphone_rounded,
                            color: AppColors.secondaryTextStoneGrey,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                UText(
                                  dev['name']!,
                                  style: TextStyle(
                                    color: AppColors.primaryTextOffWhite,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                UText(
                                  '${dev['location']} · ${dev['active']}',
                                  style: TextStyle(
                                    color: AppColors.secondaryTextStoneGrey,
                                    fontSize: 12,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      Divider(color: AppColors.cardBorder, height: 1),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 28),
          ],

          // Danger Zone
          const UText(
            'DANGER ZONE',
            style: TextStyle(
              color: Color(0xFFE57373),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF8B3A3A)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _confirmDisable2FA,
              child: const UText(
                'Disable Two-Factor Authentication',
                style: TextStyle(
                  color: Color(0xFFE57373),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // SETUP FLOW: link an authenticator, then save the recovery codes.
  Widget _buildSetupFlowBody() {
    final muted = TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45);
    final strong = TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600);
    final primary = ElevatedButton.styleFrom(
      minimumSize: const Size(double.infinity, 50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: _currentStep == 0
          ? [
              UText('1. Add this setup key to your authenticator app.', style: muted),
              const SizedBox(height: 12),
              SelectableText(_secret, style: strong.copyWith(letterSpacing: 1.5, fontFamily: 'monospace')),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => _copy(_secret, 'Setup key copied.'), child: const UText('Copy Setup Key')),
              OutlinedButton(onPressed: _openAuthenticator, child: const UText('Open Authenticator App')),
              const SizedBox(height: 20),
              UText('2. Enter the 6-digit code it shows.', style: muted),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: strong,
                decoration: InputDecoration(hintText: AppStrings.tr('6-digit code'), hintStyle: muted),
              ),
              const SizedBox(height: 12),
              ElevatedButton(style: primary, onPressed: _verifyAndEnable, child: const UText('Turn On')),
            ]
          : [
              UText('Two-factor authentication is on.', style: strong),
              const SizedBox(height: 8),
              UText('Save these recovery codes somewhere safe. Each one works once, and they are shown only now.', style: muted),
              const SizedBox(height: 16),
              SelectableText(_recoveryCodes.join('\n'), style: strong.copyWith(height: 1.8, fontFamily: 'monospace')),
              const SizedBox(height: 16),
              OutlinedButton(
                  onPressed: () => _copy(_recoveryCodes.join('\n'), 'Recovery codes copied.'),
                  child: const UText('Copy Codes')),
              const SizedBox(height: 8),
              ElevatedButton(style: primary, onPressed: _cancelSetupFlow, child: const UText('Done')),
            ],
    );
  }
}
