import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import 'theme.dart';

/// The website's privacy policy and support pages (site/ in the repo,
/// served at lunchlyapp.fyi). Each page has a Turkish and an English
/// section; the fragment jumps to the one in the app's language.
Uri privacyPolicyUri(String languageCode) =>
    Uri.https('lunchlyapp.fyi', '/privacy', null).replace(
      fragment: languageCode == 'en' ? 'en' : 'tr',
    );

Uri supportUri(String languageCode) =>
    Uri.https('lunchlyapp.fyi', '/support', null).replace(
      fragment: languageCode == 'en' ? 'en' : 'tr',
    );

Future<void> _openInBrowser(Uri uri) async {
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// "Gizlilik politikası · Destek": small muted links that open the pages
/// in the browser. Apple asks for the privacy policy to be reachable inside
/// the app (Guideline 5.1.1(i)); it sits on the sign-in screen and in the
/// profile sheet.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key, this.showSupport = true, this.open});

  /// Whether to show the support link next to the privacy policy.
  final bool showSupport;

  /// Opens a link; tests pass their own. Defaults to the external browser.
  final Future<void> Function(Uri uri)? open;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final openUri = open ?? _openInBrowser;
    final style = TextStyle(
      color: c.ink3,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );

    Widget link(String label, Uri uri) => Semantics(
      link: true,
      child: InkWell(
        onTap: () => openUri(uri),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          // Keeps the tap target comfortable around small text.
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: style.copyWith(decoration: TextDecoration.underline),
              ),
            ),
          ),
        ),
      ),
    );

    // Wraps onto two lines with large text sizes instead of overflowing.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        link(l10n.privacyPolicy, privacyPolicyUri(lang)),
        if (showSupport) ...[
          ExcludeSemantics(child: Text('·', style: style)),
          link(l10n.support, supportUri(lang)),
        ],
      ],
    );
  }
}
