import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/avatar_editor.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';

/// Profile › Edit (design 99–100): photo, avatar color and display name,
/// saved together. Pops with the updated profile, or null when nothing
/// changed or the user backed out.
class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({
    super.key,
    required this.profile,
    required this.repository,
    this.choosePhoto = chooseAvatarPhoto,
  });

  final Profile profile;
  final GroupRepository repository;

  /// The photo options and picker; replaced in tests.
  final Future<AvatarPhotoChoice?> Function(
    BuildContext context, {
    required bool hasPhoto,
  })
  choosePhoto;

  static Future<Profile?> show(
    BuildContext context, {
    required Profile profile,
    required GroupRepository repository,
  }) => showLunchlySheet<Profile>(
    context,
    builder: (_) => EditProfileSheet(profile: profile, repository: repository),
  );

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  /// Same limit as the database column.
  static const _maxNameLength = 40;

  late final _nameController = TextEditingController(
    text: widget.profile.displayName,
  );
  late AvatarColor _color = AvatarColor.fromKey(widget.profile.avatarColor);
  bool _busy = false;
  bool _tried = false;

  /// A new photo picked here, uploaded on save.
  PickedAvatarPhoto? _newPhoto;

  /// Set once [_newPhoto] is uploaded, so a retry doesn't upload it again.
  String? _uploadedPath;

  /// The user removed their current photo.
  bool _removed = false;

  /// Signed URL of the current photo, for the preview.
  String? _currentUrl;

  String get _name => _nameController.text.trim();

  bool get _hasPhoto =>
      _newPhoto != null || (!_removed && widget.profile.avatarPath != null);

  @override
  void initState() {
    super.initState();
    final path = widget.profile.avatarPath;
    if (path != null) {
      widget.repository
          .avatarUrl(path)
          .then((url) {
            if (mounted) setState(() => _currentUrl = url);
          })
          .catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    final choice = await widget.choosePhoto(context, hasPhoto: _hasPhoto);
    if (choice == null || !mounted) return;
    setState(() {
      switch (choice) {
        case AvatarPhotoPicked(:final photo):
          _newPhoto = photo;
        case AvatarPhotoRemoved():
          _newPhoto = null;
          _removed = true;
      }
      _uploadedPath = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name;
    if (name.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    final before = widget.profile;
    final oldPath = before.avatarPath;
    final photoChanged = _newPhoto != null || (_removed && oldPath != null);
    final infoChanged =
        name != before.displayName || _color.key != before.avatarColor;
    if (!photoChanged && !infoChanged) {
      Navigator.pop(context);
      return;
    }

    setState(() => _busy = true);
    final repo = widget.repository;
    try {
      var profile = before;
      if (infoChanged) {
        profile = await repo.saveMyProfile(
          displayName: name,
          locale: Localizations.localeOf(context).languageCode,
          avatarColor: _color.key,
        );
      }
      if (photoChanged) {
        final photo = _newPhoto;
        final path = photo == null
            ? null
            : _uploadedPath ??= await repo.uploadAvatar(
                photo.bytes,
                extension: photo.extension,
              );
        profile = await repo.setMyAvatar(path);
        // The old file is no longer used; a failed delete only leaves it.
        if (oldPath != null && oldPath != path) {
          repo.deleteAvatar(oldPath).ignore();
        }
      }
      if (mounted) Navigator.pop(context, profile);
    } catch (e, st) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e, st);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final invalid = _tried && _name.isEmpty;
    final newPhoto = _newPhoto;
    final currentUrl = _currentUrl;
    final ImageProvider? image = newPhoto != null
        ? MemoryImage(newPhoto.bytes)
        : (!_removed && currentUrl != null)
        ? NetworkImage(currentUrl)
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                l10n.editProfileTitle,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.48,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: AvatarEditButton(
                image: image,
                color: _color.color,
                initial: initialOf(
                  _name,
                  languageCode: Localizations.localeOf(context).languageCode,
                ),
                label: _hasPhoto ? l10n.changePhoto : l10n.addPhoto,
                backdrop: c.surface,
                onTap: _busy ? null : _choosePhoto,
              ),
            ),
            const SizedBox(height: 16),
            AvatarColorPicker(
              selected: _color,
              backdrop: c.surface,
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
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              inputFormatters: [
                LengthLimitingTextInputFormatter(_maxNameLength),
              ],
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
            const SizedBox(height: 8),
            Text(
              l10n.editProfileHint,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            PrimaryCtaButton(
              label: l10n.settingsSave,
              busy: _busy,
              dimmed: _name.isEmpty,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
