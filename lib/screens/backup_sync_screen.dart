import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../l10n/app_strings.dart';
import '../services/sync_engine.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_icon.dart';

/// Real sync status and the media actually stored through the app.
class BackupSyncScreen extends StatefulWidget {
  const BackupSyncScreen({super.key});

  @override
  State<BackupSyncScreen> createState() => _BackupSyncScreenState();
}

class _BackupSyncScreenState extends State<BackupSyncScreen> {
  bool _busy = false;

  Future<void> _sync() async {
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await SyncEngine.instance.syncNow();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    AppSnackbar.show(context,
        message: ok ? 'Sync complete' : 'Couldn’t sync. Your data is saved on this device.',
        type: ok ? SnackbarType.success : SnackbarType.error);
  }

  void _showConflictReviewSheet(BuildContext context, SyncEngine engine) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UText(
                'Sync Conflicts – Review Required',
                style: TextStyle(
                  color: AppColors.primaryTextOffWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              UText(
                '${engine.openConflictsCount} record(s) were modified on another device. Run Sync Now to pull the latest changes or review conflicting edits.',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.of(sheetCtx).pop();
                          _sync();
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.sync, size: 18),
                  label: const UText('Sync & Reconcile Now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final engine = SyncEngine.instance;
    Widget row(IconData icon, String label, String value, {Color? valueColor}) =>
        ListTile(
          leading: Icon(icon, color: AppColors.secondaryTextStoneGrey),
          title: UText(label,
              style: TextStyle(
                  color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
          subtitle: UText(value,
              style: TextStyle(
                  color: valueColor ?? AppColors.secondaryTextStoneGrey,
                  fontSize: 13)),
        );
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: UText('Storage & Sync',
            style: TextStyle(
                color: AppColors.primaryTextOffWhite,
                fontSize: 18,
                fontWeight: FontWeight.w600)),
        leading: IconButton(
          tooltip: AppStrings.tr('Back'),
          icon: UlvenikIcon(UlvenikIcons.back,
              color: AppColors.secondaryTextStoneGrey),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([MediaStore.instance, engine]),
        builder: (context, _) {
          final hasConflicts = engine.openConflictsCount > 0;
          final statusText = hasConflicts
              ? 'Sync Conflicts – Review Required'
              : (engine.isRunning
                  ? 'Syncing…'
                  : (engine.pendingCount > 0
                      ? '${engine.pendingCount} pending'
                      : (engine.lastSyncedAt != null
                          ? 'Synced'
                          : 'Not synced yet')));

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              if (hasConflicts) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.errorDestructive.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.destructiveText.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          color: AppColors.destructiveText, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UText(
                              'Sync Conflicts – Review Required',
                              style: TextStyle(
                                color: AppColors.primaryTextOffWhite,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            UText(
                              '${engine.openConflictsCount} conflict(s) require attention.',
                              style: TextStyle(
                                color: AppColors.secondaryTextStoneGrey,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _showConflictReviewSheet(context, engine),
                        child: UText(
                          'Review',
                          style: TextStyle(
                            color: AppColors.destructiveText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Card(
                color: AppColors.cardsCarbon,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.cardBorder)),
                child: Column(children: [
                  row(
                    hasConflicts
                        ? Icons.warning_amber_rounded
                        : Icons.sync_outlined,
                    'Sync status',
                    statusText,
                    valueColor: hasConflicts ? AppColors.destructiveText : null,
                  ),
                  row(Icons.cloud_done_outlined, 'Last successful sync',
                      lastSyncLabel()),
                  row(Icons.pending_outlined, 'Changes waiting to sync',
                      '${engine.pendingCount}'),
                  row(Icons.photo_library_outlined,
                      'Media added on this device',
                      MediaStore.instance.usedLabel),
                ]),
              ),
              const SizedBox(height: 14),
              Card(
                color: AppColors.cardsCarbon,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.cardBorder)),
                child: Column(children: [
                  SwitchListTile(
                    activeThumbColor: AppColors.primaryForestGreen,
                    title: UText('Auto-Sync',
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 14.5)),
                    subtitle: UText(
                        'Automatically sync changes in the background.',
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12.5)),
                    value: engine.autoSyncEnabled,
                    onChanged: (v) => engine.setAutoSyncEnabled(v),
                  ),
                  Divider(height: 1, color: AppColors.cardBorder),
                  SwitchListTile(
                    activeThumbColor: AppColors.primaryForestGreen,
                    title: UText('Sync over Mobile Data',
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontSize: 14.5)),
                    subtitle: UText(
                        'Allow cloud backup and sync when off Wi-Fi.',
                        style: TextStyle(
                            color: AppColors.secondaryTextStoneGrey,
                            fontSize: 12.5)),
                    value: engine.allowMobileData,
                    onChanged: (v) => engine.setAllowMobileData(v),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _sync,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryForestGreen,
                  foregroundColor: AppColors.onForestGreen,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync, size: 18),
                label: const UText('Sync Now'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Time of the last sync that actually succeeded.
String lastSyncLabel() {
  final at = SyncEngine.instance.lastSyncedAt;
  if (at == null) return 'Not synced yet';
  final local = at.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final dd = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$dd ${months[local.month - 1]} ${local.year}, $hh:$mm';
}
