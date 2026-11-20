import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';

/// Email + 6-digit code sign-in (F-01). Step 1 sends the code, step 2 verifies
/// it. On success the auth state changes and [AuthGate] moves on.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const _codeLength = 6;
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  String? _sentToEmail;
  bool _busy = false;

  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage(AppLocalizations.of(context), e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode({bool resend = false}) async {
    if (!resend && !_formKey.currentState!.validate()) return;
    final email = resend ? _sentToEmail! : _emailController.text.trim().toLowerCase();
    await _run(() async {
      await _supabase.auth.signInWithOtp(email: email, shouldCreateUser: true);
      setState(() => _sentToEmail = email);
    });
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(() async {
      await _supabase.auth.verifyOTP(
        email: _sentToEmail!,
        token: _codeController.text.trim(),
        type: OtpType.email,
      );
    });
  }

  void _changeEmail() {
    _codeController.clear();
    setState(() => _sentToEmail = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final sent = _sentToEmail != null;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('🍽️ ${l10n.appTitle}',
                        style: textTheme.headlineMedium, textAlign: TextAlign.center),
                    const SizedBox(height: 32),
                    Text(sent ? l10n.codeTitle : l10n.signInTitle,
                        style: textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(sent ? l10n.codeSentTo(_sentToEmail!) : l10n.signInSubtitle),
                    const SizedBox(height: 24),
                    if (!sent)
                      TextFormField(
                        controller: _emailController,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '')
                            ? null
                            : l10n.emailInvalid,
                        onFieldSubmitted: (_) => _sendCode(),
                      )
                    else
                      TextFormField(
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
                        style: textTheme.headlineSmall?.copyWith(letterSpacing: 8),
                        decoration: InputDecoration(
                          labelText: l10n.codeLabel,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (v?.trim().length ?? 0) == _codeLength ? null : l10n.codeInvalid,
                        onChanged: (v) {
                          if (v.length == _codeLength) _verify();
                        },
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : (sent ? _verify : _sendCode),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(sent ? l10n.verify : l10n.sendCode),
                    ),
                    if (sent) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy ? null : () => _sendCode(resend: true),
                        child: Text(l10n.resendCode),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _changeEmail,
                        child: Text(l10n.changeEmail),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
