// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'core.dart';

/// Stylus events stay in the table cell; fingers remain available for scrolling.
class InlineInk extends StatefulWidget {
  final StudyStore store;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool enabled;
  const InlineInk(
      {super.key,
      required this.store,
      required this.controller,
      required this.onChanged,
      this.enabled = true});
  @override
  State<InlineInk> createState() => _InlineInkState();
}

class _InlineInkState extends State<InlineInk> {
  final List<List<Offset>> strokes = [];
  final List<List<Map<String, num>>> points = [];
  Timer? timer;
  int revision = 0;
  int? pointer;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    timer?.cancel();
    revision++;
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
      setState(() {
        strokes.clear();
        points.clear();
        error = null;
      });
    } catch (e) {
      if (mounted && version == revision)
        setState(() => error =
            widget.store.tr('识别失败，点击重试', 'Recognition failed. Tap to retry'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void add(PointerEvent e) {
    strokes.last.add(e.localPosition);
    points.last.add({
      'x': e.localPosition.dx,
      'y': e.localPosition.dy,
      't': e.timeStamp.inMilliseconds
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
      height: 82,
      child: Column(children: [
        Expanded(
            child: RawGestureDetector(
                gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                      () => EagerGestureRecognizer(supportedDevices: {
                            PointerDeviceKind.stylus,
                            PointerDeviceKind.invertedStylus
                          }),
                      (_) {})
            },
                child: Listener(
                    onPointerDown: (e) {
                      if (!widget.enabled ||
                          pointer != null ||
                          (e.kind != PointerDeviceKind.stylus &&
                              e.kind != PointerDeviceKind.invertedStylus))
                        return;
                      timer?.cancel();
                      revision++;
                      pointer = e.pointer;
                      setState(() {
                        if (points.isEmpty) widget.controller.clear();
                        error = null;
                        strokes.add([]);
                        points.add([]);
                        add(e);
                      });
                    },
                    onPointerMove: (e) {
                      if (e.pointer == pointer) setState(() => add(e));
                    },
                    onPointerUp: (e) {
                      if (e.pointer != pointer) return;
                      add(e);
                      pointer = null;
                      timer = Timer(const Duration(seconds: 3), recognize);
                    },
                    onPointerCancel: (e) {
                      if (e.pointer != pointer) return;
                      pointer = null;
                      strokes.removeLast();
                      points.removeLast();
                      setState(() {});
                      if (points.isNotEmpty)
                        timer = Timer(const Duration(seconds: 3), recognize);
                    },
                    child: CustomPaint(
                        painter: _InkPainter(
                            strokes, Theme.of(context).colorScheme.onSurface),
                        child: Container(
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                                border: Border(
                                    bottom: BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant))),
                            child: points.isEmpty
                                ? Text(
                                    widget.controller.text.isEmpty
                                        ? widget.store.tr('在横线上手写，停笔3秒识别',
                                            'Write here; pause 3s to recognize')
                                        : widget.controller.text,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontSize: 13))
                                : null))))),
        if (busy)
          Text(widget.store.tr('识别中…', 'Recognizing…'),
              style: const TextStyle(fontSize: 10)),
        if (error != null)
          GestureDetector(
              onTap: busy ? null : recognize,
              child: Text(error!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 10))),
        if (points.isNotEmpty || widget.controller.text.isNotEmpty)
          Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                  onTap: () {
                    timer?.cancel();
                    revision++;
                    pointer = null;
                    setState(() {
                      strokes.clear();
                      points.clear();
                      widget.controller.clear();
                      error = null;
                    });
                    widget.onChanged();
                  },
                  child: Text(widget.store.tr('重写', 'Rewrite'),
                      style: const TextStyle(fontSize: 11))))
      ]));
}

class _InkPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Color color;
  _InkPainter(this.strokes, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final s in strokes) {
      if (s.length == 1) canvas.drawCircle(s.first, 1, p);
      for (int i = 1; i < s.length; i++) canvas.drawLine(s[i - 1], s[i], p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
