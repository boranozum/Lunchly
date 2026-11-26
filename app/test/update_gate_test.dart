import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/update/app_requirements.dart';
import 'package:lunchly/features/update/update_gate.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server {
  _Server(this.requirements);

  AppRequirements? requirements;
  bool fail = false;
  int calls = 0;

  Future<AppRequirements?> fetch() async {
    calls++;
    if (fail) throw Exception('offline');
    return requirements;
  }
}

AppRequirements _req(int min, int latest) =>
    AppRequirements(minBuild: min, latestBuild: latest, updateUrl: 'x://');

UpdateChecker _checker(
  _Server server, {
  int build = 5,
  DateTime Function()? clock,
}) => UpdateChecker(
  fetch: server.fetch,
  installed: () async => (version: '1.0.0', build: build),
  prefs: SharedPreferences.getInstance,
  clock: clock,
);

Future<void> _pump(WidgetTester tester, UpdateChecker checker) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: const Locale('tr'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: UpdateGate(
          checker: checker,
          child: const Scaffold(
            body: Column(children: [UpdateBanner(), Text('Bugün')]),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('below the minimum: only the update screen', (tester) async {
    await _pump(tester, _checker(_Server(_req(6, 6)), build: 5));
    await tester.pumpAndSettle();

    expect(find.text('Güncelleme gerekli'), findsOneWidget);
    expect(find.text('1.0.0 (5)'), findsOneWidget);
    expect(find.text('Derleme 6 veya üstü'), findsOneWidget);
    expect(find.text('Güncelle'), findsOneWidget);
    expect(find.text('Bugün'), findsNothing);
  });

  testWidgets('a newer build: the app, with a banner that stays closed', (
    tester,
  ) async {
    final server = _Server(_req(1, 6));
    await _pump(tester, _checker(server, build: 5));
    await tester.pumpAndSettle();

    expect(find.text('Bugün'), findsOneWidget);
    expect(find.text('Yeni sürüm hazır'), findsOneWidget);

    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni sürüm hazır'), findsNothing);

    // Still closed on the next launch for the same latest build...
    await _pump(tester, _checker(server, build: 5));
    await tester.pumpAndSettle();
    expect(find.text('Yeni sürüm hazır'), findsNothing);

    // ...and back for a newer one.
    server.requirements = _req(1, 7);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, _checker(server, build: 5));
    await tester.pumpAndSettle();
    expect(find.text('Yeni sürüm hazır'), findsOneWidget);
  });

  testWidgets('up to date: no banner', (tester) async {
    await _pump(tester, _checker(_Server(_req(1, 5)), build: 5));
    await tester.pumpAndSettle();
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.text('Yeni sürüm hazır'), findsNothing);
  });

  testWidgets('the check fails: the app carries on', (tester) async {
    final server = _Server(_req(9, 9))..fail = true;
    await _pump(tester, _checker(server, build: 5));
    await tester.pumpAndSettle();
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.text('Güncelleme gerekli'), findsNothing);
  });

  test('asks again at most hourly, unless forced', () async {
    var now = DateTime(2026, 12, 1, 10);
    final server = _Server(_req(1, 5));
    final checker = _checker(server, clock: () => now);
    await checker.check();
    await checker.check();
    expect(server.calls, 1);
    now = now.add(const Duration(minutes: 61));
    await checker.check();
    expect(server.calls, 2);
    await checker.check(force: true);
    expect(server.calls, 3);
  });

  test('a later raise of the minimum blocks a running app', () async {
    final server = _Server(_req(1, 5));
    final checker = _checker(server, build: 5);
    await checker.check();
    expect(checker.blocked, isFalse);
    server.requirements = _req(6, 6);
    await checker.check(force: true);
    expect(checker.blocked, isTrue);
    expect(checker.showBanner, isFalse);
  });
}
