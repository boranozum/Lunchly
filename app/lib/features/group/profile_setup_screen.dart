import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_locale.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'avatar_editor.dart';
import 'group_repository.dart';

/// One-time profile step after the first sign-in (F-03): display name, avatar
/// photo or color, and app language, per the onboarding design.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    required this.repository,
    required this.onSaved,
  });

  final GroupRepository repository;
  final VoidCallback onSaved;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  static const _maxNameLength = 24;

  final _nameController = TextEditingController();
  AvatarColor _color = AvatarColor.terracotta;
  bool _busy = false;
  bool _tried = false;

  /// Picked photo, shown as a preview and uploaded on save.
  Uint8List? _photo;
  String? _photoExtension;

  /// Set once the photo is uploaded, so a retry after a later failure
  /// doesn't upload it again.
  String? _uploadedPath;

  String get _name => _nameController.text.trim();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String get _locale =>
      Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'tr';

  /// Switches the whole app's language right away, so the choice is visible.
  void _setLocale(String code) => appLocale.value = Locale(code);

  Future<void> _save() async {
    if (_busy) return;
    if (_name.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = widget.repository;
      await repo.saveMyProfile(
        displayName: _name,
        locale: _locale,
        avatarColor: _color.key,
      );
      final photo = _photo;
      if (photo != null) {
        _uploadedPath ??= await repo.uploadAvatar(
          photo,
          extension: _photoExtension!,
        );
        await repo.setMyAvatar(_uploadedPath);
      }
      widget.onSaved();
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choosePhoto() async {
    final choice = await chooseAvatarPhoto(context, hasPhoto: _photo != null);
    if (choice == null || !mounted) return;
    setState(() {
      switch (choice) {
        case AvatarPhotoPicked(:final photo):
          _photo = photo.bytes;
          _photoExtension = photo.extension;
        case AvatarPhotoRemoved():
          _photo = null;
          _photoExtension = null;
      }
      _uploadedPath = null;
    });
  }

  String _initial() {
    if (_name.isEmpty) return '?';
    final first = _name.characters.first;
    // Dart's toUpperCase isn't locale-aware: Turkish i → İ, ı → I.
    if (_locale == 'tr') {
      if (first == 'i') return 'İ';
      if (first == 'ı') return 'I';
    }
    return first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final invalid = _tried && _name.isEmpty;

    return OnboardingScaffold(
      topBar: OnboardingTopBar(
        stage: 2,
        progressLabel: l10n.onboardingProgressProfile,
        showBack: false,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnboardingHeading(
            title: l10n.profileSetupTitle,
            subtitle: Text(l10n.profileSetupSubtitle),
          ),
          const SizedBox(height: 24),
          Center(
            child: AvatarEditButton(
              image: _photo == null ? null : MemoryImage(_photo!),
              color: _color.color,
              initial: _initial(),
              label: _photo == null ? l10n.addPhoto : l10n.changePhoto,
              backdrop: c.bg,
              onTap: _busy ? null : _choosePhoto,
            ),
          ),
          const SizedBox(height: 16),
          AvatarColorPicker(
            selected: _color,
            backdrop: c.bg,
            onSelected: _busy
                ? null
                : (color) => setState(() => _color = color),
          ),
          const SizedBox(height: 24),
          FieldLabel(l10n.displayNameLabel),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            enabled: !_busy,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.givenName],
            inputFormatters: [LengthLimitingTextInputFormatter(_maxNameLength)],
            textInputAction: TextInputAction.done,
            style: TextStyle(
              color: c.ink,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: l10n.displayNameHint,
              enabledBorder: invalid
                  ? OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: c.veto, width: 1.5),
                    )
                  : null,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          if (invalid) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.fieldRequired,
                style: TextStyle(
                  color: c.veto,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.appLanguage,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              PillSegmented(
                label: l10n.appLanguage,
                options: [
                  ('tr', l10n.languageTurkish),
                  ('en', l10n.languageEnglish),
                ],
                selected: _locale,
                onSelected: _busy ? null : _setLocale,
              ),
            ],
          ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryCtaButton(
            label: l10n.continueButton,
            busy: _busy,
            dimmed: _name.isEmpty,
            onPressed: _save,
          ),
          const SizedBox(height: 4),
          QuietTextButton(
            label: l10n.useDifferentEmail,
            onPressed: _busy
                ? null
                : () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
    );
  }
}
