// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Stable pigment and edge variation; no build-time randomness or layout jitter.
final Map<Object, ui.Picture> _borderPictures = {};
void paintCrayonBorder(Canvas canvas, Path path, BorderSide side,
    {Object? cacheKey}) {
  if (cacheKey == null) {
    _drawCrayonBorder(canvas, path, side);
    return;
  }
  var picture = _borderPictures.remove(cacheKey);
  if (picture == null) {
    final recorder = ui.PictureRecorder();
    _drawCrayonBorder(Canvas(recorder), path, side);
    picture = recorder.endRecording();
  }
  _borderPictures[cacheKey] = picture;
  if (_borderPictures.length > 32) {
    _borderPictures.remove(_borderPictures.keys.first)!.dispose();
  }
  canvas.drawPicture(picture);
}

void _drawCrayonBorder(Canvas canvas, Path path, BorderSide side) {
  if (side.style == BorderStyle.none || side.width == 0) return;
  final random = math.Random(731);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = side.width * .72
    ..color = side.color.withValues(alpha: side.color.a * .86);
  for (final metric in path.computeMetrics()) {
    final line = Path();
    bool first = true;
    for (double d = 0; d <= metric.length; d += 1.8) {
      final tangent = metric.getTangentForOffset(d.clamp(0, metric.length));
      if (tangent == null) continue;
      final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
      final point = tangent.position + normal * (math.sin(d * .45) * .24);
      if (first) {
        line.moveTo(point.dx, point.dy);
        first = false;
      } else {
        line.lineTo(point.dx, point.dy);
      }
    }
    line.close();
    canvas.drawPath(line, paint);
    for (double d = 0; d < metric.length; d += .65) {
      final t = metric.getTangentForOffset(d)!;
      final normal = Offset(-t.vector.dy, t.vector.dx);
      final point =
          t.position + normal * ((random.nextDouble() - .5) * side.width * 1.2);
      canvas.drawCircle(
          point,
          side.width * (.035 + random.nextDouble() * .1),
          Paint()
            ..color = side.color.withValues(
                alpha: side.color.a * (.25 + random.nextDouble() * .55)));
    }
  }
}

class CrayonBorder extends OutlinedBorder {
  final BorderRadius radius;
  const CrayonBorder(
      {super.side = BorderSide.none,
      this.radius = const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(17),
          bottomRight: Radius.circular(22))});
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
  @override
  CrayonBorder copyWith({BorderSide? side}) =>
      CrayonBorder(side: side ?? this.side, radius: radius);
  @override
  ShapeBorder scale(double t) =>
      CrayonBorder(side: side.scale(t), radius: radius * t);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(radius.toRRect(rect));
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(radius.toRRect(rect).deflate(side.width));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      paintCrayonBorder(canvas,
          Path()..addRRect(radius.toRRect(rect).deflate(side.width / 2)), side,
          cacheKey: ('shape', radius, rect, side));
}

class CrayonInputBorder extends OutlineInputBorder {
  const CrayonInputBorder(
      {super.borderSide = const BorderSide(),
      super.borderRadius = const BorderRadius.all(Radius.circular(16)),
      super.gapPadding = 4});
  @override
  CrayonInputBorder copyWith(
          {BorderSide? borderSide,
          BorderRadius? borderRadius,
          double? gapPadding}) =>
      CrayonInputBorder(
          borderSide: borderSide ?? this.borderSide,
          borderRadius: borderRadius ?? this.borderRadius,
          gapPadding: gapPadding ?? this.gapPadding);
  @override
  CrayonInputBorder scale(double t) => CrayonInputBorder(
      borderSide: borderSide.scale(t),
      borderRadius: borderRadius * t,
      gapPadding: gapPadding * t);
  @override
  void paint(Canvas canvas, Rect rect,
      {double? gapStart,
      double gapExtent = 0,
      double gapPercentage = 0,
      TextDirection? textDirection}) {
    canvas.save();
    if (gapStart != null && gapExtent > 0 && gapPercentage > 0) {
      final extent = (gapExtent + gapPadding * 2) * gapPercentage;
      final left = textDirection == TextDirection.rtl
          ? rect.right - gapStart - extent
          : rect.left + gapStart - gapPadding;
      final clip = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(8))
        ..addRect(
            Rect.fromLTWH(left, rect.top - 5, extent, borderSide.width + 10));
      canvas.clipPath(clip);
    }
    paintCrayonBorder(
        canvas,
        Path()
          ..addRRect(borderRadius.toRRect(rect).deflate(borderSide.width / 2)),
        borderSide,
        cacheKey: ('input', borderRadius, rect, borderSide));
    canvas.restore();
  }
}
