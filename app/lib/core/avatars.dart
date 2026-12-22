import 'package:material_ui/material_ui.dart';

import '../features/group/group_repository.dart';
import 'theme.dart';

/// First letter, upper-cased the Turkish way when the app is in Turkish
/// (Dart's toUpperCase turns i into I, not İ).
String initialOf(String name, {required String languageCode}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  final first = trimmed.characters.first;
  if (languageCode == 'tr') {
    if (first == 'i') return 'İ';
    if (first == 'ı') return 'I';
  }
  return first.toUpperCase();
}

/// The user's avatar: their photo if they have one, otherwise their initial on
/// their avatar color.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    required this.repository,
    required this.size,
  });

  final Profile profile;
  final GroupRepository repository;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AvatarColor.fromKey(profile.avatarColor).color;
    final initial = Center(
      child: Text(
        initialOf(
          profile.displayName,
          languageCode: Localizations.localeOf(context).languageCode,
        ),
        // The badge doesn't grow with the text size, so neither does this.
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final path = profile.avatarPath;

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: path == null
          ? initial
          : FutureBuilder<String>(
              future: repository.avatarUrl(path),
              builder: (context, snapshot) => snapshot.hasData
                  ? Image.network(
                      snapshot.data!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => initial,
                    )
                  : initial,
            ),
    );
  }
}

/// A group's rounded-square badge with its initial. Groups have no color of
/// their own yet, so one is picked from the avatar palette by group id.
class GroupBadge extends StatelessWidget {
  const GroupBadge({super.key, required this.group, required this.size});

  final Group group;
  final double size;

  static Color colorFor(Group group) {
    final hash = group.id.codeUnits.fold<int>(
      0,
      (a, b) => (a * 31 + b) & 0x7fffffff,
    );
    return AvatarColor.values[hash % AvatarColor.values.length].color;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorFor(group),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        initialOf(
          group.name,
          languageCode: Localizations.localeOf(context).languageCode,
        ),
        // The badge doesn't grow with the text size, so neither does this.
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
