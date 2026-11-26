import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/core/widgets.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet whose content is far taller than the screen, scrolling like the
/// "Kimler var?" sheet, with the handle inside the scroll view.
Widget _longSheet(BuildContext context) => SingleChildScrollView(
  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetHandle(),
      for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('row $i')),
    ],
  ),
);

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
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
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showLunchlySheet<void>(context, builder: _longSheet),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.text('row 0'), findsOneWidget);
}

Offset _handle(WidgetTester tester) =>
    tester.getCenter(find.byType(SheetHandle));

void main() {
  testWidgets('a long sheet leaves backdrop above it, and tapping it closes', (
    tester,
  ) async {
    await _open(tester);
    final top = _handle(tester).dy;
    expect(top, greaterThan(40), reason: 'backdrop gap above the panel');

    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsNothing);
  });

  testWidgets('dragging the handle down closes a scrolling sheet', (
    tester,
  ) async {
    await _open(tester);
    await tester.dragFrom(_handle(tester), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsNothing);
  });

  testWidgets('a short drag on the handle springs back', (tester) async {
    await _open(tester);
    final before = _handle(tester);
    await tester.timedDragFrom(
      before,
      const Offset(0, 60),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsOneWidget);
    expect(_handle(tester), before);
  });

  testWidgets('dragging inside the content scrolls, not closes', (
    tester,
  ) async {
    await _open(tester);
    final before = tester.getTopLeft(find.text('row 5'));
    await tester.drag(find.text('row 5'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('row 5'), findsOneWidget, reason: 'sheet still open');
    expect(tester.getTopLeft(find.text('row 5')).dy, lessThan(before.dy));
  });
}
