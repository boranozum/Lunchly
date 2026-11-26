import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/brand_lockup.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// The profile page's sign-off (logo placement 15): the logo in one muted
/// colour and the app's version and build, read from the installed app so it
/// follows `version:` in pubspec.yaml. Handy when someone reports a bug.
class VersionFooter extends StatefulWidget {
  const VersionFooter({
    super.key,
    this.loadInfo = PackageInfo.fromPlatform,
    this.onTap,
  });

  /// Where the version comes from; tests pass their own.
  final Future<PackageInfo> Function() loadInfo;

  /// Opens the release notes ("Yenilikler"); null makes it plain text.
  final VoidCallback? onTap;

  @override
  State<VersionFooter> createState() => _VersionFooterState();
}

class _VersionFooterState extends State<VersionFooter> {
  late final Future<PackageInfo> _info = widget.loadInfo();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final footer = Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Column(
        children: [
          // 19 px type makes the lockup about 103 px wide: above the 96 px
          // minimum, small enough to stay quiet.
          LunchlyLockup(fontSize: 19, animate: false, color: c.ink3),
          const SizedBox(height: 8),
          FutureBuilder(
            future: _info,
            builder: (context, snap) {
              final info = snap.data;
              // Keep the line's height while loading so nothing jumps.
              return Text(
                info == null
                    ? ''
                    : l10n.appVersion(info.version, info.buildNumber),
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
            },
          ),
        ],
      ),
    );
    final onTap = widget.onTap;
    if (onTap == null) return footer;
    return Semantics(
      button: true,
      hint: l10n.whatsNewTitle,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: footer,
      ),
    );
  }
}
