// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/main.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/word_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(NativeService.channel, (call) async {
      if (call.method == 'dictionaryStatus') return 770611;
      if (call.method == 'importPdf')
        return {
          'name': 'Sample.pdf',
          'entries': List.generate(
              20, (i) => {'word': 'word$i', 'translation': 'example'}),
          'pages': 1
        };
      if (call.method == 'dictionaryEntry')
        return {
          'entry': {
            'word': call.arguments['word'],
            'translation': List.filled(45, 'n. 测试释义').join('\n'),
            'phonetic': 'test',
            'exchange': ''
          },
          'lemmas': []
        };
      if (call.method == 'dictionarySearch') return [];
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(NativeService.channel, null));
  for (final size in [
    const Size(800, 1280),
    const Size(1280, 800),
    const Size(600, 960)
  ]) {
    testWidgets('tablet layout ${size.width}x${size.height} and navigation',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final s = StudyStore();
      await s.initialize(jsonEncode({
        'sample': List.generate(30,
            (i) => {'word': 'exampleword$i', 'translation': 'n. 测试含义\n学习用示例'}),
        'supplements': {}
      }));
      await tester.pumpWidget(InkmoryApp(store: s));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(NavigationBar), findsOneWidget);
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.text('听写'));
        await tester.pumpAndSettle();
        expect(find.text('听写设置'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('本周学习量'), findsOneWidget);
      await tester.tap(find.byType(NavigationDestination).at(2));
      await tester.pumpAndSettle();
      expect(find.text('已坚持天数'), findsOneWidget);
      expect(find.text('更改系统语言'), findsOneWidget);
      expect(tester.takeException(), isNull);
      s.language = 'en';
      s.theme = 'night';
      s.changed();
      await tester.pumpAndSettle();
      expect(find.text('App language'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = Size(size.height, size.width);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Day streak'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await s.persist();
    });
  }
  testWidgets('word card close stays fixed while content scrolls',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final s = StudyStore();
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': '测试'}
      ],
      'supplements': {}
    }));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: WordCardDialog(store: s, word: 'test'))));
    await tester.pumpAndSettle();
    final familiar = find.byKey(const ValueKey('card-familiar'));
    expect(find.text('加入熟词本'), findsOneWidget);
    await tester.tap(familiar);
    await tester.pumpAndSettle();
    expect(find.text('移出熟词本'), findsOneWidget);
    expect(find.descendant(of: familiar, matching: find.byIcon(Icons.check)),
        findsOneWidget);
    final selectedButton = tester.widget<OutlinedButton>(familiar);
    expect(selectedButton.style!.backgroundColor!.resolve({}), isNotNull);
    await tester.tap(familiar);
    await tester.pumpAndSettle();
    expect(find.text('加入熟词本'), findsOneWidget);
    expect(find.descendant(of: familiar, matching: find.byIcon(Icons.check)),
        findsNothing);
    final close = find.byKey(const ValueKey('close-word-card')),
        before = tester.getTopLeft(close);
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(close), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
  testWidgets('PDF preview scrolls in short landscape with keyboard',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final s = StudyStore();
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': 'example'}
      ],
      'supplements': {}
    }));
    s.language = 'en';
    await tester.pumpWidget(InkmoryApp(store: s));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    final button = find.text('Import PDF');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.text('Import preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
  testWidgets('daily goal dialog fits landscape with on-screen keyboard',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final s = StudyStore();
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': '测试'}
      ],
      'supplements': {}
    }));
    await tester.pumpWidget(InkmoryApp(store: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text(s.active!.name));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
}
