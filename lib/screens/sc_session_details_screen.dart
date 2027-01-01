import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../data/sc_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/media_thumb.dart';
import '../widgets/session_items_picker.dart';
import '../widgets/session_rating.dart';
import '../widgets/ulvenik_icon.dart';
import 'sc_record_session_screen.dart';
import 'media_viewer_screen.dart';
import '../l10n/app_strings.dart';

String scFormatValue(SCValue v) {
  final n = v.value == v.value.roundToDouble() ? v.value.toStringAsFixed(0) : v.value.toString();
  return v.unit.isEmpty ? n : '$n ${v.unit}';
}

/// Exact duration: "11s", "1m 20s", "25m", "1h 5m".
String scDurationSeconds(int seconds) {
  final h = seconds ~/ 3600, m = seconds % 3600 ~/ 60, s = seconds % 60;
  final parts = [if (h > 0) '${h}h', if (m > 0) '${m}m', if (s > 0) '${s}s'];
  return parts.isEmpty ? '0m' : parts.join(' ');
}

/// S&C Session Details. ⋮ → Edit Session | Delete Session (no Archive).
class SCSessionDetailsScreen extends StatelessWidget {
  final String dogName;
  final String sessionId;
  const SCSessionDetailsScreen({super.key, required this.dogName, required this.sessionId});

  @override
  Widget build(BuildContext context) {
    final store = SCStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, MediaStore.instance]),
      builder: (context, _) {
        final s = store.session(dogName, sessionId);
        if (s == null) return const HealthScaffold(title: 'Session Details', body: SizedBox.shrink());

        Widget section(String title, Widget child) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionLabel(title),
                child,
              ]),
            );

        return HealthScaffold(
          title: 'Session Details',
          actions: [
            IconButton(
              tooltip: AppStrings.tr('More'),
              icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.cardsCarbon,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ListTile(
                        leading: UlvenikIcon(UlvenikIcons.edit, color: AppColors.primaryTextOffWhite),
                        title: UText('Edit Session', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => SCRecordSessionScreen(dogName: dogName, session: s)),
                          );
                        },
                      ),
                      ListTile(
                        leading: Icon(Icons.delete_outline, color: AppColors.destructiveText),
                        title: UText('Delete Session', style: TextStyle(color: AppColors.destructiveText)),
                        onTap: () async {
                          Navigator.pop(ctx);
                          final ok = await confirmDelete(context,
                              title: 'Delete session?',
                              message:
                                  'This session will be permanently deleted and removed from your statistics.');
                          if (!ok || !context.mounted) return;
                          MediaStore.instance.unlinkRecord(dogName, 'sc:${s.id}');
                          store.deleteSession(dogName, s.id);
                          AppSnackbar.show(context, message: 'Session deleted', type: SnackbarType.success);
                          Navigator.pop(context);
                        },
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              UText(s.name,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              UText('${fmtDate(s.at)} · ${fmtTime(s.at)}',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
              if (s.durationSeconds != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: UText('Duration: ${scDurationSeconds(s.durationSeconds!)}',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                ),
              const SizedBox(height: 22),
              section(
                'Activities',
                Column(children: [
                  for (final e in s.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HealthCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          UText(e.activityName,
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                          if (e.values.isEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: UText('No measurements recorded',
                                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                            ),
                          for (final m in SCMeasure.values)
                            if (e.values.containsKey(m))
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(children: [
                                  Expanded(
                                    child: UText(m.label,
                                        style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5)),
                                  ),
                                  UText(scFormatValue(e.values[m]!),
                                      style: TextStyle(
                                          color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
                                ]),
                              ),
                        ]),
                      ),
                    ),
                ]),
              ),
              if (s.rewards.isNotEmpty)
                section(SessionItemKind.rewards.usedTitle, UText(s.rewards.join(', '), style: _body)),
              if (s.equipment.isNotEmpty)
                section(SessionItemKind.equipment.usedTitle, UText(s.equipment.join(', '), style: _body)),
              if (s.notes.isNotEmpty) section('Notes', UText(s.notes, style: _body)),
              if (s.media.isNotEmpty)
                section(
                  'Photos and Videos',
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [for (final n in s.media) _media(context, n)],
                  ),
                ),
              if (s.rating != null)
                section('Session Rating', SessionRatingBadge(rating: s.rating)),
            ],
          ),
        );
      },
    );
  }

  /// One attachment thumbnail card without raw technical filenames.
  Widget _media(BuildContext context, String name) {
    final all = MediaStore.instance.items(dogName).where((i) => i.name == name).toList();
    final item = all.where((i) => i.links.any((l) => l.key == 'sc:$sessionId')).firstOrNull ?? all.firstOrNull;
    final type = item?.type ?? mediaTypeFor(name);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: item == null
          ? null
          : () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => MediaViewerScreen(dogName: dogName, items: [item], initialIndex: 0)),
              ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MediaThumb(type: type, path: item?.path, url: item?.remoteUrl, size: 72),
          if (item == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: UText(
                'Not available on this device',
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 11),
              ),
            )
          else if (item.uploadFailed) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: UText(
                'Upload failed',
                style: TextStyle(color: Colors.redAccent, fontSize: 11),
              ),
            ),
            TextButton(
              onPressed: () => MediaStore.instance.retryUpload(dogName, item),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const UText('Retry'),
            ),
          ],
        ],
      ),
    );
  }

  static TextStyle get _body => TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, height: 1.45);
}
