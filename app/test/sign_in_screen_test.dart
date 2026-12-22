import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand_lockup.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/auth/sign_in_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Brightness brightness) => MaterialApp(
  theme: buildTheme(brightness),
  locale: const Locale('tr'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: const SignInScreen(),
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('welcome → email, validates before sending ($brightness)', (
      tester,
    ) async {
      tester.view.physicalSize =
          const Size(390, 844) * tester.view.devicePixelRatio;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(brightness));
      expect(
        find.text('Öğle yemeği kararı, günde bir dokunuşla.'),
        findsOneWidget,
      );
      expect(find.byType(LunchlyLockup), findsOneWidget);
      expect(find.byIcon(Icons.restaurant), findsNothing);

      await tester.tap(find.text('E-posta ile başla'));
      await tester.pump();
      expect(find.text('E-postanı yaz'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'not-an-email');
      await tester.tap(find.text('Kod gönder'));
      await tester.pump();
      expect(find.text('Geçerli bir e-posta adresi gir.'), findsOneWidget);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pump();
      expect(find.text('E-posta ile başla'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('largest text size: the preview cards give way to the headline', (
    tester,
  ) async {
    tester.view.physicalSize =
        const Size(390, 844) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(Brightness.light));
    expect(find.text('Usta Dürüm'), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(find.text('Usta Dürüm'), findsNothing);
    expect(
      find.text('Öğle yemeği kararı, günde bir dokunuşla.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
