// ignore_for_file: deprecated_member_use
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/inline_ink.dart';

class InkService extends NativeService {
  int calls = 0;
  int submittedPoints = 0;
  List<double> starts = [];
  @override
  Future<T?> call<T>(String method, [Json? args]) async {
    if (method == 'recognizePoints') {
      calls++;
      submittedPoints =
          (args!['strokes'] as List).fold(0, (n, s) => n + (s as List).length);
      starts = [
        for (final stroke in args['strokes']) stroke.first['y'] as double
      ];
      return ['hello'] as T;
    }
    return null;
  }
}

void main() {
  testWidgets('stylus pause recognizes inline after two seconds',
      (tester) async {
    final native = InkService(), controller = TextEditingController();
    final store = StudyStore(service: native);
    int graded = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 400,
                child: InlineInk(
                    store: store,
                    controller: controller,
                    onChanged: () {},
                    onRecognized: () => graded++)))));
    final baseline = find.byKey(const ValueKey('ink-baseline'));
    final initial = tester.getRect(baseline);
    final origin = tester.getTopLeft(baseline) + const Offset(20, 20);
    final pen =
        await tester.startGesture(origin, kind: PointerDeviceKind.stylus);
    await tester.pump();
    final drawing = find.byKey(const ValueKey('ink-paint'));
    final initialPaint = tester.widget<CustomPaint>(drawing);
    for (int i = 0; i < 40; i++) {
      await pen.moveBy(Offset(.75, i.isEven ? .2 : -.2));
      await tester.pump(const Duration(milliseconds: 8));
      expect(
          identical(tester.widget<CustomPaint>(drawing), initialPaint), isTrue,
          reason:
              'Pen moves must repaint ink without rebuilding the writing widget');
    }
    final area = tester.getRect(drawing);
    expect(area.bottom - initial.bottom, greaterThanOrEqualTo(20));
    await pen.moveTo(Offset(origin.dx + 30, initial.bottom + 14));
    await pen.up();
    final tail = await tester.startGesture(
        Offset(origin.dx + 30, area.bottom - 2),
        kind: PointerDeviceKind.stylus);
    await tail.moveBy(const Offset(-6, -4));
    await tail.up();
    await tester.pump();
    expect(tester.getRect(baseline), initial);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(native.calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(native.calls, 1);
    expect(native.starts, [20.0, area.height - 2]);
    expect(graded, 1);
    expect(native.submittedPoints, greaterThanOrEqualTo(42));
    expect(controller.text, 'hello');
    expect(tester.getRect(baseline), initial);
    expect(tester.getTopLeft(find.text('重写')).dx, greaterThan(initial.right));
    await tester.tap(find.text('重写'));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(tester.getRect(baseline), initial);
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
