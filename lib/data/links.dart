import 'package:url_launcher/url_launcher.dart';

/// Public pages the app links to. The privacy policy lives on Cloudflare Pages
/// (project qori-legal in the team account); its source is `legal/` in this repo.
class Links {
  static final privacyPolicy = Uri.parse('https://qori-legal.pages.dev/privacy');

  /// Opens [url] in the browser; false when nothing could open it.
  static Future<bool> open(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
