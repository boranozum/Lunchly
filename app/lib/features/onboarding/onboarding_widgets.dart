import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';

/// Layout shared by the onboarding steps: optional top bar, scrolling body,
/// and a footer pinned to the bottom for the main action.
///
/// The footer is the scaffold's bottom bar so toasts (snackbars) float above
/// it instead of covering the buttons, like the design's toast. It is padded
/// by the keyboard height itself, so it stays above the keyboard.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    this.topBar,
    required this.body,
    required this.footer,
  });

  final Widget? topBar;
  final Widget body;
  final Widget footer;

  static const _maxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: LunchlyColors.of(context).bg,
      // The footer handles the keyboard; resizing the body too would count
      // the keyboard twice.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ?topBar,
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: body,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          top: false,
          // With the keyboard up, the home-indicator inset is under it.
          bottom: keyboard == 0,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: footer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Back button + 3-stage progress (sign in, profile, group). Without a
/// [stage] (e.g. joining another group later) only the back button shows.
class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    super.key,
    this.stage,
    this.progressLabel,
    this.onBack,
    this.showBack = true,
  });

  final int? stage; // 1..3
  final String? progressLabel;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 44,
            child: showBack
                ? IconButton(
                    onPressed: onBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: Icon(Icons.chevron_left, size: 26, color: c.ink2),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: stage == null
                ? const SizedBox.shrink()
                : Semantics(
                    label: progressLabel,
                    child: Row(
                      children: [
                        for (var i = 1; i <= 3; i++) ...[
                          if (i > 1) const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: i <= stage! ? c.accent : c.border,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    );
  }
}

class OnboardingHeading extends StatelessWidget {
  const OnboardingHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.eyebrow,
  });

  final String title;
  final Widget subtitle;

  /// Small accent label above the title, e.g. "Yeni grup".
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Text(
              eyebrow!,
              style: TextStyle(
                color: c.accentInk,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Semantics(
            header: true,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: headingMaxScale,
              child: Text(
                title,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.64,
                  height: 1.15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          DefaultTextStyle.merge(
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
            child: subtitle,
          ),
        ],
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: LunchlyColors.of(context).ink2,
      fontSize: 13,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// The big accent call-to-action. [dimmed] fades it but keeps it tappable,
/// so a tap can explain what's missing.
class PrimaryCtaButton extends StatelessWidget {
  const PrimaryCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.dimmed = false,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final bool busy;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return AnimatedOpacity(
      opacity: dimmed ? 0.5 : 1,
      duration: const Duration(milliseconds: 150),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: c.accentGlow,
              offset: const Offset(0, 8),
              blurRadius: 24,
            ),
          ],
        ),
        child: FilledButton(
          // Kept enabled while busy so the colors don't flash; taps are ignored.
          onPressed: busy ? () {} : onPressed,
          // The default padding shrinks as text grows, down to touching the
          // pill's rounded ends.
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          ),
          child: busy
              ? LunchlyDots(color: c.onAccent)
              : icon == null
              ? Text(label, textAlign: TextAlign.center)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                    Flexible(child: Text(label)),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Quiet text action under the main button. Small by default ("Sign in with a
/// different email"); [prominent] is the larger secondary choice ("Not now").
class QuietTextButton extends StatelessWidget {
  const QuietTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.prominent = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: prominent
            ? LunchlyColors.of(context).ink2
            : LunchlyColors.of(context).ink3,
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: prominent ? 16 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Text(label),
    );
  }
}
