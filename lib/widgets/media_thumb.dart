import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../theme/app_colors.dart';

/// Small square preview of an attachment: the picture itself for photos, a play
/// badge for videos, and an icon when the file can't be shown.
class MediaThumb extends StatelessWidget {
  final MediaType type;
  final String? path;
  final String? url;
  final double size;
  const MediaThumb({super.key, required this.type, this.path, this.url, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final icon = Center(
      child: Icon(
        type == MediaType.video ? Icons.play_circle_outline : Icons.image_outlined,
        size: size * 0.5,
        color: AppColors.secondaryTextStoneGrey,
      ),
    );
    Widget child = icon;
    if (type == MediaType.photo) {
      if (!kIsWeb && path != null && path!.isNotEmpty) {
        child = Image.file(File(path!), fit: BoxFit.cover, cacheWidth: 200, errorBuilder: (_, _, _) => icon);
      } else if ((url ?? '').isNotEmpty) {
        child = Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => icon);
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(width: size, height: size, color: AppColors.surfaceElevated, child: child),
    );
  }
}
