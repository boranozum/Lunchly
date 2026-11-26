import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/brand_lockup.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'app_requirements.dart';

/// Sits above sign-in. When the installed build is below the server's
/// minimum it shows [UpdateRequiredScreen] (design frames 7–9) in place of
/// the app; otherwise the app, with the checker available to
/// [UpdateBanner] below it.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child, this.checker});

  final Widget child;

  /// Injectable for tests; defaults to one that asks Supabase.
  final UpdateChecker? checker;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  late final UpdateChecker _checker = widget.checker ?? UpdateChecker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checker.check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checker.check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.checker == null) _checker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _UpdateScope(
      notifier: _checker,
      child: ListenableBuilder(
        listenable: _checker,
        builder: (context, child) => _checker.blocked
            ? UpdateRequiredScreen(
                requirements: _checker.requirements!,
                installed: _checker.installedApp!,
              )
            : child!,
        child: widget.child,
      ),
    );
  }
}

class _UpdateScope extends InheritedNotifier<UpdateChecker> {
  const _UpdateScope({required super.notifier, required super.child});
}

Future<void> _openUpdate(BuildContext context, String url) async {
  final l10n = AppLocalizations.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) showMessage(context, l10n.updateOpenFailed);
}

/// "Güncelleme gerekli" (design frames 7–9): no way past it but updating.
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({
    super.key,
    required this.requirements,
    required this.installed,
  });

  final AppRequirements requirements;
  final InstalledApp installed;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final numbers = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: c.ink,
    );
    final label = TextStyle(
      color: c.ink3,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: LunchlyLockup(
                    fontSize: 20,
                    animate: false,
                    color: c.ink3,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 48),
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(26),
                            ),
                            child: Icon(
                              Icons.arrow_circle_up_outlined,
                              size: 44,
                              color: c.accent,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.updateRequiredTitle,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                height: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.updateRequiredBody,
                            style: TextStyle(
                              color: c.ink2,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Container(
                            decoration: BoxDecoration(
                              color: c.surface,
                              border: Border.all(color: c.border),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                _VersionRow(
                                  label: Text(
                                    l10n.updateInstalledLabel,
                                    style: label,
                                  ),
                                  value: Text(
                                    '${installed.version} (${installed.build})',
                                    style: numbers.copyWith(
                                      color: c.veto,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Divider(height: 1, color: c.border),
                                _VersionRow(
                                  label: Text(
                                    l10n.updateRequiredLabel,
                                    style: label,
                                  ),
                                  value: Text(
                                    l10n.updateRequiredValue(
                                      requirements.minBuild,
                                    ),
                                    style: numbers,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                PrimaryCtaButton(
                  label: l10n.updateButton,
                  icon: Icons.north_east,
                  onPressed: () => _openUpdate(context, requirements.updateUrl),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.updateReopenHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({required this.label, required this.value});

  final Widget label;
  final Widget value;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(child: label),
          const SizedBox(width: 12),
          value,
        ],
      ),
    ),
  );
}

/// "Yeni sürüm hazır" on Bugün (design frames 10–11), when a newer build is
/// out. Closing it hides it until the next latest build. Nothing without an
/// [UpdateGate] above it.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final checker = context
        .dependOnInheritedWidgetOfExactType<_UpdateScope>()
        ?.notifier;
    final requirements = checker?.requirements;
    if (checker == null || requirements == null || !checker.showBanner) {
      return const SizedBox.shrink();
    }
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.arrow_circle_up_outlined,
                  size: 20,
                  color: c.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.updateBannerTitle,
                      style: TextStyle(
                        color: c.accentInk,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      l10n.updateBannerBody,
                      style: TextStyle(
                        color: c.ink2,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _openUpdate(context, requirements.updateUrl),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: c.accentInk,
                  textStyle: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(l10n.updateButton),
              ),
              IconButton(
                tooltip: l10n.updateBannerDismiss,
                onPressed: checker.dismissBanner,
                icon: Icon(Icons.close, size: 18, color: c.ink3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
