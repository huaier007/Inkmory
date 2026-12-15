// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/main.dart';
import 'package:inkmory/design/icons/journal_icon.dart';

void main() {
  testWidgets('journal previews and export matching launcher artwork',
      (tester) async {
    await tester.runAsync(() async {
      for (final family in ['Roboto', 'cursive', 'serif', 'MaterialIcons']) {
        final file = File(family == 'MaterialIcons'
            ? 'D:/binary/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
            : family == 'serif'
                ? 'C:/Windows/Fonts/georgia.ttf'
                : family == 'cursive'
                    ? 'C:/Windows/Fonts/segoepr.ttf'
                    : 'C:/Windows/Fonts/msyh.ttc');
        if (file.existsSync()) {
          final loader = FontLoader(family)
            ..addFont(
                Future.value(ByteData.sublistView(file.readAsBytesSync())));
          await loader.load();
        }
      }
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(NativeService.channel, (call) async {
      if (call.method == 'dictionaryStatus') return 770611;
      return null;
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final s = StudyStore();
    await s.initialize(File('assets/learning.json').readAsStringSync());
    final key = GlobalKey();
    await tester
        .pumpWidget(RepaintBoundary(key: key, child: InkmoryApp(store: s)));
    await tester.pumpAndSettle();
    Future<void> save(String path) async {
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(path).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    for (int page = 0; page < 3; page++) {
      await tester.tap(find.byType(NavigationDestination).at(page));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await save('build/journal-page-$page.png');
    }
    tester.view.physicalSize = const Size(1280, 800);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await save('build/journal-landscape.png');
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const JournalIconPainter(JournalSymbol.brand, Color(0xff3c3530), true)
          .paint(canvas, const Size(1024, 1024));
      final picture = recorder.endRecording();
      final image = await picture.toImage(1024, 1024);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('assets/branding/inkmory-1024.png')
          .writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    });
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
}
