// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'core.dart';

/// Stylus events stay in the table cell; fingers remain available for scrolling.
class InlineInk extends StatefulWidget {
  static double rowHeight(BuildContext context) =>
      72 + (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(0, 40);
  final StudyStore store;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool enabled;
  final VoidCallback? onRecognized;
  final Listenable? practiceRound;
  const InlineInk(
      {super.key,
      required this.store,
      required this.controller,
      required this.onChanged,
      this.onRecognized,
      this.practiceRound,
      this.enabled = true});
  @override
  State<InlineInk> createState() => _InlineInkState();
}

class _InkRepaint extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class _InlineInkState extends State<InlineInk> {
  final List<List<Offset>> strokes = [];
  final List<Path> paths = [];
  final inkRepaint = _InkRepaint();
  final List<List<Map<String, num>>> points = [];
  Timer? timer;
  int revision = 0;
  int? pointer;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    widget.practiceRound?.addListener(resetInk);
  }

  @override
  void didUpdateWidget(InlineInk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.practiceRound != widget.practiceRound) {
      oldWidget.practiceRound?.removeListener(resetInk);
      widget.practiceRound?.addListener(resetInk);
    }
  }

  void resetInk() {
    timer?.cancel();
    revision++;
    pointer = null;
    setState(() {
      strokes.clear();
      paths.clear();
      points.clear();
      widget.controller.clear();
      busy = false;
      error = null;
    });
    inkRepaint.refresh();
  }

  @override
  void dispose() {
    widget.practiceRound?.removeListener(resetInk);
    timer?.cancel();
    revision++;
    inkRepaint.dispose();
    super.dispose();
  }

  Future<void> recognize() async {
    final version = revision;
    setState(() => busy = true);
    try {
      final result = await widget.store.service.call<List>('recognizePoints', {
        'strokes': points
            .map((s) => s.map((p) => Map<String, num>.from(p)).toList())
            .toList()
      });
      if (!mounted || version != revision) return;
      if (result == null || result.isEmpty) {
        setState(() => error = widget.store.tr('未识别，请重试', 'No result. Retry'));
        return;
      }
      widget.controller.text = result.first.toString().trim();
      widget.onChanged();
      widget.onRecognized?.call();
      setState(() {
        strokes.clear();
        paths.clear();
        inkRepaint.refresh();
        points.clear();
        error = null;
      });
    } catch (e) {
      if (mounted && version == revision)
        setState(() => error =
            widget.store.tr('识别失败，点击重试', 'Recognition failed. Tap to retry'));
    } finally {
      if (mounted && version == revision) setState(() => busy = false);
    }
  }

  void add(PointerEvent e) {
    // A captured stylus keeps sending moves even after crossing a row divider.
    final position = Offset(e.localPosition.dx,
        e.localPosition.dy.clamp(0.0, context.size!.height));
    if (strokes.last.isNotEmpty) {
      final previous = strokes.last.last;
      final middle = (previous + position) / 2;
      paths.last
          .quadraticBezierTo(previous.dx, previous.dy, middle.dx, middle.dy);
    }
    strokes.last.add(position);
    points.last.add({
      'x': e.localPosition.dx,
      'y': position.dy,
      't': e.timeStamp.inMilliseconds
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
      height: InlineInk.rowHeight(context),
      child: Stack(children: [
        Positioned.fill(
            right: 56,
            child: RawGestureDetector(
                gestures: {
                  EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                          EagerGestureRecognizer>(
                      () => EagerGestureRecognizer(supportedDevices: {
                            PointerDeviceKind.stylus,
                            PointerDeviceKind.invertedStylus
                          }),
                      (_) {})
                },
                child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (!widget.enabled ||
                          pointer != null ||
                          (e.kind != PointerDeviceKind.stylus &&
                              e.kind != PointerDeviceKind.invertedStylus))
                        return;
                      timer?.cancel();
                      revision++;
                      busy = false;
                      pointer = e.pointer;
                      setState(() {
                        if (points.isEmpty) widget.controller.clear();
                        error = null;
                        strokes.add([]);
                        paths.add(Path()
                          ..moveTo(e.localPosition.dx, e.localPosition.dy));
                        points.add([]);
                        add(e);
                      });
                      inkRepaint.refresh();
                    },
                    onPointerMove: (e) {
                      if (e.pointer == pointer) {
                        add(e);
                        inkRepaint.refresh();
                      }
                    },
                    onPointerUp: (e) {
                      if (e.pointer != pointer) return;
                      add(e);
                      paths.last.lineTo(e.localPosition.dx, e.localPosition.dy);
                      inkRepaint.refresh();
                      pointer = null;
                      timer = Timer(const Duration(seconds: 2), recognize);
                    },
                    onPointerCancel: (e) {
                      if (e.pointer != pointer) return;
                      pointer = null;
                      strokes.removeLast();
                      paths.removeLast();
                      inkRepaint.refresh();
                      points.removeLast();
                      setState(() {});
                      if (points.isNotEmpty)
                        timer = Timer(const Duration(seconds: 2), recognize);
                    },
                    child: RepaintBoundary(
                        child: CustomPaint(
                            key: const ValueKey('ink-paint'),
                            painter: _InkPainter(paths, strokes, inkRepaint,
                                Theme.of(context).colorScheme.onSurface),
                            child: Column(children: [
                              Expanded(
                                  child: Container(
                                      key: const ValueKey('ink-baseline'),
                                      alignment: Alignment.bottomLeft,
                                      padding: const EdgeInsets.only(bottom: 4),
                                      decoration: BoxDecoration(
                                          border: Border(
                                              bottom: BorderSide(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .outlineVariant))),
                                      child: points.isEmpty
                                          ? Text(
                                              widget.controller.text.isEmpty
                                                  ? ''
                                                  : widget.controller.text,
                                              style: TextStyle(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                  fontSize: 13))
                                          : null)),
                              SizedBox(
                                  height: 20 +
                                      (MediaQuery.textScalerOf(context)
                                                  .scale(11) -
                                              11)
                                          .clamp(0, 40),
                                  child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: busy
                                          ? Text(
                                              widget.store.tr(
                                                  '识别中…', 'Recognizing…'),
                                              style:
                                                  const TextStyle(fontSize: 10))
                                          : error != null
                                              ? GestureDetector(
                                                  onTap: recognize,
                                                  child: Text(error!,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .error,
                                                          fontSize: 10)))
                                              : const SizedBox()))
                            ])))))),
        Positioned(
            right: 0,
            bottom: 4,
            width: 52,
            height: 44,
            child: TextButton(
                onPressed: points.isEmpty && widget.controller.text.isEmpty
                    ? null
                    : () {
                        resetInk();
                        widget.onChanged();
                      },
                child: Text(widget.store.tr('重写', 'Rewrite'),
                    style: const TextStyle(fontSize: 11))))
      ]));
}

class _InkPainter extends CustomPainter {
  final List<Path> paths;
  final List<List<Offset>> strokes;
  final Color color;
  _InkPainter(this.paths, this.strokes, Listenable repaint, this.color)
      : super(repaint: repaint);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < paths.length; i++) {
      if (strokes[i].length == 1) {
        canvas.drawCircle(strokes[i].first, 1, Paint()..color = color);
      } else {
        canvas.drawPath(paths[i], p);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.paths != paths;
}
