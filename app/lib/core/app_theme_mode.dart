import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light/dark/system choice from the profile sheet, remembered per device.
final appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

const _key = 'theme_mode';

Future<void> loadThemeMode() async {
  final saved = (await SharedPreferences.getInstance()).getString(_key);
  appThemeMode.value = ThemeMode.values.firstWhere(
    (m) => m.name == saved,
    orElse: () => ThemeMode.system,
  );
}

Future<void> setThemeMode(ThemeMode mode) async {
  appThemeMode.value = mode;
  await (await SharedPreferences.getInstance()).setString(_key, mode.name);
}
