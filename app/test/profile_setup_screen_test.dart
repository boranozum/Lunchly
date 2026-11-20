import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/app_locale.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/group/profile_setup_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('profile step validates the name and switches language live', (
    tester,
  ) async {
    tester.view.physicalSize =
        const Size(390, 844) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    appLocale.value = const Locale('tr');
    addTearDown(() => appLocale.value = null);

    // Never called: the test doesn't save.
    final repo = GroupRepository(
      SupabaseClient(
        'http://localhost',
        'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    );

    await tester.pumpWidget(
      ValueListenableBuilder<Locale?>(
        valueListenable: appLocale,
        builder: (context, locale, _) => MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: ProfileSetupScreen(repository: repo, onSaved: () {}),
        ),
      ),
    );

    expect(find.text('Adın ne?'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Fotoğraf ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Fotoğraf çek'), findsOneWidget);
    expect(find.text('Galeriden seç'), findsOneWidget);
    expect(find.text('Fotoğrafı kaldır'), findsNothing, reason: 'no photo yet');
    await tester.tapAt(const Offset(195, 40)); // dismiss the sheet
    await tester.pumpAndSettle();

    await tester.tap(find.text('Devam'));
    await tester.pump();
    expect(find.text('Bu alan zorunlu.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ilker');
    await tester.pump();
    expect(find.text('İ'), findsOneWidget, reason: 'Turkish dotted capital I');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text("What's your name?"), findsOneWidget);
    expect(find.text('I'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
