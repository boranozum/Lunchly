import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Future<void> Function() onRefresh, {
  Brightness brightness = Brightness.light,
  bool reduceMotion = false,
}) => MaterialApp(
  theme: buildTheme(brightness),
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: child!,
  ),
  home: Scaffold(
    body: LunchlyRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [for (var i = 0; i < 30; i++) Text('row $i')],
      ),
    ),
  ),
);

final _refreshing = find.bySemanticsLabel('Refreshing');

void main() {
  testWidgets('pulling past the threshold refreshes; dots loop, then retract', (
    tester,
  ) async {
    final done = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      _app(() {
        calls++;
        return done.future;
      }),
    );
    expect(find.byType(CustomPaint), findsWidgets);
    final paintsBefore = tester.widgetList(find.byType(CustomPaint)).length;

    await tester.fling(find.text('row 0'), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    expect(_refreshing, findsOneWidget);
    // The steam loop keeps running while the refresh is pending.
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.hasRunningAnimations, isTrue);

    done.complete();
    await tester.pumpAndSettle();
    expect(_refreshing, findsNothing);
    expect(
      tester.widgetList(find.byType(CustomPaint)).length,
      paintsBefore,
      reason: 'the indicator is gone once it has retracted',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('bouncing physics: releasing an armed pull refreshes', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(_app(() async => calls++));
    await tester.fling(find.text('row 0'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(_refreshing, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'a short pull does not refresh',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(_app(() async => calls++));
      await tester.drag(find.text('row 0'), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(_refreshing, findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  for (final brightness in Brightness.values) {
    testWidgets('reduced motion: static dots, settles ($brightness)', (
      tester,
    ) async {
      final done = Completer<void>();
      await tester.pumpWidget(
        _app(() => done.future, brightness: brightness, reduceMotion: true),
      );
      await tester.fling(find.text('row 0'), const Offset(0, 300), 1000);
      // Settles even though the refresh is still pending: nothing loops.
      await tester.pumpAndSettle();
      expect(_refreshing, findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);

      done.complete();
      await tester.pumpAndSettle();
      expect(_refreshing, findsNothing);
    });
  }
}
