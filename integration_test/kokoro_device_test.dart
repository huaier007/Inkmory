import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:inkmory/core.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Kokoro US and UK synthesize and finish native playback',
      (tester) async {
    final service = NativeService();
    for (final accent in ['en-US', 'en-GB']) {
      await tester.runAsync(() =>
          service.speak('water', accent).timeout(const Duration(minutes: 3)));
    }
    final paths = await tester.runAsync(() =>
        NativeService.channel.invokeMapMethod<String, dynamic>('speechPaths'));
    final files = await Directory(paths!['cache'] as String)
        .list()
        .where((f) => f.path.endsWith('.wav'))
        .toList();
    expect(files.length, greaterThanOrEqualTo(2));
    for (final file in files.take(2)) {
      expect(await File(file.path).length(), greaterThan(1000));
    }
    await tester.runAsync(service.stop);
  });
}
