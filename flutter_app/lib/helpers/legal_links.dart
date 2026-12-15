import 'package:url_launcher/url_launcher.dart';

/// Legal pages of the app on the website (321vegan-www). The privacy policy
/// is a section of the terms (CGU) page.
const kTermsUrl = 'https://321vegan.fr/cgu';
const kPrivacyPolicyUrl = 'https://321vegan.fr/cgu#confidentialite';
const kLegalNoticeUrl = 'https://321vegan.fr/mentions-legales';

/// Opens a legal page in the browser.
Future<void> openLegalPage(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
