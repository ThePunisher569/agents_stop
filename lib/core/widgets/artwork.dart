import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// A common set of ink strokes for the journal mark, shop stamps and street scene.
class _Pen {
  _Pen(this.c);
  final Canvas c;
  Paint fill(Color color) => Paint()..color = color;
  Paint line(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = w;
  void box(
    double x,
    double y,
    double w,
    double h,
    Color color, {
    double r = 0,
    double edge = 0,
  }) {
    final shape = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      Radius.circular(r),
    );
    c.drawRRect(shape, fill(color));
    if (edge > 0) c.drawRRect(shape, line(ink, edge));
  }

  void dot(double x, double y, double r, Color color, {double edge = 0}) {
    c.drawCircle(Offset(x, y), r, fill(color));
    if (edge > 0) c.drawCircle(Offset(x, y), r, line(ink, edge));
  }

  void stroke(
    double x,
    double y,
    double u,
    double v, [
    Color color = ink,
    double w = 1.5,
  ]) => c.drawLine(Offset(x, y), Offset(u, v), line(color, w));
  void shape(Path path, Color color, [double edge = 0]) {
    c.drawPath(path, fill(color));
    if (edge > 0) c.drawPath(path, line(ink, edge));
  }

  void pin(double x, double y, double r, Color color, Color center) {
    shape(
      Path()
        ..moveTo(x - r, y)
        ..cubicTo(x - r, y - r * 1.36, x + r, y - r * 1.36, x + r, y)
        ..quadraticBezierTo(x + r, y + r * .65, x, y + r * 1.8)
        ..quadraticBezierTo(x - r, y + r * .65, x - r, y),
      color,
      r * .09,
    );
    dot(x, y, r * .39, center);
  }
}

class Mark extends CustomPainter {
  const Mark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    final p = _Pen(canvas);
    p.box(6, 4, 36, 41, ink, r: 7);
    p.box(6, 2, 36, 40, const Color(0xFFFF7044), r: 7, edge: 2.2);
    p.box(6, 34, 36, 9, paper, r: 4.5, edge: 2);
    p.stroke(13, 3, 13, 33, ink, 2);
    p.stroke(14, 38.5, 38, 38.5, muted, 1);
    p.pin(27.5, 15, 8.5, paper, ink);
    p.shape(
      Path()
        ..moveTo(30, 38)
        ..lineTo(30, 47)
        ..lineTo(33, 44)
        ..lineTo(36, 47)
        ..lineTo(36, 38),
      orange,
      1.4,
    );
  }

  @override
  bool shouldRepaint(Mark oldDelegate) => false;
}

const _tones = [
  (Color(0xFFFFE3BC), Color(0xFFEA623C), Color(0xFFFFB04F)),
  (Color(0xFFD9EBDA), Color(0xFF4D9978), Color(0xFF98CDB0)),
  (Color(0xFFDCE4FA), Color(0xFF6A80C6), Color(0xFFB7B4E7)),
  (Color(0xFFFDE0D5), Color(0xFFC25854), Color(0xFFF8A981)),
  (Color(0xFFEAEDCA), Color(0xFF74894A), Color(0xFFD6C069)),
  (Color(0xFFCEEAE8), Color(0xFF3F968F), Color(0xFF9ADBD2)),
  (Color(0xFFF7E2BC), Color(0xFFDC8D35), Color(0xFFFFC975)),
];

class ShopStamp extends StatelessWidget {
  const ShopStamp(this.id, {super.key, this.size = 76});
  final int id;
  final double size;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CustomPaint(size: Size.square(size), painter: StoreArt(id)),
    ),
  );
}

class StoreArt extends CustomPainter {
  const StoreArt(this.id);
  final int id;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 80, size.height / 80);
    final p = _Pen(canvas);
    final (bg, accent, trim) = _tones[(id - 1) % _tones.length];
    p.box(0, 0, 80, 80, bg);
    p.dot(56, 23, 15, const Color(0x99FFFFFF));
    p.box(12, 65, 60, 3, const Color(0x251A1D1A), r: 2);
    _store(p, accent, trim, id);
  }

  @override
  bool shouldRepaint(StoreArt oldDelegate) => oldDelegate.id != id;
}

void _store(_Pen p, Color accent, Color trim, int id) {
  const cream = Color(0xFFFFF5D9);
  const glass = Color(0xFF365955);
  const light = Color(0xFF94C9BE);
  p.box(15, 23, 50, 41, cream, r: 1, edge: 1.8);
  p.box(16, 32, 48, 7, trim);
  p.box(15, 16, 50, 9, trim, r: 2, edge: 1.8);
  if (id == 6) {
    p.box(33, 10, 14, 14, white, r: 3, edge: 1.5);
    p.stroke(40, 13, 40, 21, accent, 3);
    p.stroke(36, 17, 44, 17, accent, 3);
  } else if (id == 2 || id == 4) {
    p.shape(
      Path()
        ..moveTo(18, 19)
        ..lineTo(40, 9)
        ..lineTo(62, 19)
        ..close(),
      accent,
      1.6,
    );
    p.dot(40, 15, 2.2, cream);
  } else {
    p.box(25, 12, 30, 10, cream, r: 2, edge: 1.6);
    for (double x = 30; x < 52; x += 4) {
      p.stroke(x, 16, x, 18, ink, 2);
    }
  }
  final door = id.isOdd ? 47.0 : 20.0;
  final window = id.isOdd ? 20.0 : 37.0;
  p.box(door, 39, 13, 25, accent, edge: 1.55);
  p.box(door + 2.5, 42, 8, 12, glass, edge: 1);
  p.stroke(door + 4, 48, door + 8, 44, light, 1.4);
  p.dot(door + 3.5, 57, 1, ink);
  p.box(window, 39, 23, 17, glass, edge: 1.55);
  p.stroke(window + 11, 40, window + 11, 54, cream, 1.2);
  for (double i = 0; i < 5; i++) {
    p.box(
      window + 2 + i * 4,
      50 - (i % 3),
      3,
      5 + (i % 3),
      [trim, cream, accent][i.toInt() % 3],
      r: .6,
    );
  }
  p.stroke(window + 3, 46, window + 7, 42, light, 1.5);
  p.stroke(window + 14, 46, window + 18, 42, light, 1.5);
  p.box(window - 1, 55, 25, 3, trim, edge: 1.2);
  for (int i = 0; i < 7; i++) {
    final x = 12 + i * 8.0;
    final top = 16 + i * 48 / 7;
    final color = i.isEven ? accent : cream;
    p.shape(
      Path()
        ..moveTo(top, 23)
        ..lineTo(top + 48 / 7, 23)
        ..lineTo(x + 8, 32)
        ..cubicTo(x + 8, 38, x, 38, x, 32)
        ..close(),
      color,
      1.45,
    );
    p.stroke(x + .5, 31, x + 7.5, 31, ink, 1);
  }
  p.box(13, 63, 54, 3, trim, r: 1, edge: 1.5);
  p.stroke(7, 66, 73, 66, ink, 1.6);
  final x = id.isOdd ? 13.0 : 66.0;
  p.dot(x - 2, 55, 4, const Color(0xFF7DA76C), edge: 1.4);
  p.dot(x + 1.5, 52, 3.5, const Color(0xFF589B70), edge: 1.4);
  p.box(x - 4, 57, 8, 9, accent, r: 2, edge: 1.4);
  p.box(x - 5, 57, 10, 3, cream, r: .8, edge: 1.2);
}

class StreetArt extends CustomPainter {
  const StreetArt();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 470, size.height / 180);
    final p = _Pen(canvas);
    const mint = Color(0xFF7AA396);
    const gold = Color(0xFFFFBE68);
    const sky = Color(0xFFFFE4AF);
    const pine = Color(0xFF28534B);
    const leaf = Color(0xFF4D8169);
    const roof = Color(0xFFFF7446);
    for (int i = 0; i < 33; i++) {
      final a = i * math.pi * 2 / 33;
      final len = i.isEven ? 58 : 52;
      p.stroke(
        244 + math.cos(a) * 45,
        74 + math.sin(a) * 45,
        244 + math.cos(a) * len,
        74 + math.sin(a) * len,
        const Color(0xFFBD965C),
        1.2,
      );
    }
    p.dot(244, 74, 41, gold);
    for (final (x, y, w) in [
      (143.0, 68.0, 46.0),
      (361.0, 49.0, 53.0),
      (225.0, 88.0, 34.0),
    ]) {
      p.stroke(x, y, x + w, y, mint, 2);
      p.stroke(x + 12, y - 5, x + w - 11, y - 5, mint, 2);
    }
    for (final (x, y) in [(156.0, 41.0), (172.0, 28.0), (389.0, 22.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(5, -1, 8, 4)
          ..relativeQuadraticBezierTo(2, -5, 8, -6),
        p.line(sky, 1.6),
      );
    }
    p.shape(
      Path()
        ..moveTo(0, 180)
        ..quadraticBezierTo(70, 158, 135, 115)
        ..quadraticBezierTo(207, 72, 289, 117)
        ..quadraticBezierTo(391, 57, 470, 87)
        ..lineTo(470, 180),
      pine,
    );
    for (int i = 0; i < 10; i++) {
      final x = 119 + i * 27.0, y = 105 - (i * 13 % 39).toDouble();
      p.box(x, y, 24, 55, leaf, edge: 1.2);
      p.box(x + 3, y - 6, 11, 6, leaf, edge: 1.2);
      for (double u = 0; u < 3; u++) {
        for (double v = 0; v < 3; v++) {
          p.box(x + 4 + u * 6, y + 6 + v * 10, 3.5, 6, pine);
        }
      }
    }
    p.shape(
      Path()
        ..moveTo(0, 180)
        ..quadraticBezierTo(150, 82, 277, 121)
        ..quadraticBezierTo(410, 86, 470, 116)
        ..lineTo(470, 180),
      leaf,
    );
    for (final (x, y, s) in [
      (416.0, 134.0, 1.25),
      (248.0, 147.0, .82),
      (183.0, 132.0, .53),
      (457.0, 149.0, .85),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(s);
      p.dot(-10, -46, 14, mint, edge: 1.6);
      p.dot(8, -49, 15, mint, edge: 1.6);
      p.dot(0, -65, 15, mint, edge: 1.6);
      p.box(-10, -56, 22, 16, mint);
      p.stroke(0, 0, 0, -63, ink, 2);
      p.stroke(0, -35, -13, -50, ink, 1.6);
      p.stroke(0, -42, 12, -53, ink, 1.6);
      canvas.restore();
    }
    p.shape(
      Path()
        ..moveTo(0, 180)
        ..quadraticBezierTo(172, 125, 470, 130)
        ..lineTo(470, 180),
      pine,
    );
    p.shape(
      Path()
        ..moveTo(60, 180)
        ..quadraticBezierTo(135, 151, 300, 148)
        ..lineTo(390, 148)
        ..quadraticBezierTo(206, 157, 176, 182),
      sky,
      1.5,
    );
    canvas.save();
    canvas.translate(247, 10);
    canvas.scale(2.1);
    _store(p, roof, gold, 1);
    canvas.restore();
    p.stroke(251, 149, 410, 149, ink, 2);
    for (int i = 0; i < 9; i++) {
      p.dot(
        399 + i * 10.0,
        149 - (i % 3) * 4,
        11,
        (i % 2 == 1) ? leaf : mint,
        edge: 1.6,
      );
    }
    final route = Path()
      ..moveTo(12, 154)
      ..cubicTo(69, 130, 25, 86, 93, 101)
      ..cubicTo(144, 112, 65, 145, 149, 154)
      ..quadraticBezierTo(187, 157, 209, 134);
    final metric = route.computeMetrics().first;
    for (double offset = 0; offset < metric.length; offset += 10) {
      canvas.drawPath(metric.extractPath(offset, offset + 4.6), p.line(sky, 2));
    }
    p.dot(14, 153, 5, orange, edge: 1);
    p.dot(209, 133, 5, sky, edge: 1);
    p.pin(102, 60, 24, roof, sky);
  }

  @override
  bool shouldRepaint(StreetArt oldDelegate) => false;
}
