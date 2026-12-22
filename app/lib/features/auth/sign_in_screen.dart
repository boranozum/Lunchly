import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/brand_lockup.dart';
import '../../core/legal_links.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'verify_email_code.dart';

enum _Step { welcome, email, code }

/// Welcome → email → 6-digit code sign-in (F-01), per the onboarding design.
/// On success the auth state changes and [AuthGate] moves on.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with SingleTickerProviderStateMixin {
  static const _codeLength = 6;
  static const _resendCooldown = Duration(seconds: 45);
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  _Step _step = _Step.welcome;
  String? _sentToEmail;
  bool _busy = false;
  bool _emailTried = false;
  bool _codeError = false;
  DateTime _resendAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _ticker;

  SupabaseClient get _supabase => Supabase.instance.client;

  bool get _emailValid => _emailPattern.hasMatch(_emailController.text.trim());
  bool get _codeComplete => _codeController.text.length == _codeLength;
  int get _resendWait => math.max(
    0,
    (_resendAt.difference(DateTime.now()).inMilliseconds / 1000).ceil(),
  );

  @override
  void dispose() {
    _ticker?.cancel();
    _shake.dispose();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _resendAt = DateTime.now().add(_resendCooldown);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendWait == 0) t.cancel();
      if (mounted) setState(() {});
    });
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      return true;
    } catch (e, st) {
      if (mounted) showError(context, e, st);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (_busy) return;
    if (!_emailValid) {
      setState(() => _emailTried = true);
      return;
    }
    final email = _emailController.text.trim().toLowerCase();
    final ok = await _run(
      () => _supabase.auth.signInWithOtp(email: email, shouldCreateUser: true),
    );
    if (!ok || !mounted) return;
    _codeController.clear();
    _startCooldown();
    setState(() {
      _sentToEmail = email;
      _codeError = false;
      _step = _Step.code;
    });
  }

  Future<void> _resend() async {
    if (_busy || _resendWait > 0) return;
    final ok = await _run(
      () => _supabase.auth.signInWithOtp(
        email: _sentToEmail!,
        shouldCreateUser: true,
      ),
    );
    if (!ok || !mounted) return;
    _codeController.clear();
    _startCooldown();
    setState(() => _codeError = false);
    showMessage(context, AppLocalizations.of(context).codeResent);
  }

  Future<void> _verify() async {
    if (_busy || !_codeComplete) return;
    setState(() => _busy = true);
    try {
      await verifyEmailCode(
        _supabase.auth,
        email: _sentToEmail!,
        code: _codeController.text,
      );
    } on AuthApiException catch (e) {
      // Wrong and expired codes both come back as `otp_expired`.
      if (!mounted) return;
      if (e.code == 'otp_expired') {
        setState(() => _codeError = true);
        if (!MediaQuery.of(context).disableAnimations) _shake.forward(from: 0);
      } else {
        showError(context, e);
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goTo(_Step step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _emailTried = false;
      _codeError = false;
    });
  }

  void _back() {
    switch (_step) {
      case _Step.welcome:
        break;
      case _Step.email:
        _goTo(_Step.welcome);
      case _Step.code:
        _codeController.clear();
        _goTo(_Step.email);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: _step == _Step.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: OnboardingScaffold(
        topBar: _step == _Step.welcome
            ? null
            : OnboardingTopBar(
                stage: 1,
                progressLabel: l10n.onboardingProgressSignIn,
                onBack: _busy ? null : _back,
              ),
        body: switch (_step) {
          _Step.welcome => const _WelcomeBody(),
          _Step.email => _buildEmail(c, l10n),
          _Step.code => _buildCode(c, l10n),
        },
        footer: _buildCta(c, l10n),
      ),
    );
  }

  Widget _buildCta(LunchlyColors c, AppLocalizations l10n) {
    final (label, onTap, enabled) = switch (_step) {
      _Step.welcome => (l10n.startWithEmail, () => _goTo(_Step.email), true),
      // Like the design: dimmed but tappable, so a tap explains what's wrong.
      _Step.email => (l10n.sendCode, _sendCode, _emailValid),
      _Step.code => (l10n.verify, _verify, _codeComplete),
    };
    return PrimaryCtaButton(
      label: label,
      busy: _busy && _step != _Step.welcome,
      dimmed: !enabled,
      onPressed: onTap,
    );
  }

  Widget _buildEmail(LunchlyColors c, AppLocalizations l10n) {
    final invalid = _emailTried && !_emailValid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          title: l10n.signInTitle,
          subtitle: Text(l10n.signInSubtitle),
        ),
        const SizedBox(height: 24),
        FieldLabel(l10n.emailLabel),
        const SizedBox(height: 8),
        TextField(
          controller: _emailController,
          enabled: !_busy,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          textInputAction: TextInputAction.send,
          style: TextStyle(
            color: c.ink,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: l10n.emailHint,
            enabledBorder: invalid
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: c.veto, width: 1.5),
                  )
                : null,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _sendCode(),
        ),
        if (invalid) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.emailInvalid,
              style: TextStyle(
                color: c.veto,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        // Before an email is sent anywhere, the policy is one tap away.
        const LegalLinks(showSupport: false),
      ],
    );
  }

  Widget _buildCode(LunchlyColors c, AppLocalizations l10n) {
    final email = _sentToEmail!;
    final borderColor = _codeError
        ? c.veto
        : (_codeComplete ? c.accent : c.border2);
    final sentTo = l10n.codeSentTo(email);
    final at = sentTo.indexOf(email);
    final wait = _resendWait;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          title: l10n.codeTitle,
          subtitle: Text.rich(
            TextSpan(
              children: [
                if (at > 0) TextSpan(text: sentTo.substring(0, at)),
                TextSpan(
                  text: email,
                  style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: at >= 0 ? sentTo.substring(at + email.length) : '',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FieldLabel(l10n.codeLabel),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
            offset: Offset(math.sin(_shake.value * math.pi * 4) * 6, 0),
            child: child,
          ),
          child: TextField(
            controller: _codeController,
            enabled: !_busy,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_codeLength),
            ],
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink,
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Menlo', 'Courier'],
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: 12.8,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              hintText: '000000',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: borderColor, width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(
                  color: _codeError ? c.veto : c.accent,
                  width: 2,
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: borderColor, width: 2),
              ),
            ),
            onChanged: (v) {
              setState(() => _codeError = false);
              if (v.length == _codeLength) _verify();
            },
          ),
        ),
        const SizedBox(height: 12),
        if (_codeError)
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.error_outline, size: 16, color: c.veto),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.codeWrong,
                    style: TextStyle(
                      color: c.veto,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Text(
            l10n.codeAutofillHint,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _PillButton(
                label: wait > 0
                    ? l10n.resendCodeIn('0:${wait.toString().padLeft(2, '0')}')
                    : l10n.resendCode,
                color: wait > 0 ? c.ink3 : c.ink2,
                onPressed: _busy || wait > 0 ? null : _resend,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PillButton(
                label: l10n.changeEmail,
                color: c.ink2,
                onPressed: _busy ? null : _back,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        shape: const StadiumBorder(),
        backgroundColor: c.surface,
        foregroundColor: color,
        disabledForegroundColor: color,
        side: BorderSide(color: c.border),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _WelcomeBody extends StatelessWidget {
  const _WelcomeBody();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 48),
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: LunchlyLockup(),
        ),
        const SizedBox(height: 24),
        // Decoration with a fixed height: at accessibility text sizes the cards
        // would grow over the headline.
        if (!isLargeText(context))
          ExcludeSemantics(
            child: SizedBox(
              height: 248,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 40,
                    top: 24,
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: c.accent.withValues(alpha: 0.12),
                            blurRadius: 96,
                            spreadRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 16,
                    child: _Floating(
                      angle: -4,
                      phase: 0,
                      child: _PreviewCard(
                        width: 152,
                        label: l10n.welcomeCardPollLabel,
                        labelColor: c.ink3,
                        title: l10n.welcomeCardPollTitle,
                        footer: Row(
                          children: [
                            Expanded(flex: 3, child: _Bar(color: c.border2)),
                            const SizedBox(width: 4),
                            Expanded(flex: 5, child: _Bar(color: c.accent)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 104,
                    child: _Floating(
                      angle: 3,
                      phase: 0.5,
                      child: _PreviewCard(
                        width: 184,
                        highlighted: true,
                        label: l10n.welcomeCardResultLabel,
                        labelColor: c.accentInk,
                        title: l10n.welcomeCardResultTitle,
                        footer: Text(
                          l10n.welcomeCardResultMeta,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: headingMaxScale,
            child: Text(
              l10n.welcomeHeadline,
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
        const SizedBox(height: 12),
        Text(
          l10n.welcomeBody,
          style: TextStyle(
            color: c.ink2,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 8,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
  );
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.width,
    required this.label,
    required this.labelColor,
    required this.title,
    required this.footer,
    this.highlighted = false,
  });

  final double width;
  final String label;
  final Color labelColor;
  final String title;
  final Widget footer;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: highlighted
            ? Border.all(color: c.accent, width: 2)
            : Border.all(color: c.border),
        boxShadow: highlighted ? c.accentShadows : c.shadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.66,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: c.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          footer,
        ],
      ),
    );
  }
}

/// Slowly bobs its child up and down; still when animations are disabled.
class _Floating extends StatefulWidget {
  const _Floating({
    required this.angle,
    required this.phase,
    required this.child,
  });

  final double angle; // degrees
  final double phase; // 0..1 offset into the cycle
  final Widget child;

  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = (_controller.value + widget.phase) % 1;
        final dy = -6 * (1 - math.cos(t * 2 * math.pi)) / 2;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: Transform.rotate(
        angle: widget.angle * math.pi / 180,
        child: widget.child,
      ),
    );
  }
}
