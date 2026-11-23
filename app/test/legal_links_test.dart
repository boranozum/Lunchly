import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/legal_links.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Locale locale, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('Turkish links open the Turkish sections', (tester) async {
    final opened = <Uri>[];
    await _pump(
      tester,
      const Locale('tr'),
      LegalLinks(open: (uri) async => opened.add(uri)),
    );

    await tester.tap(find.text('Gizlilik politikası'));
    await tester.tap(find.text('Destek'));

    expect(opened, [
      Uri.parse('https://lunchlyapp.fyi/privacy#tr'),
      Uri.parse('https://lunchlyapp.fyi/support#tr'),
    ]);
  });

  testWidgets('English links open the English sections', (tester) async {
    final opened = <Uri>[];
    await _pump(
      tester,
      const Locale('en'),
      LegalLinks(open: (uri) async => opened.add(uri)),
    );

    await tester.tap(find.text('Privacy policy'));
    await tester.tap(find.text('Support'));

    expect(opened, [
      Uri.parse('https://lunchlyapp.fyi/privacy#en'),
      Uri.parse('https://lunchlyapp.fyi/support#en'),
    ]);
  });

  testWidgets('privacy only, with a 44 px tap target', (tester) async {
    await _pump(
      tester,
      const Locale('tr'),
      const LegalLinks(showSupport: false),
    );

    expect(find.text('Destek'), findsNothing);
    expect(
      tester.getSize(find.byType(InkWell)).height,
      greaterThanOrEqualTo(44),
    );
  });
}
