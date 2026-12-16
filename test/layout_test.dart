// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/main.dart';
import 'package:inkmory/core.dart';
import 'package:inkmory/word_card.dart';

class HeldSpeechService extends NativeService {
  Completer<void>? playback;
  @override
  Future<void> speak(String word, String accent) {
    playback = Completer<void>();
    return playback!.future;
  }

  @override
  Future<void> stop() async {
    if (playback != null && !playback!.isCompleted) playback!.complete();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('browse mistakes in Plans and choose a study round in Words',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final s = StudyStore();
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'today', 'translation': 'sample'}
      ],
      'supplements': {}
    }));
    s.language = 'en';
    for (final name in ['alpha', 'beta', 'gamma']) {
      s.answer(null, Word(name, 'definition'), false);
    }
    await tester.pumpWidget(InkmoryApp(store: s));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mistake book'));
    await tester.tap(find.text('Mistake book'));
    await tester.pumpAndSettle();
    expect(find.text('definition'), findsNWidgets(3));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1);
    await tester.tap(find.byType(NavigationDestination).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recall'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mistake practice'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '4');
    await tester.pumpAndSettle();
    expect(find.text('Enter 1 to 3'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start studying'));
    await tester.pumpAndSettle();
    expect(find.text('definition'), findsNWidgets(2));
    expect(find.text('Meaning'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('ink-baseline')), findsNothing);
    expect(s.mistakes.length, 3);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
  testWidgets('dictation accepts ink and Study restores the clear word list',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final native = HeldSpeechService();
    final s = StudyStore(service: native);
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': 'meaning'}
      ],
      'supplements': {}
    }));
    s.language = 'en';
    await tester.pumpWidget(InkmoryApp(store: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recall'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(find.text('Meaning'), findsNWidgets(2));
    expect(find.text('test'), findsOneWidget);
    expect(find.byKey(const ValueKey('ink-baseline')), findsNothing);
    await tester.tap(find.text('Dictation'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '15'));
    await tester.tap(find.widgetWithText(ChoiceChip, '1'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '15'))
            .selected,
        isTrue);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1'))
            .selected,
        isTrue);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(native.playback?.isCompleted, isFalse);
    expect(find.text('Dictation answer'), findsOneWidget);
    final pen = await tester.startGesture(
        tester.getTopLeft(find.byKey(const ValueKey('ink-baseline')).first) +
            const Offset(10, 10),
        kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(20, 5));
    await pen.up();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(native.playback?.isCompleted, isTrue);
    expect(find.byKey(const ValueKey('ink-baseline')), findsNothing);
    await tester.tap(find.text('Recall'));
    await tester.pumpAndSettle();
    expect(find.text('Your answer'), findsOneWidget);
    expect(find.byIcon(Icons.graphic_eq), findsNothing);
    expect(find.byIcon(Icons.check), findsNothing);
    final line = find.byKey(const ValueKey('ink-baseline')).first;
    expect(
        find.descendant(of: line, matching: find.text('test')), findsNothing);
    final retry = await tester.startGesture(tester.getCenter(line),
        kind: PointerDeviceKind.stylus);
    await retry.moveBy(const Offset(12, 4));
    await retry.up();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('Recall'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(
        find.descendant(of: line, matching: find.text('test')), findsNothing);
    final nextPen = await tester.startGesture(tester.getCenter(line),
        kind: PointerDeviceKind.stylus);
    await nextPen.moveBy(const Offset(12, 4));
    await nextPen.up();
    await tester.pump();
    await tester.tap(find.text('Dictation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(
        find.descendant(of: line, matching: find.text('test')), findsNothing);
    expect(s.active!.memory['test'], isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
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
      if (call.method == 'recognizePoints') return ['test'];
      if (call.method == 'dictionarySearch')
        return List.generate(
            20,
            (i) => {
                  'entry': {'word': 'result$i', 'translation': 'meaning'}
                });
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
  testWidgets(
      'theme updates, search floats, and inline answer grades automatically',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final s = StudyStore();
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': 'meaning'}
      ],
      'supplements': {}
    }));
    s.language = 'en';
    await tester.pumpWidget(InkmoryApp(store: s));
    await tester.pumpAndSettle();
    final original =
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor;
    final oldColor =
        Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
    s.theme = 'blue';
    s.changed();
    await tester.pumpAndSettle();
    expect(
        Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor,
        isNot(oldColor));
    expect(original, isNull);
    expect(find.text(s.active!.name), findsNothing);
    final tablePosition = tester.getTopLeft(find.text('Meaning').first);
    await tester.enterText(find.byType(TextField).first, 'test');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('result0'), findsOneWidget);
    final frame = find.byKey(const ValueKey('search-frame'));
    final bounds = tester.getRect(frame);
    expect(bounds.height, lessThanOrEqualTo(1280 * .35));
    final scroll = tester
        .state<ScrollableState>(
            find.descendant(of: frame, matching: find.byType(Scrollable)))
        .position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    for (final fraction in [.5, 1.0]) {
      scroll.jumpTo(scroll.maxScrollExtent * fraction);
      await tester.pumpAndSettle();
      expect(tester.getRect(frame), bounds);
    }
    expect(find.text('result19').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('Meaning').first), tablePosition);
    await tester.tap(find.text('result19'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('close-word-card')));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .focusNode!
            .hasFocus,
        isFalse);
    expect(find.text('result0'), findsNothing);
    await tester.tap(find.text('Recall'));
    await tester.pumpAndSettle();
    final pen = await tester.startGesture(
        tester.getTopLeft(find.byKey(const ValueKey('ink-baseline')).first) +
            const Offset(10, 10),
        kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(20, 5));
    await pen.up();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(s.active!.memory['test'], isNotNull);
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
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('\u8c03\u6574\u6570\u91cf').first);
    await tester.tap(find.text('\u8c03\u6574\u6570\u91cf').first);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await s.persist();
  });
}
