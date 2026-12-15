// ignore_for_file: deprecated_member_use
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/inline_ink.dart';

class InkService extends NativeService {
  int calls = 0;
  int submittedPoints = 0;
  @override
  Future<T?> call<T>(String method, [Json? args]) async {
    if (method == 'recognizePoints') {
      calls++;
      submittedPoints =
          (args!['strokes'] as List).fold(0, (n, s) => n + (s as List).length);
      return ['hello'] as T;
    }
    return null;
  }
}

void main() {
  testWidgets('stylus pause recognizes inline after three seconds',
      (tester) async {
    final native = InkService(), controller = TextEditingController();
    final store = StudyStore(service: native);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 400,
                child: InlineInk(
                    store: store, controller: controller, onChanged: () {})))));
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
    await pen.up();
    await tester.pump();
    expect(tester.getRect(baseline), initial);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(native.calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(native.calls, 1);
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
