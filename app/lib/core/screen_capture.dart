import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps the whole app (MaterialApp.builder) so the feedback form can attach
/// "the screen before": what the user saw when they opened it.
class ScreenCapture extends StatelessWidget {
  const ScreenCapture({super.key, required this.child});

  final Widget child;

  static final _key = GlobalKey();

  /// Grabs what's on screen now, or null if it can't (nothing laid out yet,
  /// or in tests). Capped at 2x so a screenshot stays around 1 MB as PNG.
  static Future<ui.Image?> grab(BuildContext context) async {
    final boundary = _key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || boundary.debugNeedsPaint) {
      return null;
    }
    final ratio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    try {
      return await boundary.toImage(pixelRatio: ratio);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(key: _key, child: child);
}
