import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import 'menu_flow_screen.dart' show addToOpenMenuFlow;
import 'menu_repository.dart' show maxMenuImages;
import 'menu_widgets.dart';

/// Whether Lunchly shows up in the OS share sheet (F-50). Android has the
/// intent filter; iOS needs a Share Extension target and an App Group first
/// (manual Xcode steps), so it stays off there until then.
bool get shareSheetAvailable =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        (defaultTargetPlatform == TargetPlatform.iOS &&
            iosShareExtensionReady));

/// Flip once the iOS Share Extension and App Group are set up.
const iosShareExtensionReady = false;

/// A file another app shared into Lunchly.
typedef SharedFile = ({String path, String? mimeType, bool isImage});

/// Where shared files come from: the platform plugin, or a fake in tests.
abstract class ShareSource {
  /// What the app was launched with (cold start), if anything.
  Future<List<SharedFile>> initial();

  /// Shares that arrive while the app is running.
  Stream<List<SharedFile>> stream();

  /// Tells the platform the share was handled, so it isn't delivered again.
  Future<void> reset();
}

class _PluginShareSource implements ShareSource {
  static SharedFile _convert(SharedMediaFile f) => (
    path: f.path,
    mimeType: f.mimeType,
    isImage: f.type == SharedMediaType.image,
  );

  @override
  Future<List<SharedFile>> initial() async => [
    for (final f in await ReceiveSharingIntent.instance.getInitialMedia())
      _convert(f),
  ];

  @override
  Stream<List<SharedFile>> stream() => ReceiveSharingIntent.instance
      .getMediaStream()
      .map((files) => [for (final f in files) _convert(f)]);

  @override
  Future<void> reset() async => ReceiveSharingIntent.instance.reset();
}

/// The shared image could not be used as a menu screenshot.
class UnsupportedShare implements Exception {
  const UnsupportedShare(this.reason);

  final String reason;

  @override
  String toString() => 'UnsupportedShare($reason)';
}

/// Holds images shared into Lunchly (F-50) until the home screen can open
/// the menu flow with them.
///
/// The share can arrive before the user is signed in, has a profile, or is
/// in a group; it stays [pending] (and is saved, so the OTP round trip
/// through the mail app survives the app being killed) until a home screen
/// takes it. Shares that arrive before that add up (the cafeteria posts the
/// menu as more than one story), to [maxMenuImages]. A saved share is
/// dropped at the end of the day: the flow publishes today's menu.
class ShareIntake {
  ShareIntake({
    ShareSource? source,
    this.enabled = true,
    this.clock = DateTime.now,
    Future<Uint8List> Function(String path)? readFile,
    Future<bool> Function(String path)? fileExists,
  }) : _source = source ?? _PluginShareSource(),
       _readFile = readFile ?? ((path) => File(path).readAsBytes()),
       _fileExists = fileExists ?? ((path) => File(path).exists());

  static final instance = ShareIntake(enabled: shareSheetAvailable);

  final ShareSource _source;

  /// Off on platforms without a share sheet entry (and so in plain tests).
  final bool enabled;
  final DateTime Function() clock;
  final Future<Uint8List> Function(String path) _readFile;
  final Future<bool> Function(String path) _fileExists;

  /// Paths of the shared images waiting for the menu flow.
  final pending = ValueNotifier<List<String>?>(null);

  StreamSubscription<List<SharedFile>>? _sub;

  static const _pathsKey = 'share_intake_paths';
  static const _dayKey = 'share_intake_day';

  /// Where versions before multi-image shares kept the one path.
  static const _oldPathKey = 'share_intake_path';

  /// Menu screenshots the upload accepts (storage bucket limit: 10 MB).
  static const _extensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const maxBytes = 10 * 1024 * 1024;

  Future<void> init() async {
    if (!enabled) return;
    try {
      _sub = _source.stream().listen(
        _receive,
        onError: (Object e) => debugPrint('share: stream error: $e'),
      );
      final initial = await _source.initial();
      if (!await _receive(initial)) await _restore();
    } catch (e, st) {
      debugPrint('share: init failed: $e\n$st');
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    pending.dispose();
  }

  /// Keeps the images of a share (adding to any still waiting); anything
  /// else (text, links, video) is ignored. Returns whether an image was kept.
  Future<bool> _receive(List<SharedFile> files) async {
    if (files.isEmpty) return false;
    final images = [
      for (final f in files)
        if (f.isImage || (f.mimeType?.startsWith('image/') ?? false)) f.path,
    ];
    try {
      await _source.reset();
    } catch (e) {
      debugPrint('share: reset failed: $e');
    }
    if (images.isEmpty) {
      debugPrint('share: ignored a share without an image');
      return false;
    }
    final paths = [
      ...?pending.value,
      for (final p in images)
        if (!(pending.value?.contains(p) ?? false)) p,
    ].take(maxMenuImages).toList();
    // Saved first: taking it (as soon as pending changes) forgets it again.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_pathsKey, paths);
    await prefs.setString(_dayKey, _dayOf(clock()));
    pending.value = paths;
    return true;
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_pathsKey);
    if (saved == null || saved.isEmpty) {
      await _forget();
      return;
    }
    final paths = <String>[];
    if (prefs.getString(_dayKey) == _dayOf(clock())) {
      for (final p in saved) {
        if (await _fileExists(p)) paths.add(p);
      }
    }
    if (paths.isEmpty) {
      await _forget();
    } else {
      pending.value = paths;
    }
  }

  Future<void> _forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pathsKey);
    await prefs.remove(_oldPathKey);
    await prefs.remove(_dayKey);
  }

  /// Takes the pending images for the menu flow; empty if there are none.
  /// Files that aren't usable screenshots are left out; throws
  /// [UnsupportedShare] when none is.
  Future<List<MenuImage>> take() async {
    final paths = pending.value;
    if (paths == null || paths.isEmpty) return const [];
    pending.value = null;
    await _forget();
    final images = <MenuImage>[];
    UnsupportedShare? problem;
    for (final path in paths) {
      try {
        images.add(await _load(path));
      } on UnsupportedShare catch (e) {
        debugPrint('share: skipped $path: $e');
        problem = e;
      }
    }
    if (images.isEmpty) throw problem ?? const UnsupportedShare('none');
    return images;
  }

  Future<MenuImage> _load(String path) async {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (!_extensions.contains(ext)) throw UnsupportedShare('format $ext');
    final Uint8List bytes;
    try {
      bytes = await _readFile(path);
    } catch (e) {
      // Deleted from the cache, or a URI the app can no longer read.
      throw UnsupportedShare('unreadable: $e');
    }
    if (bytes.isEmpty) throw const UnsupportedShare('empty');
    if (bytes.length > maxBytes) throw const UnsupportedShare('too large');
    return (bytes: bytes, extension: ext);
  }

  static String _dayOf(DateTime t) => '${t.year}-${t.month}-${t.day}';
}

/// Opens [onImages] with the images shared into Lunchly while [child] (the
/// home screen) is showing, including ones shared before it appeared. When
/// a menu flow is already open, they join it instead (the second story).
class ShareIntakeListener extends StatefulWidget {
  const ShareIntakeListener({
    super.key,
    required this.intake,
    required this.onImages,
    required this.child,
  });

  final ShareIntake intake;
  final Future<void> Function(List<MenuImage> images) onImages;
  final Widget child;

  @override
  State<ShareIntakeListener> createState() => _ShareIntakeListenerState();
}

class _ShareIntakeListenerState extends State<ShareIntakeListener> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.intake.pending.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    widget.intake.pending.removeListener(_check);
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy || !mounted || widget.intake.pending.value == null) return;
    _busy = true;
    final List<MenuImage> images;
    try {
      images = await widget.intake.take();
    } on UnsupportedShare catch (e) {
      debugPrint('share: $e');
      if (mounted) {
        showMessage(context, AppLocalizations.of(context).menuShareUnusable);
      }
      return;
    } finally {
      _busy = false;
      // Another share that arrived meanwhile.
      if (mounted && widget.intake.pending.value != null) {
        scheduleMicrotask(_check);
      }
    }
    if (images.isEmpty || !mounted) return;
    // The next story of a menu being added goes into that flow.
    if (addToOpenMenuFlow(images)) return;
    // Otherwise a share replaces whatever is open on top of Today.
    Navigator.of(context).popUntil((route) => route.isFirst);
    unawaited(widget.onImages(images));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
