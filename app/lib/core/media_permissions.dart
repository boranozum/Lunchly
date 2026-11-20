import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../l10n/app_localizations.dart';

/// Camera and photo-library access for the profile photo.
///
/// On Android the library goes through the system photo picker, which needs no
/// permission (and Play policy discourages asking for it), so only the camera
/// is a permission there.
enum MediaPermission {
  camera,
  photos;

  Permission get _permission => switch (this) {
    camera => Permission.camera,
    photos => Permission.photos,
  };

  /// Whether this platform needs the user's permission at all.
  bool get isRequired =>
      this == camera || defaultTargetPlatform == TargetPlatform.iOS;

  static List<MediaPermission> get required =>
      values.where((p) => p.isRequired).toList();

  Future<PermissionStatus> status() => _permission.status;

  Future<PermissionStatus> request() => _permission.request();

  String title(AppLocalizations l10n) => switch (this) {
    camera => l10n.permissionCamera,
    photos => l10n.permissionPhotos,
  };

  String purpose(AppLocalizations l10n) => switch (this) {
    camera => l10n.permissionCameraPurpose,
    photos => l10n.permissionPhotosPurpose,
  };
}

extension PermissionStatusUsable on PermissionStatus {
  bool get isUsable => isGranted || isLimited;

  /// The system won't show its prompt again; only Settings can change it.
  bool get needsSettings => isPermanentlyDenied || isRestricted;
}

/// Makes sure [permission] is granted before using it. Explains why before
/// the system prompt, and points to Settings when it was turned off.
/// Returns whether the feature can be used now.
Future<bool> ensureMediaPermission(
  BuildContext context,
  MediaPermission permission,
) async {
  if (!permission.isRequired) return true;
  final status = await permission.status();
  if (status.isUsable) return true;
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context);

  if (status.needsSettings) {
    final open = await _dialog(
      context,
      title: permission.title(l10n),
      body: l10n.permissionBlocked(permission.purpose(l10n)),
      confirm: l10n.openSettings,
    );
    if (open) await openAppSettings();
    return false;
  }

  final ask = await _dialog(
    context,
    title: permission.title(l10n),
    body: l10n.permissionRationale(permission.purpose(l10n)),
    confirm: l10n.allow,
  );
  if (!ask) return false;
  return (await permission.request()).isUsable;
}

Future<bool> _dialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
}) async {
  final l10n = AppLocalizations.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.notNow),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return result ?? false;
}
