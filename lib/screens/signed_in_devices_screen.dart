import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../l10n/app_strings.dart';

String _fallbackDeviceLabel([String? platform]) {
  switch (platform?.toUpperCase()) {
    case 'ANDROID':
      return 'Android device';
    case 'IOS':
      return 'iPhone or iPad';
    case 'MACOS':
      return 'Mac';
    case 'WINDOWS':
      return 'Windows PC';
    case 'LINUX':
      return 'Linux device';
    case 'WEB':
      return 'Web browser';
  }
  if (kIsWeb) return 'Web browser';
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Android device',
    TargetPlatform.iOS => 'iPhone or iPad',
    TargetPlatform.macOS => 'Mac',
    TargetPlatform.windows => 'Windows PC',
    TargetPlatform.linux => 'Linux device',
    _ => 'This device',
  };
}

/// Signed-in Devices: loads live active sessions from `/api/v1/auth/devices`
/// and lets the user revoke any other connected device immediately.
class SignedInDevicesScreen extends StatefulWidget {
  const SignedInDevicesScreen({super.key});

  @override
  State<SignedInDevicesScreen> createState() => _SignedInDevicesScreenState();
}

class _SignedInDevicesScreenState extends State<SignedInDevicesScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _devices = [];
  final Set<String> _revoking = {};

  @override
  void initState() {
    super.initState();
    if (!AuthSessionStore.instance.isAuthenticated) {
      _loading = false;
      _devices = [];
    } else {
      _loadDevices(notifyStart: false);
    }
  }

  Future<void> _loadDevices({bool notifyStart = true}) async {
    if (notifyStart && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    if (!AuthSessionStore.instance.isAuthenticated) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _devices = [];
      });
      return;
    }
    try {
      final raw = await UlvenikApiClient.instance.get('/auth/devices');
      final list = raw is List
          ? raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load connected devices right now.';
        _loading = false;
      });
    }
  }

  String _deviceIdOf(Map<String, dynamic> d) =>
      '${d['device_id'] ?? d['id'] ?? ''}';

  Future<void> _revokeDevice(String deviceId, String label) async {
    if (deviceId.isEmpty) {
      AppSnackbar.show(
        context,
        title: 'Revoke Failed',
        message: 'Device ID is missing. Pull down to refresh and try again.',
        type: SnackbarType.error,
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardsCarbon,
        title: UText(
          'Sign Out Device?',
          style: TextStyle(color: AppColors.primaryTextOffWhite),
        ),
        content: UText(
          'Sign out $label and revoke its active session?',
          style: TextStyle(color: AppColors.secondaryTextStoneGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: UText('Cancel', style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: UText('Sign Out', style: TextStyle(color: AppColors.destructiveText)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _revoking.add(deviceId));
    try {
      await UlvenikApiClient.instance.delete('/auth/devices/$deviceId');
      if (!mounted) return;
      setState(() {
        _devices.removeWhere((d) => _deviceIdOf(d) == deviceId);
        _revoking.remove(deviceId);
      });
      AppSnackbar.show(
        context,
        title: 'Device Signed Out',
        message: '$label has been signed out and its tokens revoked.',
        type: SnackbarType.success,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _revoking.remove(deviceId));
      AppSnackbar.show(
        context,
        title: 'Revoke Failed',
        message: e.message,
        type: SnackbarType.error,
      );
    }
  }

  String _formatLastActive(Object? raw) {
    if (raw is! String) return 'Active recently';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return 'Active recently';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return 'Active now';
    if (diff.inHours < 1) return 'Active ${diff.inMinutes}m ago';
    if (diff.inDays < 1) return 'Active ${diff.inHours}h ago';
    return 'Active ${diff.inDays}d ago';
  }

  IconData _platformIcon(String platform) => switch (platform.toUpperCase()) {
        'IOS' || 'ANDROID' => Icons.smartphone_outlined,
        'WEB' => Icons.public_outlined,
        _ => Icons.laptop_mac_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final currentDeviceId = AuthSessionStore.instance.deviceId;
    return HealthScaffold(
      title: 'Signed-in Devices',
      body: RefreshIndicator(
        onRefresh: _loadDevices,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            UText(
              'Manage devices currently signed in to your Ulvenik account. Revoking a device signs it out immediately.',
              style: TextStyle(
                color: AppColors.secondaryTextStoneGrey,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              HealthCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      _error!,
                      style: TextStyle(
                        color: AppColors.primaryTextOffWhite,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _loadDevices,
                      child: const UText('Retry'),
                    ),
                  ],
                ),
              )
            else if (_devices.isEmpty)
              HealthCard(
                child: Row(
                  children: [
                    Icon(Icons.smartphone_outlined,
                        color: AppColors.primaryForestGreen, size: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UText(
                            _fallbackDeviceLabel(),
                            style: TextStyle(
                              color: AppColors.primaryTextOffWhite,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          UText(
                            'This device · Active now',
                            style: TextStyle(
                              color: AppColors.secondaryTextStoneGrey,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryForestGreen
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: UText(
                        'Current',
                        style: TextStyle(
                          color: AppColors.primaryForestGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final d in _devices) ...[
                _buildDeviceCard(
                  d,
                  isCurrent: d['is_current'] == true ||
                      _deviceIdOf(d) == currentDeviceId,
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceCard(Map<String, dynamic> d, {required bool isCurrent}) {
    final id = _deviceIdOf(d);
    final platform = '${d['platform'] ?? 'UNKNOWN'}';
    final rawName = (d['device_name'] ?? d['deviceName']) as String?;
    final name = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim()
        : _fallbackDeviceLabel(platform);
    final subtitle =
        '$platform · ${_formatLastActive(d['last_active_at'] ?? d['lastActiveAt'])}';
    final isBusy = _revoking.contains(id);

    return HealthCard(
      child: Row(
        children: [
          Icon(_platformIcon(platform),
              color: AppColors.primaryForestGreen, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UText(
                  name,
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                UText(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.secondaryTextStoneGrey,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (isCurrent)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryForestGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: UText(
                'Current',
                style: TextStyle(
                  color: AppColors.primaryForestGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            TextButton(
              onPressed: isBusy ? null : () => _revokeDevice(id, name),
              child: isBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : UText(
                      'Sign out',
                      style: TextStyle(
                        color: AppColors.errorDestructive,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}
