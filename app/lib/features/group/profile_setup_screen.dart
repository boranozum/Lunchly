import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_locale.dart';
import '../../core/media_permissions.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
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
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: c.ink),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.pop(sheetContext, 'camera'),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: c.ink),
              title: Text(l10n.chooseFromLibrary),
              onTap: () => Navigator.pop(sheetContext, 'gallery'),
            ),
            if (_photo != null)
              ListTile(
                leading: Icon(Icons.delete_outline, color: c.veto),
                title: Text(l10n.removePhoto, style: TextStyle(color: c.veto)),
                onTap: () => Navigator.pop(sheetContext, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() {
        _photo = null;
        _photoExtension = null;
        _uploadedPath = null;
      });
      return;
    }
    await _pick(choice == 'camera' ? ImageSource.camera : ImageSource.gallery);
  }

  Future<void> _pick(ImageSource source) async {
    final allowed = await ensureMediaPermission(
      context,
      source == ImageSource.camera
          ? MediaPermission.camera
          : MediaPermission.photos,
    );
    if (!allowed || !mounted) return;
    final l10n = AppLocalizations.of(context);
    try {
      // Downscaled on the device: small uploads, and iOS returns JPEG
      // (not HEIC) when resizing.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
      if (file == null) return;
      final ext = file.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext)) {
        if (mounted) showMessage(context, l10n.errorPhotoFormat);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _photoExtension = ext;
        _uploadedPath = null;
      });
    } on PlatformException catch (e, st) {
      if (!mounted) return;
      switch (e.code) {
        case 'camera_access_denied':
        case 'photo_access_denied':
          showMessage(context, l10n.errorPhotoAccess);
        case 'no_available_camera':
          showMessage(context, l10n.errorNoCamera);
        default:
          showError(context, e, st);
      }
    }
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

  String _colorLabel(AppLocalizations l10n, AvatarColor color) =>
      switch (color) {
        AvatarColor.terracotta => l10n.avatarColorTerracotta,
        AvatarColor.blue => l10n.avatarColorBlue,
        AvatarColor.green => l10n.avatarColorGreen,
        AvatarColor.purple => l10n.avatarColorPurple,
        AvatarColor.pink => l10n.avatarColorPink,
        AvatarColor.slate => l10n.avatarColorSlate,
      };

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
            child: _AvatarButton(
              photo: _photo,
              color: _color.color,
              initial: _initial(),
              label: _photo == null ? l10n.addPhoto : l10n.changePhoto,
              onTap: _busy ? null : _choosePhoto,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            label: l10n.avatarColorLabel,
            container: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final color in AvatarColor.values)
                  _Swatch(
                    color: color.color,
                    label: _colorLabel(l10n, color),
                    selected: color == _color,
                    onTap: _busy ? null : () => setState(() => _color = color),
                  ),
              ],
            ),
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
              _Segmented(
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

class _AvatarButton extends StatelessWidget {
  const _AvatarButton({
    required this.photo,
    required this.color,
    required this.initial,
    required this.label,
    required this.onTap,
  });

  final Uint8List? photo;
  final Color color;
  final String initial;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 112,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 112,
                height: 112,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F000000),
                      offset: Offset(0, 8),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: ExcludeSemantics(
                  child: photo != null
                      ? Image.memory(
                          photo!,
                          width: 112,
                          height: 112,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        )
                      : Text(
                          initial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.surface,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: c.bg, spreadRadius: 4)],
                  ),
                  child: Icon(
                    Icons.photo_camera_outlined,
                    size: 20,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: selected ? c.ink : Colors.transparent,
                    spreadRadius: 4,
                  ),
                  BoxShadow(color: c.bg, spreadRadius: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, text) in options)
              Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: value == selected,
                child: GestureDetector(
                  onTap: onSelected == null ? null : () => onSelected!(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 36,
                    constraints: const BoxConstraints(minWidth: 72),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == selected ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: value == selected
                          ? const [
                              BoxShadow(
                                color: Color(0x1F000000),
                                offset: Offset(0, 1),
                                blurRadius: 3,
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        color: value == selected ? c.ink : c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
