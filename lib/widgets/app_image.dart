import 'package:flutter/widgets.dart';

/// Returns an offline-safe [ImageProvider] for bundled `assets/` paths and falls
/// back to [NetworkImage] only when a remote URL is supplied.
ImageProvider appImageProvider(String src) {
  if (src.startsWith('assets/')) return AssetImage(src);
  return NetworkImage(src);
}

/// Renders either an asset image or a network image seamlessly from [src].
Widget appImage(
  String src, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  AlignmentGeometry alignment = Alignment.center,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  if (src.startsWith('assets/')) {
    return Image.asset(
      src,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      errorBuilder: errorBuilder,
    );
  }
  return Image.network(
    src,
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    errorBuilder: errorBuilder,
  );
}
