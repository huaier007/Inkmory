// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/journal_theme.dart';

enum JournalSymbol { book, calendar, person, brand }

class JournalIcon extends StatelessWidget {
  final JournalSymbol symbol;
  final double size;
  final bool selected;
  final String? label;
  const JournalIcon(this.symbol,
      {super.key, this.size = 28, this.selected = false, this.label});
  @override
  Widget build(BuildContext context) => Semantics(
      label: label,
      excludeSemantics: label == null,
      child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
              painter: JournalIconPainter(
                  symbol,
                  symbol == JournalSymbol.brand
                      ? JournalColors.ink
                      : Theme.of(context).colorScheme.onSurface,
                  selected))));
}

class JournalIconPainter extends CustomPainter {
  final JournalSymbol symbol;
  final Color ink;
  final bool selected;
  const JournalIconPainter(this.symbol, this.ink, this.selected);
  void stroke(Canvas c, Path path, int seed, {double width = 2.3}) {
    c.drawPath(
        path,
        Paint()
          ..color = ink.withValues(alpha: .88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * .72
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    final random = math.Random(seed);
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += .13) {
        final point = metric.getTangentForOffset(d)!.position;
        if (random.nextDouble() > .13)
          c.drawCircle(
              point +
                  Offset((random.nextDouble() - .5) * width,
                      (random.nextDouble() - .5) * width),
              width * (.025 + random.nextDouble() * .09),
              Paint()
                ..color =
                    (random.nextDouble() > .24 ? ink : JournalColors.paper)
                        .withValues(alpha: .45 + random.nextDouble() * .4));
      }
    }
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 48, size.height / 48);
    if (symbol == JournalSymbol.brand) {
      c.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(0, 0, 48, 48), const Radius.circular(12)),
          Paint()..color = JournalColors.paper);
    }
    if (selected || symbol == JournalSymbol.brand)
      c.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(7, 12, 32, 25), const Radius.circular(6)),
          Paint()
            ..color = JournalColors.mint
                .withValues(alpha: ink.computeLuminance() > .5 ? .16 : .65));
    switch (symbol) {
      case JournalSymbol.book:
      case JournalSymbol.brand:
        stroke(
            c,
            Path()
              ..moveTo(24, 15)
              ..cubicTo(19, 11, 12, 10, 7, 12)
              ..lineTo(7, 35)
              ..cubicTo(13, 33, 19, 34, 24, 38)
              ..cubicTo(29, 34, 35, 33, 41, 35)
              ..lineTo(41, 12)
              ..cubicTo(35, 10, 29, 11, 24, 15)
              ..lineTo(24, 38),
            11);
        stroke(
            c,
            Path()
              ..moveTo(12, 19)
              ..quadraticBezierTo(17, 18, 20, 21)
              ..moveTo(12, 25)
              ..lineTo(19, 26)
              ..moveTo(29, 20)
              ..lineTo(35, 18),
            12,
            width: 1.5);
        if (symbol == JournalSymbol.brand) {
          c.drawPath(
              Path()
                ..moveTo(27, 28)
                ..lineTo(35, 7)
                ..lineTo(41, 10)
                ..lineTo(32, 31)
                ..lineTo(26, 35)
                ..close(),
              Paint()..color = JournalColors.sun);
          stroke(
              c,
              Path()
                ..moveTo(27, 28)
                ..lineTo(35, 7)
                ..lineTo(41, 10)
                ..lineTo(32, 31)
                ..lineTo(26, 35)
                ..close(),
              17,
              width: 1.7);
        }
      case JournalSymbol.calendar:
        stroke(
            c,
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  const Rect.fromLTWH(8, 11, 32, 29), const Radius.circular(5)))
              ..moveTo(8, 20)
              ..lineTo(40, 20)
              ..moveTo(16, 7)
              ..lineTo(16, 15)
              ..moveTo(31, 7)
              ..lineTo(31, 15),
            21);
        stroke(
            c,
            Path()
              ..moveTo(17, 29)
              ..lineTo(22, 34)
              ..lineTo(32, 25),
            22);
      case JournalSymbol.person:
        stroke(
            c,
            Path()
              ..addOval(const Rect.fromLTWH(17, 7, 14, 15))
              ..moveTo(10, 40)
              ..cubicTo(9, 19, 39, 19, 38, 40)
              ..close(),
            31);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant JournalIconPainter old) =>
      old.symbol != symbol || old.ink != ink || old.selected != selected;
}
