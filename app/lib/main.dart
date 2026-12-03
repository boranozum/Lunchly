import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/env.dart';
import 'core/app_locale.dart';
import 'core/app_theme_mode.dart';
import 'core/brand.dart';
import 'core/crash_reporting.dart';
import 'core/debug_slow_network.dart';
import 'core/dev_accounts.dart';
import 'core/push_notifications.dart';
import 'core/screen_capture.dart';
import 'core/theme.dart';
import 'features/auth/auth_gate.dart';
import 'features/menu/share_intake.dart';
import 'features/update/update_gate.dart';
import 'l10n/app_localizations.dart';

/// Errors gotrue puts on the auth stream. A token refresh that fails for lack
/// of network is retried on the next auto-refresh tick, so it isn't reported;
/// without this handler it reached [PlatformDispatcher.onError] as a fatal.
void _onAuthStreamError(Object error, StackTrace stack) {
  if (error is AuthRetryableFetchException) return;
  CrashReporting.recordError(error, stack);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // First, so that crash reports cover the rest of start-up.
  if (await initFirebase()) await CrashReporting.init();
  Env.assertConfigured();

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
    httpClient: debugSlowNetworkClient(), // debug builds only
  );

  Supabase.instance.client.auth.onAuthStateChange.listen((state) {
    CrashReporting.setUser(state.session?.user.id);
    // Back to the device language after signing out.
    if (state.event == AuthChangeEvent.signedOut) appLocale.value = null;
  }, onError: _onAuthStreamError);

  await PushNotifications.init(); // Android only for now
  await loadThemeMode();
  await DevAccounts.init(Env.supabaseUrl); // debug builds only
  // Images shared from other apps (F-50); kept until the home screen opens.
  await ShareIntake.instance.init();
  runApp(const LunchlyApp());
}

class LunchlyApp extends StatelessWidget {
  const LunchlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLocale, appThemeMode]),
      builder: (context, _) => MaterialApp(
        locale: appLocale.value,
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: appThemeMode.value,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        // The feedback form can attach what was on screen before it.
        builder: (context, child) => ScreenCapture(child: child!),
        // The update check sits above sign-in, so it also covers a broken one.
        home: const LunchlySplash(child: UpdateGate(child: AuthGate())),
      ),
    );
  }
}
