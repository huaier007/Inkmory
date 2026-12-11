import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/main.dart';

void main() {
  testWidgets('shows completion when daily queue is empty', (tester) async {
    const channel = MethodChannel('inkmory/services');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => [],
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(const InkmoryApp());
    await tester.pumpAndSettle();
    expect(find.text('今日学习已完成'), findsOneWidget);
  });
}
