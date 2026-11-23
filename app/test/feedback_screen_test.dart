import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/feedback/feedback_repository.dart';
import 'package:lunchly/features/feedback/feedback_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _Sent {
  _Sent(this.kind, this.message, this.groupId, this.screenshot, this.locale);

  final FeedbackKind kind;
  final String message;
  final String? groupId;
  final FeedbackImage? screenshot;
  final String locale;
}

class _FakeFeedback implements FeedbackRepository {
  final sent = <_Sent>[];
  Object? failWith;

  @override
  Future<FeedbackContext> loadContext() async => const FeedbackContext(
    appVersion: '1.0.3',
    build: '14',
    platform: 'android',
    osVersion: '15',
    device: 'Google Pixel 8',
  );

  @override
  Future<void> submit({
    required FeedbackKind kind,
    required String message,
    required FeedbackContext context,
    required String locale,
    String? groupId,
    FeedbackImage? screenshot,
  }) async {
    final error = failWith;
    if (error != null) throw error;
    sent.add(_Sent(kind, message, groupId, screenshot, locale));
  }
}

// A 1×1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Future<_FakeFeedback> _pump(
  WidgetTester tester, {
  ui.Image? previousScreen,
  Future<FeedbackImage?> Function()? pickImage,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeFeedback();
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
      home: FeedbackScreen(
        repository: repo,
        authorName: 'Ece',
        groupId: 'g-1',
        groupName: 'Kızılay Ofis Öğle',
        previousScreen: previousScreen,
        pickImage: pickImage ?? () async => null,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('sends an idea with the open group, then says thanks', (
    tester,
  ) async {
    final repo = await _pump(tester);

    await tester.tap(find.text('Öneri'));
    await tester.pump();
    expect(find.text('Neyi, nasıl isterdin?'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      '  Hava durumu büyük olsun  ',
    );
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();

    expect(repo.sent, hasLength(1));
    final sent = repo.sent.single;
    expect(sent.kind, FeedbackKind.idea);
    expect(sent.message, 'Hava durumu büyük olsun');
    expect(sent.groupId, 'g-1');
    expect(sent.screenshot, isNull);
    expect(sent.locale, 'tr');
    expect(find.text('Teşekkürler!'), findsOneWidget);

    await tester.tap(find.text('Bir tane daha yaz'));
    await tester.pumpAndSettle();
    expect(find.text('Ne yaptın, ne bekliyordun, ne oldu?'), findsOneWidget);
  });

  testWidgets('an empty message is not sent', (tester) async {
    final repo = await _pump(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Gönder'));
    await tester.pump();
    expect(find.text('Önce birkaç kelime yaz.'), findsOneWidget);
    expect(repo.sent, isEmpty);
  });

  testWidgets('offline: keeps the text and offers a retry', (tester) async {
    final repo = await _pump(tester);
    repo.failWith = const SocketException('offline');

    await tester.enterText(find.byType(TextField), 'Kart geri dönüyor');
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Gönderilemedi.'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
    expect(find.text('Kart geri dönüyor'), findsOneWidget);

    repo.failWith = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(repo.sent.single.message, 'Kart geri dönüyor');
  });

  testWidgets('shows what is sent along', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Seninle birlikte gönderilenler'));
    await tester.pumpAndSettle();
    expect(find.text('Ece'), findsOneWidget);
    expect(find.text('Kızılay Ofis Öğle'), findsOneWidget);
    expect(find.text('1.0.3 (14)'), findsOneWidget);
    expect(find.text('Google Pixel 8 · Android 15'), findsOneWidget);
  });

  testWidgets('"previous screen" is offered only when there is one', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Önceki ekranı al'), findsNothing);
    expect(find.text('Galeriden seç'), findsOneWidget);

    final image = await tester.runAsync(() => createTestImage());
    await _pump(tester, previousScreen: image);
    expect(find.text('Önceki ekranı al'), findsOneWidget);
  });

  testWidgets('a gallery image without marks is sent as picked', (
    tester,
  ) async {
    final picked = FeedbackImage(_png, extension: 'png');
    final repo = await _pump(tester, pickImage: () async => picked);

    await tester.runAsync(() async {
      await tester.tap(find.text('Galeriden seç'));
      // Let the image decode.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Galeriden'), findsOneWidget);
    expect(find.text('İşaret yok'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Menü kartı taşıyor');
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();
    expect(repo.sent.single.screenshot, same(picked));
  });
}
