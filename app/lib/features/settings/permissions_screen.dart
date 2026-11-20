import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/media_permissions.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// Shows the camera/photos permissions and lets the user change them later:
/// ask again while the system still allows it, otherwise open Settings.
/// Refreshes when the user comes back from Settings.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  late final AppLifecycleListener _lifecycle;
  Map<MediaPermission, PermissionStatus> _statuses = {};

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final statuses = {
      for (final p in MediaPermission.required) p: await p.status(),
    };
    if (mounted) setState(() => _statuses = statuses);
  }

  Future<void> _change(
    MediaPermission permission,
    PermissionStatus status,
  ) async {
    // The system only shows its prompt while the permission is undecided
    // (or, on Android, refused once). Anything else is changed in Settings.
    if (status.isDenied) {
      await permission.request();
    } else {
      await openAppSettings();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.permissionsTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final permission in MediaPermission.required)
            _PermissionTile(
              permission: permission,
              status: _statuses[permission],
              onChange: (status) => _change(permission, status),
            ),
          if (isAndroid)
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: c.ink3),
              title: Text(l10n.permissionPhotos),
              subtitle: Text(l10n.permissionPhotosAndroidNote),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              l10n.permissionsFooter,
              style: TextStyle(color: c.ink3, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.permission,
    required this.status,
    required this.onChange,
  });

  final MediaPermission permission;
  final PermissionStatus? status;
  final ValueChanged<PermissionStatus> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final s = status;

    final stateLabel = s == null
        ? ''
        : s.isGranted
        ? l10n.permissionOn
        : s.isLimited
        ? l10n.permissionLimited
        : l10n.permissionOff;

    return ListTile(
      leading: Icon(
        permission == MediaPermission.camera
            ? Icons.photo_camera_outlined
            : Icons.photo_library_outlined,
        color: c.ink,
      ),
      title: Text(permission.title(l10n)),
      subtitle: Text(stateLabel),
      trailing: s == null
          ? null
          : TextButton(
              onPressed: () => onChange(s),
              child: Text(s.isDenied ? l10n.allow : l10n.openSettings),
            ),
    );
  }
}
