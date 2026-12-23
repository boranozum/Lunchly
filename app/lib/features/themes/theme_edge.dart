import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import 'theme_style.dart';

/// The decorated strip along the top of the theme card, or ([small]) of the
/// "Tema" option. Only decoration: it says nothing to screen readers.
class ThemeEdgeStrip extends StatelessWidget {
  const ThemeEdgeStrip({super.key, required this.style, this.small = false});

  final ThemeStyle style;
  final bool small;

  /// How tall the drawing is.
  static double heightOf(ThemeEdge edge, {required bool small}) =>
      edge.isWoven ? (small ? 10 : 16) : (small ? 16 : 34);

  /// Where the content below it starts, from the top of the card.
  static double contentTop(ThemeEdge edge, {required bool small}) =>
      switch (edge) {
        ThemeEdge.pizza => small ? 25 : 38,
        ThemeEdge.maki ||
        ThemeEdge.tablecloth ||
        ThemeEdge.leaves => small ? 24 : 36,
        ThemeEdge.burger || ThemeEdge.waves => small ? 22 : 34,
        ThemeEdge.bunting => small ? 24 : 34,
        _ => small ? 22 : 30,
      };

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, heightOf(style.edge, small: small)),
    painter: _EdgePainter(style.edge, style.of(context), small),
  );
}

/// The theme's dish, 104 × 84 or scaled down to [width].
class ThemeDish extends StatelessWidget {
  const ThemeDish({super.key, required this.style, this.width = 104});

  final ThemeStyle style;
  final double width;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    style.asset,
    width: width,
    height: width * 84 / 104,
    excludeFromSemantics: true,
  );
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.edge, this.palette, this.small);

  final ThemeEdge edge;
  final ThemePalette palette;
  final bool small;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final c = palette.edge;
    switch (edge) {
      case ThemeEdge.bunting:
        _bunting(canvas, size.width, c);
      case ThemeEdge.waves:
        _waves(canvas, size.width, c);
      case ThemeEdge.maki:
        _repeat(canvas, size.width, 50, small ? 0.5 : 1, (w) => _maki(w, c));
      case ThemeEdge.pizza:
        _repeat(canvas, size.width, 35, small ? 0.5 : 1, (w) => _pizza(w, c));
      case ThemeEdge.burger:
        _repeat(canvas, size.width, 70, small ? 0.5 : 1, (w) => _burger(w, c));
      case ThemeEdge.tablecloth:
        _repeat(canvas, size.width, 14, small ? 0.5 : 1, (w) => _cloth(w, c));
      case ThemeEdge.leaves:
        _repeat(canvas, size.width, 175, small ? 0.5 : 1, (w) => _leaves(w, c));
      default:
        final weave = _weaves[edge]!;
        canvas.drawRect(Offset.zero & size, Paint()..color = c[0]);
        _repeat(canvas, size.width, 28, small ? 10 / 16 : 1, (w) {
          String tile(String motif) =>
              [for (var x = -28; x < w; x += 28) _shift(motif, x)].join();
          return [
            _Layer(tile(weave.accents), c[3]),
            _Layer(tile(weave.large), c[1]),
            _Layer(tile(weave.small), c[2]),
          ];
        });
    }
  }

  /// Draws whole repeats of [period] design units across [width], stretching
  /// them a little so the pattern ends with the card.
  static void _repeat(
    Canvas canvas,
    double width,
    int period,
    double scale,
    List<_Layer> Function(int designWidth) layers,
  ) {
    final repeats = math.max(1, (width / scale / period).round());
    final designWidth = repeats * period;
    canvas
      ..save()
      ..scale(width / designWidth, scale);
    for (final layer in layers(designWidth)) {
      layer.draw(canvas);
    }
    canvas.restore();
  }

  /// Flags on a string that sags between pins.
  void _bunting(Canvas canvas, double w, List<Color> c) {
    final (span0, step0, depth, sag) = small
        ? (87.5, 350 / 27, 10.0, 2.0)
        : (175.0, 350 / 18, 17.0, 9.0);
    final span = w / math.max(1, (w / span0).round());
    final count = math.max(1, (w / step0).round());
    final step = w / count;
    double y(double x) => 2 + sag * math.sin(math.pi * ((x % span) / span));

    final flags = c.sublist(2);
    final paths = [for (final _ in flags) StringBuffer()];
    for (var i = 0; i < count; i++) {
      final a = i * step + 1.5, z = (i + 1) * step - 1.5, m = (a + z) / 2;
      paths[i % flags.length].write(
        'M${_f(a)} ${_f(y(a))}L${_f(z)} ${_f(y(z))}'
        'L${_f(m)} ${_f(y(m) + depth)}Z',
      );
    }
    for (final (i, color) in flags.indexed) {
      _Layer('${paths[i]}', color).draw(canvas);
      if (color == const Color(0xFFFFFFFF)) {
        _Layer('${paths[i]}', c[1], stroke: 1).draw(canvas);
      }
    }
    _Layer(_line(w, y), c[0], stroke: 1.5).draw(canvas);
  }

  /// Runs off the right side, so any width works without stretching.
  void _waves(Canvas canvas, double width, List<Color> c) {
    final scale = small ? 0.5 : 1.0;
    final w = ((width / scale) / 50).ceil() * 50;
    String wave(int y, int dy) => [
      for (var x = w; x > 0; x -= 50)
        'Q${x - 12.5} ${y + dy} ${x - 25} ${y}Q${x - 37.5} ${y - dy} ${x - 50} $y',
    ].join();
    canvas
      ..save()
      ..scale(scale);
    _Layer('M0 0H${w}V19${wave(19, -8)}V0Z', c[0]).draw(canvas);
    _Layer('M0 0H${w}V14${wave(14, 8)}V0Z', c[1]).draw(canvas);
    _Layer('M$w 14${wave(14, 8)}', c[2], stroke: 1.6).draw(canvas);
    _Layer(
      [
        for (var x = 28; x + 20 < width / scale; x += 70)
          'M$x 7q5 -5 11 -1l4 -3v8l-4 -3q-6 4 -11 -1Z',
      ].join(),
      c[2],
    ).draw(canvas);
    canvas.restore();
  }

  static List<_Layer> _maki(int w, List<Color> c) {
    final centres = [for (var x = 0; x <= w; x += 25) (x.toDouble(), 14.0)];
    final odd = [
      for (final (i, p) in centres.indexed)
        if (i.isOdd) p,
    ];
    final even = [
      for (final (i, p) in centres.indexed)
        if (i.isEven) p,
    ];
    return [
      _Layer(_dots(centres, 11), c[0]),
      _Layer(_dots(centres, 8.6), c[1]),
      _Layer(_dots(odd, 4.4), c[2]),
      _Layer(_dots(even, 4.4), c[3]),
      _Layer(_dots([for (final p in even) (p.$1 + 1, 13)], 1.7), c[1]),
    ];
  }

  static List<_Layer> _pizza(int w, List<Color> c) {
    final cheese = StringBuffer(), crust = StringBuffer();
    final basil = StringBuffer(), pepperoni = <(double, double)>[];
    for (var x = 0; x < w; x += 35) {
      cheese.write('M${x + 2} 5h31L${x + 19.5} 28q-2 2.5 -4 0Z');
      crust.write('M${x + 1} 0h33v5q0 4 -4 4H${x + 5}q-4 0 -4 -4Z');
      pepperoni.addAll([(x + 11.5, 13.5), (x + 22.5, 14.5), (x + 17, 21.5)]);
      basil.write('M${x + 15} 11q3 -3 6 0q-3 3 -6 0Z');
    }
    return [
      _Layer('$cheese', c[0]),
      _Layer('$crust', c[1]),
      _Layer(_dots(pepperoni, 2.7), c[2]),
      _Layer('$basil', c[3]),
    ];
  }

  static List<_Layer> _burger(int w, List<Color> c) => [
    _Layer('M0 8h${w}v14H0Z', c[0]),
    _Layer(
      [for (var x = 3; x < w; x += 35) 'M$x 11h28L${x + 14} 20Z'].join(),
      c[1],
    ),
    _Layer(
      'M0 7h${w}v4${[for (var x = 0; x < w; x += 10) 'q-5 7 -10 0'].join()}Z',
      c[2],
    ),
    _Layer('M0 0h${w}v8H0Z', c[3]),
    _Layer(
      [for (var x = 7; x < w; x += 14) 'M$x ${(x ~/ 14).isOdd ? 3 : 5}h3.5']
          .join(),
      c[4],
      stroke: 1.8,
    ),
  ];

  static List<_Layer> _cloth(int w, List<Color> c) {
    final check = c[1].withValues(alpha: 0.5);
    return [
      _Layer('M0 0h${w}v21H0Z', c[0]),
      _Layer([for (var x = 0; x < w; x += 14) 'M$x 0h7v21h-7Z'].join(), check),
      _Layer('M0 0h${w}v7H0ZM0 14h${w}v7H0Z', check),
      _Layer(
        'M0 21h$w${[for (var x = 0; x < w; x += 7) 'q-3.5 6 -7 0'].join()}Z',
        c[1],
      ),
    ];
  }

  static List<_Layer> _leaves(int w, List<Color> c) {
    double y(double x) => 4 + 7 * math.sin(math.pi * ((x % 175) / 175));
    final leaves = [StringBuffer(), StringBuffer(), StringBuffer()];
    final blossoms = <(double, double)>[];
    var n = 0;
    for (var i = 0; i < w ~/ 12.5; i++) {
      final x = i * 12.5 + 6, top = y(x);
      for (final angle in i % 3 == 0 ? const [90] : const [62, 118]) {
        final r = angle * math.pi / 180;
        final ux = math.cos(r), uy = math.sin(r);
        // A 14 long leaf, curved out to each side.
        final mx = x + ux * 6.3, my = top + uy * 6.3;
        final px = -uy * 6.72, py = ux * 6.72;
        final tip = '${_f(x + ux * 14)} ${_f(top + uy * 14)}';
        leaves[n % 3].write(
          'M${_f(x)} ${_f(top)}'
          'Q${_f(mx + px)} ${_f(my + py)} $tip'
          'Q${_f(mx - px)} ${_f(my - py)} ${_f(x)} ${_f(top)}Z',
        );
        n++;
      }
      if (i % 3 == 1) blossoms.add((x + 6, y(x + 6) + 3));
    }
    return [
      for (final (i, leaf) in leaves.indexed) _Layer('$leaf', c[i]),
      _Layer(_dots(blossoms, 2.3), c[3]),
      _Layer(_line(w.toDouble(), y), c[4], stroke: 1.5),
    ];
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      edge != old.edge || palette != old.palette || small != old.small;
}

/// One colour of an edge: filled, or a line of width [stroke].
class _Layer {
  const _Layer(this.data, this.color, {this.stroke});

  /// SVG path data.
  final String data;
  final Color color;
  final double? stroke;

  void draw(Canvas canvas) {
    final path = Path();
    writeSvgPathDataToPath(data, _PathSink(path));
    final width = stroke;
    canvas.drawPath(
      path,
      width == null
          ? (Paint()..color = color)
          : (Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = width
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round),
    );
  }
}

class _PathSink extends PathProxy {
  _PathSink(this.path);

  final Path path;

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}

String _f(double v) => v.toStringAsFixed(2);

String _dots(List<(double, double)> centres, double r) => [
  for (final (x, y) in centres)
    'M${_f(x - r)} ${_f(y)}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0Z',
].join();

/// The string flags and leaves hang from.
String _line(double w, double Function(double x) y) => [
  for (var x = 0.0; x < w; x += 5) '${x == 0 ? 'M' : 'L'}${_f(x)} ${_f(y(x))}',
  // Pinned at the right edge, as at the left.
  'L${_f(w)} ${_f(y(0))}',
].join();

/// Moves each `M x y` of a motif drawn with relative commands.
String _shift(String motif, int dx) => motif.replaceAllMapped(
  RegExp(r'M(-?[\d.]+) '),
  (m) => 'M${double.parse(m[1]!) + dx} ',
);

/// One 28 × 16 repeat of a woven band.
class _Weave {
  const _Weave({
    required this.large,
    required this.small,
    required this.accents,
  });

  final String large, small, accents;
}

const _diamond =
    'M12 1h4v2h3v2h3v2h3v2h-3v2h-3v2h-3v2h-4v-2h-3v-2h-3v-2h-3v-2h3v-2h3v-2h3Z';
const _triangles = 'M24 0h8l-4 5ZM24 16h8l-4 -5Z';

const _weaves = {
  ThemeEdge.lozenge: _Weave(
    large: _diamond,
    small: 'M14 4.5l5 3.5l-5 3.5l-5 -3.5Z',
    accents: _triangles,
  ),
  ThemeEdge.stepped: _Weave(
    large: _diamond,
    small: 'M13 5h2v2h3v2h-3v2h-2v-2h-3v-2h3Z',
    accents: _triangles,
  ),
  ThemeEdge.zigzag: _Weave(
    large:
        'M0 11h2v4h-2ZM2 9.5h2v4h-2ZM4 8h2v4h-2ZM6 6.5h2v4h-2ZM8 5h2v4h-2Z'
        'M10 3.5h2v4h-2ZM12 2h2v4h-2ZM14 2h2v4h-2ZM16 3.5h2v4h-2ZM18 5h2v4h-2Z'
        'M20 6.5h2v4h-2ZM22 8h2v4h-2ZM24 9.5h2v4h-2ZM26 11h2v4h-2Z',
    small: 'M14 10l4 3l-4 3l-4 -3Z',
    accents: 'M28 1l4 3l-4 3l-4 -3Z',
  ),
  ThemeEdge.hourglass: _Weave(
    large:
        'M6 1h16v2h-2v2h-2v2h-2v2h2v2h2v2h2v2h-16v-2h2v-2h2v-2h2v-2h-2v-2h-2'
        'v-2h-2Z',
    small: 'M28 4.5l3.5 3.5l-3.5 3.5l-3.5 -3.5Z',
    accents: 'M26 0h4v2h-4ZM26 14h4v2h-4Z',
  ),
  ThemeEdge.comb: _Weave(
    large:
        'M4 7h20v2h-20ZM4 2h2v12h-2ZM8.5 2h2v12h-2ZM13 2h2v12h-2Z'
        'M17.5 2h2v12h-2ZM22 2h2v12h-2Z',
    small: 'M28 5l4 3l-4 3l-4 -3Z',
    accents: 'M0 0h28v1h-28ZM0 15h28v1h-28Z',
  ),
  ThemeEdge.eyes: _Weave(
    large:
        'M6 2h2v2h2v2h2v4h-2v2h-2v2h-2v-2h-2v-2h-2v-4h2v-2h2Z'
        'M20 2h2v2h2v2h2v4h-2v2h-2v2h-2v-2h-2v-2h-2v-4h2v-2h2Z',
    small: 'M7 5l2 3l-2 3l-2 -3ZM21 5l2 3l-2 3l-2 -3Z',
    accents: 'M11 0h6l-3 4ZM11 16h6l-3 -4ZM25 0h6l-3 4ZM25 16h6l-3 -4Z',
  ),
};
