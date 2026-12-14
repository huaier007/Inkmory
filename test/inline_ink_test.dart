// ignore_for_file: deprecated_member_use
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/inline_ink.dart';

class InkService extends NativeService {
  int calls = 0;
  @override
  Future<T?> call<T>(String method, [Json? args]) async {
    if (method == 'recognizePoints') {
      calls++;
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
    final area = find.byType(CustomPaint).last;
    final origin = tester.getTopLeft(area) + const Offset(20, 20);
    final pen =
        await tester.startGesture(origin, kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(30, 12));
    await pen.up();
    await tester.pump(const Duration(milliseconds: 2999));
    expect(native.calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(native.calls, 1);
    expect(controller.text, 'hello');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
