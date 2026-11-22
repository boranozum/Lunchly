import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/brand_lockup.dart';
import 'package:lunchly/core/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home, {Brightness brightness = Brightness.light}) =>
    MaterialApp(theme: buildTheme(brightness), home: home);

double _rise(WidgetTester tester) =>
    tester.widget<LunchlyBowl>(find.byType(LunchlyBowl)).rise;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('dots wait for the splash to reveal, then rise ($brightness)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          brightness: brightness,
          const LunchlySplash(child: Center(child: LunchlyLockup())),
        ),
      );
      expect(_rise(tester), 0);

      // Still covered by the splash: nothing plays yet.
      await tester.pump(const Duration(milliseconds: 1000));
      expect(_rise(tester), 0);

      // The splash starts fading at 1.1 s; the rise starts with it.
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_rise(tester), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(_rise(tester), 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('rises straight away without a splash', (tester) async {
    await tester.pumpWidget(_app(const Center(child: LunchlyLockup())));
    await tester.pump(LunchlyLockup.duration ~/ 2);
    expect(_rise(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(_rise(tester), 1);
  });

  testWidgets('at rest when animations are disabled', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(const LunchlySplash(child: Center(child: LunchlyLockup()))),
      ),
    );
    expect(_rise(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('one image named Lunchly, symbol at least 32 px', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const Center(child: LunchlyLockup(animate: false))),
    );
    expect(find.bySemanticsLabel('Lunchly'), findsOneWidget);

    // LunchlyBowl draws the 152-unit-tall mark in a 256-unit square.
    final square = tester.getSize(find.byType(LunchlyBowl)).height;
    expect(square * 152 / 256, greaterThanOrEqualTo(32));
    semantics.dispose();
  });
}
