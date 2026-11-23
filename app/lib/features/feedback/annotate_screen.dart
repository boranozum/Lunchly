import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// One pen stroke, in coordinates relative to the image (0..1), so it draws
/// the same on the small preview and on the full-size export.
class Stroke {
  const Stroke(this.points, this.pen);

  final List<Offset> points;
  final Pen pen;
}

enum Pen {
  orange(Color(0xFFFF5A1F), 0.012, 1),
  yellow(Color(0xFFFACC15), 0.04, 0.55),
  white(Color(0xFFF3F0EA), 0.012, 1),
  black(Color(0xFF1C1A17), 0.012, 1);

  const Pen(this.color, this.width, this.opacity);

  final Color color;

  /// Stroke width as a share of the image width.
  final double width;
  final double opacity;
}

/// Paints [strokes] over an image of [size].
void paintStrokes(Canvas canvas, Size size, List<Stroke> strokes) {
  for (final s in strokes) {
    final paint = Paint()
      ..color = s.pen.color.withValues(alpha: s.pen.opacity)
      ..strokeWidth = s.pen.width * size.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final pts = [
      for (final p in s.points) Offset(p.dx * size.width, p.dy * size.height),
    ];
    if (pts.length == 1) {
      canvas.drawPoints(ui.PointMode.points, pts, paint);
      continue;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }
}

/// Draws the image with its strokes into PNG bytes at the image's own size.
Future<List<int>> flattenToPng(ui.Image image, List<Stroke> strokes) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(image.width.toDouble(), image.height.toDouble());
  canvas.drawImage(image, Offset.zero, Paint());
  paintStrokes(canvas, size, strokes);
  final out = await recorder.endRecording().toImage(image.width, image.height);
  final data = await out.toByteData(format: ui.ImageByteFormat.png);
  out.dispose();
  return data!.buffer.asUint8List();
}

/// Board 93: mark the problem on the screenshot. Pops with the new strokes,
/// or null when cancelled.
class AnnotateScreen extends StatefulWidget {
  const AnnotateScreen({super.key, required this.image, required this.strokes});

  final ui.Image image;
  final List<Stroke> strokes;

  @override
  State<AnnotateScreen> createState() => _AnnotateScreenState();
}

class _AnnotateScreenState extends State<AnnotateScreen> {
  late final List<Stroke> _strokes = [...widget.strokes];
  Pen _pen = Pen.orange;

  static const _bg = Color(0xFF0E0D0C);
  static const _fg = Color(0xFFF3F0EA);
  static const _accent = Color(0xFFFF7A45);

  Offset _rel(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final aspect = widget.image.width / widget.image.height;
    final penLabels = {
      Pen.orange: l10n.feedbackPenOrange,
      Pen.yellow: l10n.feedbackPenYellow,
      Pen.white: l10n.feedbackPenWhite,
      Pen.black: l10n.feedbackPenBlack,
    };
    final buttonStyle = TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      foregroundColor: _fg,
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
    );

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    TextButton(
                      style: buttonStyle,
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.cancel),
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.feedbackAnnotateTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _fg,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      style: buttonStyle.copyWith(
                        foregroundColor: const WidgetStatePropertyAll(_accent),
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, _strokes),
                      child: Text(l10n.feedbackAnnotateDone),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: aspect,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final size = box.biggest;
                          return GestureDetector(
                            onPanStart: (d) => setState(
                              () => _strokes.add(
                                Stroke([_rel(d.localPosition, size)], _pen),
                              ),
                            ),
                            onPanUpdate: (d) => setState(
                              () => _strokes.last.points.add(
                                _rel(d.localPosition, size),
                              ),
                            ),
                            child: CustomPaint(
                              size: size,
                              painter: _AnnotationPainter(
                                widget.image,
                                _strokes,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Row(
                children: [
                  for (final pen in Pen.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Semantics(
                        selected: pen == _pen,
                        button: true,
                        label: penLabels[pen],
                        child: InkResponse(
                          onTap: () => setState(() => _pen = pen),
                          radius: 24,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                width: 2,
                                color: pen == _pen ? _fg : Colors.transparent,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: pen.color.withValues(alpha: pen.opacity),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: l10n.feedbackUndoStroke,
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(() => _strokes.removeLast()),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF272421),
                      foregroundColor: _fg,
                      disabledForegroundColor: _fg.withValues(alpha: 0.35),
                      disabledBackgroundColor: const Color(0xFF1C1A18),
                      minimumSize: const Size(44, 44),
                    ),
                    icon: const Icon(Icons.undo, size: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnnotationPainter extends CustomPainter {
  _AnnotationPainter(this.image, this.strokes);

  final ui.Image image;
  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
    paintStrokes(canvas, size, strokes);
  }

  // Strokes are edited in place, so always repaint.
  @override
  bool shouldRepaint(_AnnotationPainter oldDelegate) => true;
}
