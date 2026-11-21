import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/app_permissions.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/settings/permissions_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('flutter.baseflow.com/permissions/methods');
const _denied = 0, _granted = 1, _permanentlyDenied = 4;
const _camera = 1, _locationWhenInUse = 5, _photos = 9, _notification = 17;

/// Fakes the permission plugin. Returns the calls it received.
List<MethodCall> _fakePermissions(
  Map<int, int> statuses, {
  int requestResult = _granted,
}) {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'checkPermissionStatus':
            return statuses[call.arguments as int] ?? _denied;
          case 'requestPermissions':
            final asked = (call.arguments as List).cast<int>();
            for (final p in asked) {
              statuses[p] = requestResult;
            }
            return {for (final p in asked) p: requestResult};
          case 'openAppSettings':
            return true;
        }
        return null;
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );
  return calls;
}

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  locale: const Locale('tr'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// A button that runs [ensurePermission] and shows the result.
class _Probe extends StatefulWidget {
  const _Probe(this.permission);

  final AppPermission permission;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  bool? result;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () async {
            final ok = await ensurePermission(context, widget.permission);
            setState(() => result = ok);
          },
          child: const Text('go'),
        ),
        Text('result: $result'),
      ],
    ),
  );
}

void main() {
  testWidgets('explains first, then asks the system', (tester) async {
    final calls = _fakePermissions({_camera: _denied});
    await tester.pumpWidget(_app(const _Probe(AppPermission.camera)));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Profil fotoğrafını çekmek için'),
      findsOneWidget,
    );
    expect(calls.where((c) => c.method == 'requestPermissions'), isEmpty);

    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'requestPermissions'), hasLength(1));
    expect(find.text('result: true'), findsOneWidget);
  });

  testWidgets('"Not now" does not trigger the system prompt', (tester) async {
    final calls = _fakePermissions({_camera: _denied});
    await tester.pumpWidget(_app(const _Probe(AppPermission.camera)));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Şimdi değil'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'requestPermissions'), isEmpty);
    expect(find.text('result: false'), findsOneWidget);
  });

  testWidgets('points to Settings when permanently denied', (tester) async {
    final calls = _fakePermissions({_camera: _permanentlyDenied});
    await tester.pumpWidget(_app(const _Probe(AppPermission.camera)));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayarları aç'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'openAppSettings'), hasLength(1));
    expect(find.text('result: false'), findsOneWidget);
  });

  testWidgets('granted skips all dialogs', (tester) async {
    _fakePermissions({_camera: _granted});
    await tester.pumpWidget(_app(const _Probe(AppPermission.camera)));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('result: true'), findsOneWidget);
  });

  testWidgets('Android: gallery needs no permission', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final calls = _fakePermissions({_photos: _denied});
    await tester.pumpWidget(_app(const _Probe(AppPermission.photos)));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, isEmpty);
    expect(find.text('result: true'), findsOneWidget);
  });

  testWidgets('permissions screen shows status and lets you change it', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final calls = _fakePermissions({
      _camera: _denied,
      _photos: _granted,
      _locationWhenInUse: _granted,
      _notification: _permanentlyDenied,
    });
    await tester.pumpWidget(_app(const PermissionsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Fotoğraflar'), findsOneWidget);
    expect(find.text('Konum'), findsOneWidget);
    expect(find.text('Bildirimler'), findsOneWidget);
    expect(find.text('Kapalı'), findsNWidgets(2));
    expect(find.text('Açık'), findsNWidgets(2));

    // Undecided camera: ask in place.
    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'requestPermissions'), hasLength(1));
    expect(find.text('Açık'), findsNWidgets(3));

    // Granted ones can only be turned off in Settings.
    await tester.tap(find.text('Ayarları aç').first);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'openAppSettings'), hasLength(1));
  });
}
