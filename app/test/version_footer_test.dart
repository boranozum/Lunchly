import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand_lockup.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/home/version_footer.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

Future<PackageInfo> _info() async => PackageInfo(
  appName: 'Lunchly',
  packageName: 'com.boranozum.lunchly',
  version: '1.2.0',
  buildNumber: '7',
);

Future<void> _pump(WidgetTester tester, Locale locale) => tester.pumpWidget(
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
    home: const Scaffold(body: VersionFooter(loadInfo: _info)),
  ),
);

void main() {
  testWidgets('grey logo, still, with the version and build', (tester) async {
    await _pump(tester, const Locale('tr'));
    await tester.pump();

    expect(find.bySemanticsLabel('Lunchly'), findsOneWidget);
    expect(find.text('Sürüm 1.2.0 (7)'), findsOneWidget);
    // One colour, and it never animates.
    final lockup = tester.widget<LunchlyLockup>(find.byType(LunchlyLockup));
    expect(lockup.animate, isFalse);
    expect(lockup.color, isNotNull);
    expect(tester.hasRunningAnimations, isFalse);
    // At least the 96 px minimum for the horizontal logo.
    expect(
      tester.getSize(find.byType(LunchlyLockup)).width,
      greaterThanOrEqualTo(96),
    );
  });

  testWidgets('English', (tester) async {
    await _pump(tester, const Locale('en'));
    await tester.pump();
    expect(find.text('Version 1.2.0 (7)'), findsOneWidget);
  });
}
