import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_permissions.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';

/// Avatar editing pieces shared by the onboarding profile step (design 24,
/// 83) and the edit-profile sheet (design 99, 100): the big avatar button,
/// the color swatches and the photo options sheet.

/// A photo picked on the device, not uploaded yet.
class PickedAvatarPhoto {
  const PickedAvatarPhoto(this.bytes, this.extension);

  final Uint8List bytes;

  /// jpg, jpeg, png or webp.
  final String extension;
}

/// What the user chose in the photo options sheet.
sealed class AvatarPhotoChoice {
  const AvatarPhotoChoice();
}

class AvatarPhotoPicked extends AvatarPhotoChoice {
  const AvatarPhotoPicked(this.photo);

  final PickedAvatarPhoto photo;
}

class AvatarPhotoRemoved extends AvatarPhotoChoice {
  const AvatarPhotoRemoved();
}

/// Shows the photo options (take, choose from library, and remove when there
/// is a photo), then picks the photo. Returns null when the user backs out or
/// the pick fails; failures show a message.
Future<AvatarPhotoChoice?> chooseAvatarPhoto(
  BuildContext context, {
  required bool hasPhoto,
}) async {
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
          if (hasPhoto)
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
  if (choice == null || !context.mounted) return null;
  if (choice == 'remove') return const AvatarPhotoRemoved();
  final photo = await _pick(
    context,
    choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
  );
  return photo == null ? null : AvatarPhotoPicked(photo);
}

Future<PickedAvatarPhoto?> _pick(
  BuildContext context,
  ImageSource source,
) async {
  final allowed = await ensurePermission(
    context,
    source == ImageSource.camera ? AppPermission.camera : AppPermission.photos,
  );
  if (!allowed || !context.mounted) return null;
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
    if (file == null) return null;
    final ext = file.name.split('.').last.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext)) {
      if (context.mounted) showMessage(context, l10n.errorPhotoFormat);
      return null;
    }
    return PickedAvatarPhoto(await file.readAsBytes(), ext);
  } on PlatformException catch (e, st) {
    if (!context.mounted) return null;
    switch (e.code) {
      case 'camera_access_denied':
      case 'photo_access_denied':
        showMessage(context, l10n.errorPhotoAccess);
      case 'no_available_camera':
        showMessage(context, l10n.errorNoCamera);
      default:
        showError(context, e, st);
    }
    return null;
  }
}

String avatarColorName(AppLocalizations l10n, AvatarColor color) =>
    switch (color) {
      AvatarColor.terracotta => l10n.avatarColorTerracotta,
      AvatarColor.blue => l10n.avatarColorBlue,
      AvatarColor.green => l10n.avatarColorGreen,
      AvatarColor.purple => l10n.avatarColorPurple,
      AvatarColor.pink => l10n.avatarColorPink,
      AvatarColor.slate => l10n.avatarColorSlate,
    };

/// The 112 px avatar with a camera badge: the photo if there is one,
/// otherwise the initial on the avatar color. Tapping opens the photo options.
class AvatarEditButton extends StatelessWidget {
  const AvatarEditButton({
    super.key,
    required this.image,
    required this.color,
    required this.initial,
    required this.label,
    required this.backdrop,
    required this.onTap,
  });

  /// The photo, or null to show [initial].
  final ImageProvider? image;
  final Color color;
  final String initial;

  /// "Add photo" or "Change photo", for screen readers.
  final String label;

  /// The color behind the avatar, used as the ring around the badge.
  final Color backdrop;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final initialText = Text(
      initial,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 32,
        fontWeight: FontWeight.w700,
      ),
    );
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
                  child: image != null
                      ? Image(
                          image: image!,
                          width: 112,
                          height: 112,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => initialText,
                        )
                      : initialText,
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
                    boxShadow: [BoxShadow(color: backdrop, spreadRadius: 4)],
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

/// The six avatar colors as a single-choice row.
class AvatarColorPicker extends StatelessWidget {
  const AvatarColorPicker({
    super.key,
    required this.selected,
    required this.backdrop,
    required this.onSelected,
  });

  final AvatarColor selected;

  /// The color behind the swatches, used as the gap inside the selection ring.
  final Color backdrop;
  final ValueChanged<AvatarColor>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.avatarColorLabel,
      container: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final color in AvatarColor.values)
            _Swatch(
              color: color.color,
              label: avatarColorName(l10n, color),
              selected: color == selected,
              backdrop: backdrop,
              onTap: onSelected == null ? null : () => onSelected!(color),
            ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.backdrop,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final Color backdrop;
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
                  BoxShadow(color: backdrop, spreadRadius: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
