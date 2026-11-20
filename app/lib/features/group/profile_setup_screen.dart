import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import 'group_repository.dart';

/// One-time "What's your name?" after the first sign-in (F-03).
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.repository, required this.onSaved});

  final GroupRepository repository;
  final VoidCallback onSaved;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final locale = Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'tr';
    setState(() => _busy = true);
    try {
      await widget.repository.saveMyProfile(
        displayName: _nameController.text.trim(),
        locale: locale,
      );
      widget.onSaved();
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profileSetupTitle),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Supabase.instance.client.auth.signOut(),
            child: Text(l10n.signOut),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.profileSetupSubtitle),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  enabled: !_busy,
                  autofocus: true,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  decoration: InputDecoration(
                    labelText: l10n.displayNameLabel,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true) ? l10n.fieldRequired : null,
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(l10n.continueButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
