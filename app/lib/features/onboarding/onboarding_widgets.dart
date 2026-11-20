import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Layout shared by the onboarding steps: optional top bar, scrolling body,
/// and a footer pinned to the bottom for the main action.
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
    return Scaffold(
      backgroundColor: LunchlyColors.of(context).bg,
      body: SafeArea(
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
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: footer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back button + 3-stage progress (sign in, profile, group).
class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    super.key,
    required this.stage,
    required this.progressLabel,
    this.onBack,
    this.showBack = true,
  });

  final int stage; // 1..3
  final String progressLabel;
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
            child: Semantics(
              label: progressLabel,
              child: Row(
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    if (i > 1) const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= stage ? c.accent : c.border,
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
  });

  final String title;
  final Widget subtitle;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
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
  });

  final String label;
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
          child: busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: c.onAccent,
                  ),
                )
              : Text(label),
        ),
      ),
    );
  }
}

/// Small quiet text action, e.g. "Sign in with a different email".
class QuietTextButton extends StatelessWidget {
  const QuietTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: LunchlyColors.of(context).ink3,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Text(label),
    );
  }
}
