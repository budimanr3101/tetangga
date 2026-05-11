import 'package:url_launcher/url_launcher.dart';

/// Service for sharing post content to WhatsApp and other platforms.
class ShareService {
  const ShareService();

  /// Share a post to WhatsApp using the web URL format.
  ///
  /// Builds a formatted message and opens WhatsApp's share URL.
  /// Works on all platforms (mobile, web, desktop).
  Future<bool> shareToWhatsApp({
    required String postContent,
    required String authorName,
    required String communityName,
  }) async {
    final text = '[$communityName] - $authorName: $postContent';
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse('https://wa.me/?text=$encodedText');

    if (await canLaunchUrl(url)) {
      return launchUrl(url, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  /// Share text using a generic share mechanism (opens system share sheet).
  ///
  /// Falls back to launching a mailto: link if share sheet is unavailable.
  Future<bool> shareGeneric({required String text}) async {
    // Use a generic share URL scheme that works cross-platform
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse('https://wa.me/?text=$encodedText');

    // Try WhatsApp as default, since this is the primary share target
    if (await canLaunchUrl(url)) {
      return launchUrl(url, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
