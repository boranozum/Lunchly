import 'dart:convert';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/core/widgets.dart';
import 'package:lunchly/features/group/avatar_editor.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/home/edit_profile_sheet.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _noPhoto = Profile(
  id: 'u1',
  displayName: 'Boran',
  locale: 'tr',
  avatarColor: 'terracotta',
);

const _withPhoto = Profile(
  id: 'u1',
  displayName: 'Boran',
  locale: 'tr',
  avatarColor: 'terracotta',
  avatarPath: 'u1/old.jpg',
);

/// A 1×1 PNG, so the preview decodes.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _FakeRepo extends GroupRepository {
  _FakeRepo(this.profile)
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  Profile profile;
  final saved = <(String, String)>[];
  final uploads = <String>[];
  final avatarSets = <String?>[];
  final deleted = <String>[];

  @override
  Future<Profile> saveMyProfile({
    required String displayName,
    required String locale,
    required String avatarColor,
  }) async {
    saved.add((displayName, avatarColor));
    return profile = Profile(
      id: profile.id,
      displayName: displayName,
      locale: locale,
      avatarColor: avatarColor,
      avatarPath: profile.avatarPath,
    );
  }

  @override
  Future<String> uploadAvatar(
    Uint8List bytes, {
    required String extension,
  }) async {
    uploads.add(extension);
    return 'u1/new.$extension';
  }

  @override
  Future<Profile> setMyAvatar(String? path) async {
    avatarSets.add(path);
    return profile = Profile(
      id: profile.id,
      displayName: profile.displayName,
      locale: profile.locale,
      avatarColor: profile.avatarColor,
      avatarPath: path,
    );
  }

  @override
  Future<void> deleteAvatar(String path) async => deleted.add(path);

  // No network in tests: the preview falls back to the initial.
  @override
  Future<String> avatarUrl(String path) async => 'http://localhost/$path';
}

/// Opens the sheet from a button and records what it pops with.
class _Host extends StatelessWidget {
  const _Host({
    required this.profile,
    required this.repo,
    required this.choice,
    required this.onResult,
  });

  final Profile profile;
  final _FakeRepo repo;
  final AvatarPhotoChoice? Function(bool hasPhoto) choice;
  final ValueChanged<Profile?> onResult;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Builder(
        builder: (context) => TextButton(
          onPressed: () async => onResult(
            await showLunchlySheet<Profile>(
              context,
              builder: (_) => EditProfileSheet(
                profile: profile,
                repository: repo,
                choosePhoto: (_, {required hasPhoto}) async => choice(hasPhoto),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
}

Future<void> _open(
  WidgetTester tester, {
  required Profile profile,
  required _FakeRepo repo,
  required AvatarPhotoChoice? Function(bool hasPhoto) choice,
  required ValueChanged<Profile?> onResult,
}) async {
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
      home: _Host(
        profile: profile,
        repo: repo,
        choice: choice,
        onResult: onResult,
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('adds a first photo and a new color, saved together', (
    tester,
  ) async {
    final repo = _FakeRepo(_noPhoto);
    final asked = <bool>[];
    Profile? result;
    await _open(
      tester,
      profile: _noPhoto,
      repo: repo,
      choice: (hasPhoto) {
        asked.add(hasPhoto);
        return AvatarPhotoPicked(PickedAvatarPhoto(_png, 'jpg'));
      },
      onResult: (p) => result = p,
    );

    expect(find.text('Profili düzenle'), findsOneWidget);
    expect(find.text('Boran'), findsOneWidget, reason: 'name prefilled');
    expect(find.text('B'), findsOneWidget, reason: 'initial without a photo');

    await tester.tap(find.bySemanticsLabel('Fotoğraf ekle'));
    await tester.pumpAndSettle();
    expect(asked, [false]);
    expect(find.bySemanticsLabel('Fotoğrafı değiştir'), findsOneWidget);
    expect(repo.uploads, isEmpty, reason: 'uploaded only on save');

    await tester.tap(find.bySemanticsLabel('Mavi'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repo.saved, [('Boran', 'blue')]);
    expect(repo.uploads, ['jpg']);
    expect(repo.avatarSets, ['u1/new.jpg']);
    expect(repo.deleted, isEmpty);
    expect(result?.avatarPath, 'u1/new.jpg');
    expect(result?.avatarColor, 'blue');
    expect(find.text('Profili düzenle'), findsNothing);
  });

  testWidgets('removes the current photo and deletes its file', (tester) async {
    final repo = _FakeRepo(_withPhoto);
    final asked = <bool>[];
    Profile? result;
    await _open(
      tester,
      profile: _withPhoto,
      repo: repo,
      choice: (hasPhoto) {
        asked.add(hasPhoto);
        return const AvatarPhotoRemoved();
      },
      onResult: (p) => result = p,
    );

    await tester.tap(find.bySemanticsLabel('Fotoğrafı değiştir'));
    await tester.pumpAndSettle();
    expect(asked, [true], reason: 'remove is offered with a photo');
    expect(find.bySemanticsLabel('Fotoğraf ekle'), findsOneWidget);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repo.saved, isEmpty, reason: 'name and color unchanged');
    expect(repo.avatarSets, [null]);
    expect(repo.deleted, ['u1/old.jpg']);
    expect(result?.avatarPath, isNull);
  });

  testWidgets('needs a name, and saves nothing when nothing changed', (
    tester,
  ) async {
    final repo = _FakeRepo(_noPhoto);
    var popped = false;
    Profile? result;
    await _open(
      tester,
      profile: _noPhoto,
      repo: repo,
      choice: (_) => null,
      onResult: (p) {
        popped = true;
        result = p;
      },
    );

    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('Bu alan zorunlu.'), findsOneWidget);
    expect(repo.saved, isEmpty);

    await tester.enterText(find.byType(TextField), 'Boran');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(result, isNull);
    expect(repo.saved, isEmpty);
    expect(repo.avatarSets, isEmpty);
  });
}
