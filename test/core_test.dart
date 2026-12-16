import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkmory/core.dart';

class MemoryService extends NativeService {
  String? state;
  @override
  Future<T?> call<T>(String method, [Json? args]) async {
    if (method == 'loadAppState') return state as T?;
    if (method == 'saveAppState') state = args!['state'];
    return null;
  }
}

void main() {
  test('deleting a book selects another and persists deletion', () async {
    final native = MemoryService();
    final s = StudyStore(service: native);
    await s.initialize(jsonEncode({
      'sample': [
        {'word': 'test', 'translation': 'example'}
      ],
      'supplements': {}
    }));
    final first = s.active!;
    s.addPlan('Second', [Word('next', 'example')], 1);
    final second = s.active!;
    s.removePlan(second);
    expect(s.active, first);
    s.removePlan(first);
    expect(s.active, isNull);
    await s.persist();
    final restored = StudyStore(service: native);
    await restored.initialize(jsonEncode({'sample': [], 'supplements': {}}));
    expect(restored.plans, isEmpty);
  });
  final sample = List.generate(105, (i) => Word('word$i', '含义 $i'));
  String asset() => jsonEncode(
      {'sample': sample.map((w) => w.toJson()).toList(), 'supplements': {}});
  test('daily reviews count overdue attempts once and exclude new words',
      () async {
    int day = 22000;
    final s = StudyStore(service: MemoryService(), clock: () => day);
    await s.initialize(asset());
    final p = s.active!, first = s.ensureLesson(p);
    s.answer(p, first[0], true);
    s.answer(p, first[1], true);
    expect(s.reviewProgress(p), (done: 0, total: 0));
    day += 3;
    s.answer(p, s.ensureLesson(p).first, true);
    expect(s.reviewProgress(p), (done: 0, total: 2));
    s.answer(p, first[0], false);
    s.answer(p, first[0], true);
    expect(s.reviewProgress(p), (done: 1, total: 2));
    s.answer(p, first[1], true);
    expect(s.reviewProgress(p), (done: 2, total: 2));
    await s.persist();
  });
  test('quota bounds, locked submissions, persistence and familiar exclusion',
      () async {
    final native = MemoryService();
    int now = 20000;
    final s = StudyStore(service: native, clock: () => now);
    await s.initialize(asset());
    final p = s.active!;
    s.setDaily(p, 100);
    expect(s.ensureLesson(p).length, 100);
    expect(() => s.setDaily(p, 101), throwsArgumentError);
    expect(() => s.setDaily(p, 0), throwsArgumentError);
    final words = s.ensureLesson(p);
    s.answer(p, words.first, true);
    expect(() => s.setDaily(p, 0), throwsArgumentError);
    s.toggleFamiliar(words[1]);
    expect(s.ensureLesson(p).any((w) => w.word == words[1].word), false);
    await s.persist();
    final restored = StudyStore(service: native, clock: () => now);
    await restored.initialize(asset());
    expect(restored.active!.daily, 100);
    expect(restored.familiar.containsKey(words[1].word), true);
    expect(restored.active!.memory[words.first.word]!['due'], 20001);
    now++;
    expect(s.due(p).map((w) => w.word), contains(words.first.word));
    expect(s.ensureLesson(p).every((w) => !p.memory.containsKey(w.word)), true);
  });
  test('review intervals, repeat grading, wrong answers and overdue tasks',
      () async {
    int now = 21000;
    final s = StudyStore(service: MemoryService(), clock: () => now);
    await s.initialize(asset());
    final p = s.active!, w = s.ensureLesson(p).first;
    s.answer(p, w, true);
    s.answer(p, w, true);
    expect(p.memory[w.word]!['stage'], 0);
    expect(s.activity[now]!.length, 1);
    now++;
    s.answer(p, w, true);
    expect(p.memory[w.word]!['due'], 21003);
    expect(s.streak, 2);
    now += 4;
    expect(s.due(p).map((w) => w.word), contains(w.word));
    s.answer(p, w, false);
    expect(s.mistakes.containsKey(w.word), true);
    expect(p.memory[w.word]!['stage'], 0);
    expect(p.memory[w.word]!['due'], now + 1);
    s.toggleFamiliar(w);
    expect(s.mistakes.containsKey(w.word), false);
    now++;
    expect(s.due(p).map((w) => w.word), isNot(contains(w.word)));
    s.toggleFamiliar(w);
    expect(s.due(p).map((w) => w.word), contains(w.word));
    await s.persist();
  });
  test(
      'unsubmitted words remain learnable; settings and multiple plans survive reload',
      () async {
    int now = 22000;
    final native = MemoryService(),
        s = StudyStore(service: MemoryService(), clock: () => now);
    await s.initialize(asset());
    final p = s.active!;
    now++;
    expect(s.ensureLesson(p).length, 12);
    s.language = 'en';
    s.theme = 'night';
    s.accent = 'en-GB';
    s.addPlan('New PDF', sample.take(5).toList(), 3);
    await s.persist();
    native.state = jsonEncode(s.toJson());
    final restored = StudyStore(service: native, clock: () => now);
    await restored.initialize(asset());
    expect(restored.active!.name, 'New PDF');
    expect(restored.language, 'en');
    expect(restored.theme, 'night');
    expect(restored.accent, 'en-GB');
    expect(restored.plans.length, 2);
  });
}
