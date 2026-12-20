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

  @override
  Widget build(BuildContext context) {
    final engine = SyncEngine.instance;
    Widget row(IconData icon, String label, String value) => ListTile(
          leading: Icon(icon, color: AppColors.secondaryTextStoneGrey),
          title: UText(label, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5)),
          subtitle: UText(value, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
        );
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: UText('Storage & Sync',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
        leading: IconButton(
          tooltip: AppStrings.tr('Back'),
          icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.secondaryTextStoneGrey),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListenableBuilder(
        listenable: MediaStore.instance,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Card(
              color: AppColors.cardsCarbon,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.cardBorder)),
              child: Column(children: [
                row(Icons.cloud_done_outlined, 'Last successful sync', lastSyncLabel()),
                row(Icons.pending_outlined, 'Changes waiting to sync', '${engine.pendingCount}'),
                row(Icons.photo_library_outlined, 'Media added on this device',
                    MediaStore.instance.usedLabel),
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
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync, size: 18),
              label: const UText('Sync Now'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Time of the last sync that actually succeeded.
String lastSyncLabel() {
  final at = SyncEngine.instance.lastSyncedAt;
  if (at == null) return 'Not synced yet';
  final age = DateTime.now().difference(at);
  if (age.inMinutes < 1) return 'Just now';
  if (age.inHours < 1) return '${age.inMinutes} min ago';
  if (age.inDays < 1) return '${age.inHours} h ago';
  return '${age.inDays} d ago';
}
