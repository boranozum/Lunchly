import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home, {Brightness brightness = Brightness.light}) =>
    MaterialApp(theme: buildTheme(brightness), home: home);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('splash plays over the app, then reveals it ($brightness)', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          brightness: brightness,
          LunchlySplash(
            child: Center(
              child: TextButton(
                onPressed: () => taps++,
                child: const Text('app'),
              ),
            ),
          ),
        ),
      );
      // The app builds underneath from the start; the splash blocks taps.
      expect(find.text('app'), findsOneWidget);
      expect(find.text('Lunchly'), findsOneWidget);
      await tester.tap(find.text('app'), warnIfMissed: false);
      expect(taps, 0);

      await tester.pump(LunchlySplash.duration ~/ 2);
      expect(find.text('Lunchly'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Lunchly'), findsNothing);
      await tester.tap(find.text('app'));
      expect(taps, 1);
    });
  }

  testWidgets('no splash when animations are disabled', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(const LunchlySplash(child: Text('app'))),
      ),
    );
    expect(find.text('Lunchly'), findsNothing);
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('loader keeps looping and sits at the launch-screen size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const Scaffold(body: Center(child: LunchlyLoader()))),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(
      tester.getSize(find.byType(LunchlyLoader)),
      const Size.square(LunchlyMark.canvasSize),
    );
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('dots: half as tall as wide, looping, still without animations', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const Center(child: LunchlyDots(width: 40))));
    expect(tester.getSize(find.byType(LunchlyDots)), const Size(40, 20));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(const Center(child: LunchlyDots())),
      ),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('decided: the dots settle, then hand over to the icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Center(
          child: LunchlyDecided(icon: Icons.restaurant, color: Colors.white),
        ),
      ),
    );
    // While the dots settle, only the mark shows.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byIcon(Icons.restaurant), findsNothing);
    expect(tester.hasRunningAnimations, isTrue);

    // It plays once and ends on the icon.
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.restaurant), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('decided: the icon straight away without animations', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(
          const Center(
            child: LunchlyDecided(icon: Icons.restaurant, color: Colors.white),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.restaurant), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
