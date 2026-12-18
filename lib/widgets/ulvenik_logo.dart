import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../data/app_settings.dart';

/// The approved Ulvenik brand marks rendered as crisp resolution-independent SVGs.
///
/// [UlvenikLogo.full] is the complete stacked logo (mountain, wordmark and
/// "The journey builds the wolf." slogan), [UlvenikLogo.mountain] is the
/// mountain mark on its own, and [UlvenikLogo.wordmark] is the ULVENIK
/// lettering on its own for compact headers.
///
/// The dark-ink variant is selected automatically in Light theme so the mark
/// stays legible on a light background unless [forceLight] is true.
class UlvenikLogo extends StatelessWidget {
  final String _lightAsset;
  final String _darkAsset;
  final double? width;
  final double? height;
  final double _lightAspectRatio;
  final double _darkAspectRatio;

  /// Pins the light-ink (white) mark regardless of the app theme — for a
  /// screen with its own fixed dark backdrop (a photo or video, not the app surface).
  final bool forceLight;

  const UlvenikLogo.full({super.key, this.width, this.height, this.forceLight = false})
      : _lightAsset = 'assets/images/logo_full.svg',
        _darkAsset = 'assets/images/logo_full_dark.svg',
        _lightAspectRatio = 6000 / 2649,
        _darkAspectRatio = 2997 / 1406;

  const UlvenikLogo.mountain({super.key, this.width, this.height, this.forceLight = false})
      : _lightAsset = 'assets/images/logo_mountain_white.svg',
        _darkAsset = 'assets/images/logo_mountain_dark.svg',
        _lightAspectRatio = 3014 / 1126,
        _darkAspectRatio = 2400 / 897;

  const UlvenikLogo.wordmark({super.key, this.width, this.height, this.forceLight = false})
      : _lightAsset = 'assets/images/logo_wordmark.svg',
        _darkAsset = 'assets/images/logo_wordmark_dark.svg',
        _lightAspectRatio = 5900 / 496,
        _darkAspectRatio = 1694 / 143;

  @override
  Widget build(BuildContext context) {
    // "Light" asset = light-coloured ink, for a dark background; chosen when
    // the app itself is NOT in Light theme (i.e. the surface behind it is dark).
    final useLightInk = forceLight || AppSettings.instance.isDark;
    final asset = useLightInk ? _lightAsset : _darkAsset;
    final aspectRatio = useLightInk ? _lightAspectRatio : _darkAspectRatio;
    final w = width ?? (height != null ? height! * aspectRatio : null);
    final h = height ?? (width != null ? width! / aspectRatio : null);
    return Semantics(
      label: 'Ulvenik',
      image: true,
      child: SvgPicture.asset(
        asset,
        width: w,
        height: h,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}
