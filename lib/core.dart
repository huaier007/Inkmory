import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'kokoro_speech.dart';

typedef Json = Map<String, dynamic>;
int dayOf(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    86400000;
DateTime dateOf(int day) =>
    DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
String dateLabel(int day) {
  final d = dateOf(day);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String dictionaryText(Object? text) =>
    (text ?? '').toString().replaceAll(r'\n', '\n');
String wordKey(String word) => word.trim().toLowerCase();

class Word {
  final String word, meaning, phonetic;
  final Json data;
  Word(this.word, this.meaning, [this.phonetic = '', Json? data])
      : data = data ?? {};
  factory Word.fromJson(Json json) => Word(
      json['word'] as String,
      dictionaryText(json['translation'] ?? json['meaning']),
      json['phonetic']?.toString() ?? '',
      json);
  Json toJson() =>
      {...data, 'word': word, 'translation': meaning, 'phonetic': phonetic};
}

class Plan {
  final String id, name;
  final List<Word> words;
  int daily, startDay;
  final Map<int, List<String>> lessons;
  final Map<String, Json> memory;
  Plan(
      {required this.id,
      required this.name,
      required this.words,
      required this.daily,
      required this.startDay,
      Map<int, List<String>>? lessons,
      Map<String, Json>? memory})
      : lessons = lessons ?? {},
        memory = memory ?? {};
  factory Plan.fromJson(Json json) => Plan(
      id: json['id'],
      name: json['name'],
      words: (json['words'] as List)
          .map((e) => Word.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      daily: (json['daily'] as num).toInt().clamp(1, 100),
      startDay: (json['startDay'] as num).toInt(),
      lessons: (json['lessons'] as Map? ?? {}).map(
          (k, v) => MapEntry(int.parse(k.toString()), List<String>.from(v))),
      memory: (json['memory'] as Map? ?? {})
          .map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v))));
  Json toJson() => {
        'id': id,
        'name': name,
        'words': words.map((w) => w.toJson()).toList(),
        'daily': daily,
        'startDay': startDay,
        'lessons': lessons.map((k, v) => MapEntry('$k', v)),
        'memory': memory
      };
}

class NativeService {
  static const channel = MethodChannel('inkmory/services');
  Future<T?> call<T>(String method, [Json? args]) =>
      channel.invokeMethod<T>(method, args);
  Future<List<Json>> search(String query) async =>
      (await call<List>('dictionarySearch', {'query': query}) ?? [])
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
  Future<Json> detail(String word) async => Map<String, dynamic>.from(
      await call<Map>('dictionaryEntry', {'word': word}) ?? {});
  Future<void> speak(String word, String accent) async {
    await KokoroSpeech.instance.speak(word, accent);
  }

  Future<void> stop() async {
    await KokoroSpeech.instance.stop();
  }
}

class StudyStore extends ChangeNotifier {
  final NativeService service;
  final int Function() clock;
  StudyStore({NativeService? service, int Function()? clock})
      : service = service ?? NativeService(),
        clock = clock ?? (() => dayOf(DateTime.now()));
  final List<Plan> plans = [];
  final Map<String, Word> familiar = {}, mistakes = {};
  final Map<int, Set<String>> activity = {};
  Json supplements = {};
  String language = 'zh', theme = 'forest', accent = 'en-US';
  String? activeId;
  bool ready = false, saving = false;
  String? saveError;
  Future<void> _write = Future.value();
  int get today => clock();
  bool get english => language == 'en';
  String tr(String zh, String en) => english ? en : zh;
  Plan? get active =>
      plans.where((p) => p.id == activeId).firstOrNull ?? plans.firstOrNull;

  Future<void> initialize(String assetJson) async {
    final assets = jsonDecode(assetJson) as Json;
    supplements = Map<String, dynamic>.from(assets['supplements']);
    final raw = await service.call<String>('loadAppState');
    if (raw != null) {
      final state = jsonDecode(raw) as Json;
      plans.addAll((state['plans'] as List? ?? [])
          .map((e) => Plan.fromJson(Map<String, dynamic>.from(e))));
      for (final name in ['familiar', 'mistakes']) {
        final target = name == 'familiar' ? familiar : mistakes;
        for (final e in state[name] as List? ?? []) {
          final word = Word.fromJson(Map<String, dynamic>.from(e));
          target[wordKey(word.word)] = word;
        }
      }
      (state['activity'] as Map? ?? {}).forEach(
          (k, v) => activity[int.parse(k.toString())] = Set<String>.from(v));
      language = state['language'] == 'en' ? 'en' : 'zh';
      theme =
          ['forest', 'blue', 'rose', 'sand', 'night'].contains(state['theme'])
              ? state['theme']
              : 'forest';
      accent = state['accent'] == 'en-GB' ? 'en-GB' : 'en-US';
      activeId = state['activeId'];
    } else {
      final sample = (assets['sample'] as List)
          .map((e) => Word.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      plans.add(Plan(
          id: 'starter',
          name: 'Inkmory · 100',
          words: sample,
          daily: 12,
          startDay: today));
      activeId = 'starter';
    }
    for (final key in familiar.keys) {
      mistakes.remove(key);
    }
    ready = true;
    for (final plan in plans) {
      ensureLesson(plan);
    }
    notifyListeners();
    await persist();
  }

  List<Word> ensureLesson(Plan plan) {
    if (!plan.lessons.containsKey(today)) {
      // Unsubmitted assignments remain learnable on later days.
      final available = plan.words
          .where((w) =>
              !plan.memory.containsKey(wordKey(w.word)) &&
              !familiar.containsKey(wordKey(w.word)))
          .toList()
        ..shuffle(Random());
      plan.lessons[today] =
          available.take(plan.daily).map((w) => wordKey(w.word)).toList();
    }
    final map = {for (final w in plan.words) wordKey(w.word): w};
    return plan.lessons[today]!
        .where((key) => map.containsKey(key) && !familiar.containsKey(key))
        .map((key) => map[key]!)
        .toList();
  }

  List<Word> due(Plan plan) => plan.words.where((w) {
        final key = wordKey(w.word), m = plan.memory[key];
        return !familiar.containsKey(key) &&
            m != null &&
            (m['due'] as int) <= today &&
            (m['last'] as int) < today;
      }).toList()
        ..sort((a, b) => (plan.memory[wordKey(a.word)]!['due'] as int)
            .compareTo(plan.memory[wordKey(b.word)]!['due'] as int));
  void removePlan(Plan plan) {
    plans.removeWhere((p) => p.id == plan.id);
    if (activeId == plan.id) activeId = plans.firstOrNull?.id;
    changed();
  }

  int learned(Plan plan) => plan.memory.length;
  ({int done, int total}) reviewProgress(Plan plan) {
    final day = today;
    final newWords = plan.lessons[day]?.toSet() ?? <String>{};
    final done = plan.memory.entries
        .where((entry) =>
            entry.value['last'] == day &&
            !newWords.contains(entry.key) &&
            !familiar.containsKey(entry.key))
        .length;
    return (done: done, total: done + due(plan).length);
  }

  int remainingDays(Plan plan) => ((plan.words
              .where((w) =>
                  !plan.memory.containsKey(wordKey(w.word)) &&
                  !familiar.containsKey(wordKey(w.word)))
              .length) /
          plan.daily)
      .ceil();
  void setDaily(Plan plan, int count) {
    if (count < 1 || count > 100) throw ArgumentError('1–100');
    final words = ensureLesson(plan);
    final locked = words
        .where((w) => plan.memory[wordKey(w.word)]?['last'] == today)
        .toList();
    if (count < locked.length)
      throw StateError(tr('今天已提交 ${locked.length} 词，不能设置得更少。',
          '${locked.length} words submitted today. Choose a higher goal.'));
    final selected = {for (final w in locked) wordKey(w.word)};
    final pool = [
      ...words.where((w) => !selected.contains(wordKey(w.word))),
      ...plan.words.where((w) =>
          !plan.memory.containsKey(wordKey(w.word)) &&
          !words.any((x) => wordKey(x.word) == wordKey(w.word)) &&
          !familiar.containsKey(wordKey(w.word)))
    ];
    plan.daily = count;
    plan.lessons[today] = [
      ...selected,
      ...pool.take(count - selected.length).map((w) => wordKey(w.word))
    ];
    changed();
  }

  void addPlan(String name, List<Word> words, int count) {
    if (count < 1 || count > 100 || words.isEmpty)
      throw ArgumentError('Invalid plan');
    final unique = {for (final w in words) wordKey(w.word): w};
    final plan = Plan(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        words: unique.values.toList(),
        daily: count,
        startDay: today);
    plans.add(plan);
    activeId = plan.id;
    ensureLesson(plan);
    changed();
  }

  void answer(Plan? plan, Word word, bool correct, {bool notify = true}) {
    final key = wordKey(word.word);
    if (familiar.containsKey(key)) return;
    if (correct) {
      mistakes.remove(key);
    } else {
      mistakes[key] = word;
    }
    activity.putIfAbsent(today, () => {}).add(key);
    // One scheduling update per calendar day, across repeated checks.
    if (plan != null && plan.memory[key]?['last'] != today) {
      const gaps = [1, 2, 4, 7, 15, 30];
      final prior = plan.memory[key];
      final stage = correct
          ? (((prior?['stage'] as int?) ?? -1) + 1).clamp(0, gaps.length - 1)
          : 0;
      plan.memory[key] = {
        'stage': stage,
        'due': today + (correct ? gaps[stage] : 1),
        'last': today
      };
    }
    if (notify) changed();
  }

  void toggleFamiliar(Word word) {
    final key = wordKey(word.word);
    if (familiar.containsKey(key)) {
      familiar.remove(key);
    } else {
      familiar[key] = word;
      mistakes.remove(key);
    }
    changed();
  }

  int get streak {
    int cursor = activity[today]?.isNotEmpty == true ? today : today - 1,
        result = 0;
    while (activity[cursor]?.isNotEmpty == true) {
      result++;
      cursor--;
    }
    return result;
  }

  Json toJson() => {
        'version': 2,
        'plans': plans.map((p) => p.toJson()).toList(),
        'familiar': familiar.values.map((w) => w.toJson()).toList(),
        'mistakes': mistakes.values.map((w) => w.toJson()).toList(),
        'activity': activity.map((k, v) => MapEntry('$k', v.toList())),
        'language': language,
        'theme': theme,
        'accent': accent,
        'activeId': activeId
      };
  void changed() {
    notifyListeners();
    persist();
  }

  Future<void> persist() {
    final snapshot = jsonEncode(toJson());
    saving = true;
    _write = _write.catchError((_) {}).then((_) async {
      try {
        await service.call('saveAppState', {'state': snapshot});
        saveError = null;
      } catch (e) {
        saveError = e.toString();
      } finally {
        saving = false;
        notifyListeners();
      }
    });
    return _write;
  }
}
