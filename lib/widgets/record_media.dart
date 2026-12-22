import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../screens/media_viewer_screen.dart';
import '../theme/app_colors.dart';
import '../l10n/app_strings.dart';
import 'media_thumb.dart';

/// The files attached to a record, as previews that open in the viewer.
class RecordMedia extends StatelessWidget {
  final String dog;
  final List<String> names;
  final String? linkKey; // narrows same-named files to this record's
  const RecordMedia({super.key, required this.dog, required this.names, this.linkKey});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MediaStore.instance,
      builder: (context, _) {
        final all = MediaStore.instance.items(dog);
        final found = [
          for (final n in names)
            (
              name: n,
              item: all.where((i) => i.name == n && i.links.any((l) => l.key == linkKey)).firstOrNull ??
                  all.where((i) => i.name == n).firstOrNull,
            )
        ];
        final items = [for (final f in found) if (f.item != null) f.item!];
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final f in found)
            InkWell(
              onTap: f.item == null
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => MediaViewerScreen(
                                dogName: dog,
                                items: items,
                                initialIndex: items.indexOf(f.item!),
                                originRecordKey: linkKey)),
                      ),
              child: SizedBox(
                width: 84,
                child: Column(children: [
                  MediaThumb(
                      type: f.item?.type ?? mediaTypeFor(f.name),
                      path: f.item?.path,
                      url: f.item?.remoteUrl,
                      size: 84),
                  const SizedBox(height: 4),
                  UText(f.item?.displayTitle ?? f.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 11.5)),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}
