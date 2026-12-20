import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const _channel = MethodChannel('ulvenik/email');

/// Opens the phone's mail inbox (not a new message). Returns false when no
/// mail app could be opened, so the caller can show instructions instead.
Future<bool> openEmailInbox() async {
  try {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return await _channel.invokeMethod<bool>('openInbox') ?? false;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return await launchUrl(Uri.parse('message://'), mode: LaunchMode.externalApplication);
    }
  } catch (_) {}
  return false;
}
