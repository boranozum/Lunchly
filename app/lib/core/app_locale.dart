import 'package:material_ui/material_ui.dart';

/// The app's language. Null follows the device; once signed in it follows the
/// profile's `locale`, and the profile setup toggle changes it live.
final appLocale = ValueNotifier<Locale?>(null);
