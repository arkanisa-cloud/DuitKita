import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Ikon garis tipis sesuai acuan FigCraft (simbol ⌂ ⇄ ▥ ✉ ⌕ dan kawan-kawan
/// digambar ulang sebagai stroke 1,8 berujung bulat, bukan ikon Material
/// yang tebal). Satu painter, tanpa dependency baru.
enum DuitIconKind {
  home,
  swap,
  chart,
  family,
  mail,
  lock,
  eye,
  eyeOff,
  search,
  chevronRight,
  chevronLeft,
  plus,
  arrowUp,
  arrowDown,
  grid,
  download,
  check,
  pencil,
  trash,
  calendar,
  wallet,
  receipt,
  cloudOff,
  close,
  tune,
}

class DuitIcon extends StatelessWidget {
  final DuitIconKind kind;
  final double size;
  final Color color;
  final double strokeWidth;

  const DuitIcon(
    this.kind, {
    super.key,
    this.size = 24,
    required this.color,
    this.strokeWidth = 1.8,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DuitIconPainter(kind, color, strokeWidth),
    );
  }
}

class _DuitIconPainter extends CustomPainter {
  final DuitIconKind kind;
  final Color color;
  final double strokeWidth;
  const _DuitIconPainter(this.kind, this.color, this.strokeWidth);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    Path p(List<List<double>> pts, {bool close = false}) {
      final path = Path()..moveTo(pts.first[0], pts.first[1]);
      for (final pt in pts.skip(1)) {
        path.lineTo(pt[0], pt[1]);
      }
      if (close) path.close();
      return path;
    }

    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    void circle(double cx, double cy, double r) =>
        canvas.drawCircle(Offset(cx, cy), r, paint);
    void rrect(double x, double y, double w, double h, double r) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint,
        );

    switch (kind) {
      case DuitIconKind.home:
        canvas.drawPath(
          p([
            [4, 11],
            [12, 4],
            [20, 11],
          ]),
          paint,
        );
        canvas.drawPath(
          p([
            [6.5, 9.5],
            [6.5, 20],
            [17.5, 20],
            [17.5, 9.5],
          ]),
          paint,
        );
      case DuitIconKind.swap:
        line(4, 8, 17, 8);
        canvas.drawPath(
          p([
            [14, 4.5],
            [17.5, 8],
            [14, 11.5],
          ]),
          paint,
        );
        line(20, 16, 7, 16);
        canvas.drawPath(
          p([
            [10, 12.5],
            [6.5, 16],
            [10, 19.5],
          ]),
          paint,
        );
      case DuitIconKind.chart:
        line(5, 4, 5, 20);
        line(5, 20, 20, 20);
        for (final (x, h) in [(9.0, 6.0), (13.0, 10.0), (17.0, 8.0)]) {
          line(x, 20, x, 20 - h);
        }
      case DuitIconKind.family:
        circle(8.5, 12, 5);
        circle(15.5, 12, 5);
      case DuitIconKind.mail:
        rrect(3.5, 6, 17, 12.5, 2.5);
        canvas.drawPath(
          p([
            [4.5, 7.5],
            [12, 13],
            [19.5, 7.5],
          ]),
          paint,
        );
      case DuitIconKind.lock:
        rrect(5.5, 10.5, 13, 9.5, 2.5);
        canvas.drawArc(
          Rect.fromLTWH(8, 4, 8, 9),
          math.pi,
          math.pi,
          false,
          paint,
        );
        canvas.drawCircle(const Offset(12, 15.2), 1.4, fill);
      case DuitIconKind.eye:
      case DuitIconKind.eyeOff:
        final eye = Path()
          ..moveTo(3, 12)
          ..quadraticBezierTo(12, 4.5, 21, 12)
          ..quadraticBezierTo(12, 19.5, 3, 12)
          ..close();
        canvas.drawPath(eye, paint);
        circle(12, 12, 3);
        if (kind == DuitIconKind.eyeOff) line(4.5, 19.5, 19.5, 4.5);
      case DuitIconKind.search:
        circle(10.5, 10.5, 6);
        line(15.2, 15.2, 20, 20);
      case DuitIconKind.chevronRight:
        canvas.drawPath(
          p([
            [9, 5],
            [16, 12],
            [9, 19],
          ]),
          paint,
        );
      case DuitIconKind.chevronLeft:
        canvas.drawPath(
          p([
            [15, 5],
            [8, 12],
            [15, 19],
          ]),
          paint,
        );
      case DuitIconKind.plus:
        line(12, 5, 12, 19);
        line(5, 12, 19, 12);
      case DuitIconKind.arrowUp:
        line(12, 19, 12, 5.5);
        canvas.drawPath(
          p([
            [6, 11],
            [12, 5],
            [18, 11],
          ]),
          paint,
        );
      case DuitIconKind.arrowDown:
        line(12, 5, 12, 18.5);
        canvas.drawPath(
          p([
            [6, 13],
            [12, 19],
            [18, 13],
          ]),
          paint,
        );
      case DuitIconKind.grid:
        for (final x in [4.5, 13.5]) {
          for (final y in [4.5, 13.5]) {
            rrect(x, y, 6, 6, 1.8);
          }
        }
      case DuitIconKind.download:
        line(12, 4, 12, 15);
        canvas.drawPath(
          p([
            [6.5, 10.5],
            [12, 16],
            [17.5, 10.5],
          ]),
          paint,
        );
        line(5, 20, 19, 20);
      case DuitIconKind.check:
        canvas.drawPath(
          p([
            [5, 12.5],
            [10, 17.5],
            [19, 6.5],
          ]),
          paint,
        );
      case DuitIconKind.pencil:
        canvas.drawPath(
          p([
            [4.5, 19.5],
            [5.5, 15],
            [16, 4.5],
            [19.5, 8],
            [9, 18.5],
          ], close: true),
          paint,
        );
        line(13.5, 7, 17, 10.5);
      case DuitIconKind.trash:
        line(4.5, 6.5, 19.5, 6.5);
        canvas.drawPath(
          p([
            [6.5, 6.5],
            [7.5, 20],
            [16.5, 20],
            [17.5, 6.5],
          ]),
          paint,
        );
        line(9.5, 6.5, 9.5, 4);
        line(14.5, 6.5, 14.5, 4);
        line(9.5, 4, 14.5, 4);
      case DuitIconKind.calendar:
        rrect(4, 5.5, 16, 15, 2.5);
        line(4, 10, 20, 10);
        line(8.5, 3.5, 8.5, 7.5);
        line(15.5, 3.5, 15.5, 7.5);
      case DuitIconKind.wallet:
        rrect(3.5, 6.5, 17, 12.5, 3);
        canvas.drawPath(
          p([
            [16, 12.5],
            [20.5, 12.5],
          ]),
          paint,
        );
        canvas.drawCircle(const Offset(16.8, 12.7), 1.2, fill);
      case DuitIconKind.receipt:
        canvas.drawPath(
          p([
            [6, 3.5],
            [18, 3.5],
            [18, 20.5],
            [15, 18.8],
            [12, 20.5],
            [9, 18.8],
            [6, 20.5],
          ], close: true),
          paint,
        );
        line(9, 8, 15, 8);
        line(9, 12, 15, 12);
      case DuitIconKind.cloudOff:
        canvas.drawArc(
          Rect.fromLTWH(4, 9, 11, 9),
          math.pi * 0.9,
          math.pi,
          false,
          paint,
        );
        canvas.drawArc(
          Rect.fromLTWH(10, 7, 10, 10),
          math.pi,
          math.pi * 0.9,
          false,
          paint,
        );
        line(6, 18, 18, 18);
        line(4.5, 20, 19.5, 4);
      case DuitIconKind.close:
        line(6, 6, 18, 18);
        line(18, 6, 6, 18);
      case DuitIconKind.tune:
        line(4, 8, 20, 8);
        circle(9, 8, 2.4);
        line(4, 16, 20, 16);
        circle(15, 16, 2.4);
    }
  }

  @override
  bool shouldRepaint(_DuitIconPainter old) =>
      old.kind != kind || old.color != color || old.strokeWidth != strokeWidth;
}
