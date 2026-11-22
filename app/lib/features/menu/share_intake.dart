import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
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

/// Holds an image shared into Lunchly (F-50) until the home screen can open
/// the menu flow with it.
///
/// The share can arrive before the user is signed in, has a profile, or is
/// in a group; it stays [pending] (and is saved, so the OTP round trip
/// through the mail app survives the app being killed) until a home screen
/// takes it. A saved share is dropped at the end of the day: the flow
/// publishes today's menu.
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

  /// Path of the shared image waiting for the menu flow.
  final pending = ValueNotifier<String?>(null);

  StreamSubscription<List<SharedFile>>? _sub;

  static const _pathKey = 'share_intake_path';
  static const _dayKey = 'share_intake_day';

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

  /// Keeps the first image of a share; anything else (text, links, video)
  /// is ignored. Returns whether an image was kept.
  Future<bool> _receive(List<SharedFile> files) async {
    if (files.isEmpty) return false;
    SharedFile? image;
    for (final f in files) {
      if (f.isImage || (f.mimeType?.startsWith('image/') ?? false)) {
        image = f;
        break;
      }
    }
    try {
      await _source.reset();
    } catch (e) {
      debugPrint('share: reset failed: $e');
    }
    if (image == null) {
      debugPrint('share: ignored a share without an image');
      return false;
    }
    // Saved first: taking it (as soon as pending changes) forgets it again.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pathKey, image.path);
    await prefs.setString(_dayKey, _dayOf(clock()));
    pending.value = image.path;
    return true;
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_pathKey);
    if (path == null) return;
    if (prefs.getString(_dayKey) == _dayOf(clock()) &&
        await _fileExists(path)) {
      pending.value = path;
    } else {
      await _forget();
    }
  }

  Future<void> _forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pathKey);
    await prefs.remove(_dayKey);
  }

  /// Takes the pending image for the menu flow; null if there's none.
  /// Throws [UnsupportedShare] when the file isn't a usable screenshot.
  Future<MenuImage?> take() async {
    final path = pending.value;
    if (path == null) return null;
    pending.value = null;
    await _forget();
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

/// Opens [onImage] with each image shared into Lunchly while [child] (the
/// home screen) is showing, including one shared before it appeared.
class ShareIntakeListener extends StatefulWidget {
  const ShareIntakeListener({
    super.key,
    required this.intake,
    required this.onImage,
    required this.child,
  });

  final ShareIntake intake;
  final Future<void> Function(MenuImage image) onImage;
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
    final MenuImage? image;
    try {
      image = await widget.intake.take();
    } on UnsupportedShare catch (e) {
      debugPrint('share: $e');
      if (mounted) {
        showMessage(context, AppLocalizations.of(context).menuShareUnusable);
      }
      return;
    } finally {
      _busy = false;
    }
    if (image == null || !mounted) return;
    // A share replaces whatever is open on top of Today, including a menu
    // flow started from an earlier share.
    Navigator.of(context).popUntil((route) => route.isFirst);
    unawaited(widget.onImage(image));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
