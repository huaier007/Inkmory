// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core.dart';
import 'word_card.dart';
import 'ink_dialog.dart';
import 'inline_ink.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InkmoryApp());
}

const palettes = {
  'forest': Color(0xff365e4c),
  'blue': Color(0xff436b98),
  'rose': Color(0xff9a5e74),
  'sand': Color(0xff8b6846),
  'night': Color(0xffb0cfaf)
};

class InkmoryApp extends StatefulWidget {
  final StudyStore? store;
  const InkmoryApp({super.key, this.store});
  @override
  State<InkmoryApp> createState() => _AppState();
}

class _AppState extends State<InkmoryApp> with WidgetsBindingObserver {
  late final StudyStore store = widget.store ?? StudyStore();
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(
          ['ECDICT'], await rootBundle.loadString('assets/ECDICT-LICENSE.txt'));
      yield LicenseEntryWithLineBreaks(
          ['Kokoro model (hexgrad, ONNX conversion)'],
          await rootBundle.loadString('assets/kokoro/LICENSE-KOKORO.txt'));
      yield LicenseEntryWithLineBreaks(
          ['piper-phonemize / eSpeak NG (GPL-3.0-or-later)'],
          await rootBundle.loadString('assets/kokoro/LICENSE-PHONEMIZER.txt'));
    });
  }

  Future<void> load() async {
    try {
      if (!store.ready)
        await store
            .initialize(await rootBundle.loadString('assets/learning.json'));
      if (mounted) setState(() => error = null);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      store.service.stop().catchError((_) {});
      store.persist();
    } else if (store.ready) {
      for (final p in store.plans) {
        store.ensureLesson(p);
      }
      store.changed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final dark = store.theme == 'night';
        final cs = ColorScheme.fromSeed(
            seedColor: palettes[store.theme]!,
            brightness: dark ? Brightness.dark : Brightness.light);
        return MaterialApp(
            title: 'Inkmory',
            debugShowCheckedModeBanner: false,
            locale: Locale(store.language),
            supportedLocales: const [Locale('zh'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
                useMaterial3: true,
                colorScheme: cs,
                scaffoldBackgroundColor:
                    dark ? const Color(0xff171e1c) : const Color(0xfff7f6f2),
                cardTheme: CardThemeData(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                            color: cs.outlineVariant.withValues(alpha: .55))))),
            home: error != null
                ? Scaffold(
                    body: Center(
                        child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(error!),
                                  FilledButton(
                                      onPressed: load,
                                      child: Text(store.tr('重试', 'Retry')))
                                ]))))
                : !store.ready
                    ? const Scaffold(
                        body: Center(child: CircularProgressIndicator()))
                    : HomePage(store: store));
      });
}

class HomePage extends StatefulWidget {
  final StudyStore store;
  const HomePage({super.key, required this.store});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> with WidgetsBindingObserver {
  StudyStore get s => widget.store;
  String t(String zh, String en) => s.tr(zh, en);
  ColorScheme get cs => Theme.of(context).colorScheme;
  int page = 0,
      searchTicket = 0,
      playToken = 0,
      monthDay = dayOf(DateTime.now()),
      chartDay = dayOf(DateTime.now());
  int? dictionaryCount;
  String list = 'today', mode = 'listen', query = '', audioStatus = '';
  List<Json> results = [];
  bool searching = false, playing = false, importing = false;
  String? lookupError;
  Timer? searchTimer;
  final searchInput = TextEditingController();
  final Map<String, TextEditingController> answers = {};
  final Map<String, bool> grades = {};
  List<Word>? reviewSnapshot;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s.service.call<int>('dictionaryStatus').then((value) {
      if (mounted) setState(() => dictionaryCount = value);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    searchTimer?.cancel();
    searchInput.dispose();
    for (final c in answers.values) {
      c.dispose();
    }
    s.service.stop().catchError((_) {});
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stopAudio();
  }

  void message(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              e is PlatformException ? e.message ?? e.code : e.toString())));
  }

  Future<void> stopAudio() async {
    playToken++;
    if (mounted)
      setState(() {
        playing = false;
        audioStatus = '';
      });
    try {
      await s.service.stop();
    } catch (_) {}
  }

  List<Word> get words {
    if (list == 'mistakes')
      return s.mistakes.values
          .where((w) => !s.familiar.containsKey(wordKey(w.word)))
          .toList();
    if (list == 'review')
      return (reviewSnapshot ??
              (s.active == null ? <Word>[] : s.due(s.active!)))
          .where((w) => !s.familiar.containsKey(wordKey(w.word)))
          .toList();
    return s.active == null ? [] : s.ensureLesson(s.active!);
  }

  TextEditingController controller(Word w) => answers.putIfAbsent(
      '${s.today}:${s.active?.id}:$list:${wordKey(w.word)}',
      () => TextEditingController());
  void changeList(String value) {
    stopAudio();
    setState(() {
      list = value;
      reviewSnapshot =
          value == 'review' && s.active != null ? s.due(s.active!) : null;
      grades.clear();
    });
  }

  Widget box(Widget child, {EdgeInsets padding = const EdgeInsets.all(22)}) =>
      Card(child: Padding(padding: padding, child: child));
  Widget heading(String title, String subtitle) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant))
      ]));
  @override
  Widget build(BuildContext context) => Scaffold(
      bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (value) {
            stopAudio();
            setState(() => page = value);
          },
          destinations: [
            NavigationDestination(
                icon: const Icon(Icons.menu_book_outlined),
                selectedIcon: const Icon(Icons.menu_book),
                label: t('单词', 'Words')),
            NavigationDestination(
                icon: const Icon(Icons.calendar_month_outlined),
                selectedIcon: const Icon(Icons.calendar_month),
                label: t('计划', 'Plans')),
            NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: t('我的', 'Me'))
          ]),
      body: SafeArea(
          bottom: false,
          child: Column(children: [
            ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
                    child: Row(children: [
                      CircleAvatar(
                          backgroundColor: cs.primary,
                          foregroundColor: cs.onPrimary,
                          child: const Icon(Icons.eco_outlined)),
                      const SizedBox(width: 12),
                      const Text('Inkmory',
                          style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 25,
                              fontWeight: FontWeight.bold)),
                      const Spacer(),
                      Text(dateLabel(s.today),
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant))
                    ]))),
            if (s.saveError != null)
              MaterialBanner(
                  content: Text(
                      t('本地保存失败，请重试。', 'Local save failed. Please retry.')),
                  actions: [
                    TextButton(
                        onPressed: () => s.persist(),
                        child: Text(t('重试', 'Retry')))
                  ]),
            Expanded(
                child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1160),
                        child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
                            child: page == 0
                                ? wordsPage()
                                : page == 1
                                    ? plansPage()
                                    : minePage()))))
          ])));

  Widget wordsPage() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        searchBar(),
        const SizedBox(height: 20),
        if (list == 'mistakes')
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Expanded(child: Text(t('错词专项复习', 'Mistake practice'))),
                TextButton(
                    onPressed: () => changeList('today'),
                    child: Text(t('返回今日词表', 'Back to today')))
              ])),
        if (s.active != null)
          InkWell(
              onTap: list == 'mistakes' ? null : () => editDaily(s.active!),
              borderRadius: BorderRadius.circular(16),
              child: box(LayoutBuilder(builder: (context, c) {
                final p = s.active!;
                final stats = Wrap(spacing: 28, runSpacing: 12, children: [
                  metric('${words.length}', t('当前词表', 'Current list')),
                  metric(
                      '${s.remainingDays(p)}', t('预计剩余天数', 'Days remaining')),
                  metric('${s.learned(p)}', t('已学单词', 'Words studied'))
                ]);
                final info = Row(children: [
                  Icon(Icons.menu_book_outlined, size: 35, color: cs.primary),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(p.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 17)),
                        const SizedBox(height: 7),
                        Text(
                            t('共 ${p.words.length} 词 · 每天 ${p.daily} 词 · 点击调整',
                                '${p.words.length} words · ${p.daily}/day · Tap to edit'),
                            style: TextStyle(
                                fontSize: 12, color: cs.onSurfaceVariant))
                      ]))
                ]);
                return c.maxWidth > 760
                    ? Row(children: [
                        Expanded(child: info),
                        const SizedBox(width: 24),
                        stats
                      ])
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [info, const SizedBox(height: 20), stats]);
              }))),
        const SizedBox(height: 22),
        Wrap(spacing: 28, runSpacing: 8, children: [
          listButton(t('今日词表', 'New words'), 'today'),
          listButton(
              '${t('复习词表', 'Reviews')} ${s.active == null ? 0 : s.due(s.active!).length}',
              'review')
        ]),
        const SizedBox(height: 12),
        Card(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                        onPressed: () async {
                          await stopAudio();
                          if (!mounted) return;
                          setState(() => mode = 'listen');
                          await audioSettings();
                        },
                        icon: const Icon(Icons.volume_up_outlined),
                        label: Text(t('听写', 'Dictation'))),
                    OutlinedButton.icon(
                        onPressed: () {
                          stopAudio();
                          setState(() => mode = 'recall');
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(t('默写', 'Recall'))),
                    Text(
                        mode == 'recall'
                            ? t('根据释义填写第三列', 'Write from the meaning')
                            : t('播放期间英文会模糊', 'Words blur during playback'),
                        style: TextStyle(
                            fontSize: 12, color: cs.onSurfaceVariant)),
                    if (mode == 'recall')
                      OutlinedButton(
                          onPressed: words.isEmpty ? null : checkAll,
                          child: Text(t('检查默写', 'Check answers')))
                  ])),
          if (playing)
            ListTile(
                leading: const Icon(Icons.graphic_eq),
                title: Text(audioStatus),
                trailing: IconButton(
                    onPressed: stopAudio,
                    icon: const Icon(Icons.stop_circle_outlined))),
          table(),
          Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                  t('点击单词查看单词卡 · 横线上手写，停笔3秒自动识别',
                      'Tap a word for its card · Write inline; pause 3s to recognize'),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)))
        ]))
      ]);
  Widget metric(String value, String label) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 24)),
        Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))
      ]);
  Widget listButton(String label, String value) => TextButton(
      onPressed: () => changeList(value),
      style: TextButton.styleFrom(
          foregroundColor: list == value ? cs.primary : cs.onSurfaceVariant),
      child: Text(label,
          style: TextStyle(
              fontSize: 16,
              fontWeight:
                  list == value ? FontWeight.bold : FontWeight.normal)));
  Widget searchBar() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
            controller: searchInput,
            onChanged: (value) {
              query = value;
              searchTimer?.cancel();
              searchTimer =
                  Timer(const Duration(milliseconds: 300), () => search(value));
            },
            onSubmitted: (value) => search(value, open: true),
            decoration: InputDecoration(
                hintText: t('查单词、词干或中文释义…',
                    'Search words, lemmas or Chinese meanings…'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                    onPressed: () {
                      searchTicket++;
                      searchInput.clear();
                      setState(() {
                        query = '';
                        results = [];
                        lookupError = null;
                        searching = false;
                      });
                    },
                    icon: const Icon(Icons.close)),
                filled: true,
                fillColor: cs.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(color: cs.outlineVariant)))),
        Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
                dictionaryCount == null
                    ? t('ECDICT 离线词典 · 首次安装正在准备',
                        'ECDICT offline · Preparing on first launch')
                    : t('ECDICT 离线词典 · $dictionaryCount 词条',
                        'ECDICT offline · $dictionaryCount entries'),
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))),
        if (searching) const LinearProgressIndicator(),
        if (lookupError != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(lookupError!)),
        if (query.isNotEmpty && !searching && lookupError == null)
          box(
              results.isEmpty
                  ? Text(
                      t('未找到匹配词，请尝试其他拼写。', 'No matches. Try another spelling.'))
                  : Column(
                      children: results.map((r) {
                      final w =
                          Word.fromJson(Map<String, dynamic>.from(r['entry']));
                      return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(w.word),
                          subtitle: Text(w.meaning.replaceAll('\n', ' '),
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => wordCard(w.word));
                    }).toList()),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5))
      ]);
  Future<void> search(String value, {bool open = false}) async {
    final ticket = ++searchTicket;
    if (value.trim().isEmpty) {
      setState(() => results = []);
      return;
    }
    setState(() {
      searching = true;
      lookupError = null;
    });
    try {
      final found = await s.service.search(value);
      if (!mounted || ticket != searchTicket) return;
      setState(() {
        results = found;
        searching = false;
      });
      if (open && found.isNotEmpty && (found.first['rank'] as num) <= 1)
        wordCard(found.first['word']);
    } catch (e) {
      if (mounted && ticket == searchTicket)
        setState(() {
          lookupError = e.toString();
          searching = false;
        });
    }
  }

  Widget table() {
    final snapshot = words;
    if (snapshot.isEmpty)
      return Padding(
          padding: const EdgeInsets.all(30),
          child: Text(list == 'review'
              ? t('今天没有到期复习词。', 'No reviews due today.')
              : t('当前词表暂无单词，请在计划页导入词书。',
                  'No words here. Import a book from Plans.')));
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      final first = (width * .28).clamp(95.0, 330.0),
          second = (width * .32).clamp(100.0, 390.0),
          last = width - first - second;
      return Column(children: [
        Container(
            color: cs.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              SizedBox(
                  width: first,
                  child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: Text(t('单词', 'Word')))),
              SizedBox(width: second, child: Text(t('释义', 'Meaning'))),
              Expanded(child: Text(t('默写区', 'Your answer')))
            ])),
        ...snapshot.map((w) {
          final key = wordKey(w.word), grade = grades[wordKey(w.word)];
          final blur = mode == 'recall' || playing;
          return Container(
              decoration: BoxDecoration(
                  border: Border(
                      top: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: .4)))),
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(children: [
                SizedBox(
                    width: first,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                                sigmaX: blur ? 5 : 0, sigmaY: blur ? 5 : 0),
                            child: TextButton(
                                onPressed:
                                    playing ? null : () => wordCard(w.word),
                                style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    alignment: Alignment.centerLeft),
                                child: Text(w.word,
                                    style: const TextStyle(
                                        fontFamily: 'serif', fontSize: 18)))))),
                SizedBox(
                    width: second,
                    child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(w.meaning.split('\n').take(2).join('\n'),
                            style: const TextStyle(fontSize: 13)))),
                SizedBox(
                    width: last,
                    child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Row(children: [
                          Expanded(
                              child: InlineInk(
                                  key: ValueKey(
                                      '${s.today}-${s.active?.id}-$list-$key'),
                                  store: s,
                                  controller: controller(w),
                                  enabled: !playing,
                                  onChanged: () =>
                                      setState(() => grades.remove(key)))),
                          if (grade != null)
                            Icon(grade ? Icons.check : Icons.close,
                                color: grade ? Colors.green : Colors.red,
                                size: 18)
                        ])))
              ]));
        })
      ]);
    });
  }

  void checkAll() {
    stopAudio();
    final snapshot = words;
    for (final w in snapshot) {
      final correct =
          controller(w).text.trim().toLowerCase() == w.word.toLowerCase();
      grades[wordKey(w.word)] = correct;
      s.answer(list == 'mistakes' ? null : s.active, w, correct, notify: false);
    }
    s.changed();
    setState(() {});
    message(t('已检查 ${snapshot.length} 词，答错的单词已收录。',
        'Checked ${snapshot.length} words. Mistakes were saved.'));
  }

  Future<void> editDaily(Plan p) async {
    final input = TextEditingController(text: '${p.daily}');
    await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: Text(t('调整每日学习量', 'Edit daily goal')),
                    content: SizedBox(
                        width: 360,
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name),
                              const SizedBox(height: 20),
                              TextField(
                                  controller: input,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => update(() {}),
                                  decoration: InputDecoration(
                                      labelText: t('每天 1–100 个新词',
                                          '1–100 new words per day'))),
                              const SizedBox(height: 14),
                              Text(t(
                                  '预计共 ${(p.words.length / (int.tryParse(input.text) ?? 1).clamp(1, 100)).ceil()} 天 · 复习不占新词名额',
                                  'About ${(p.words.length / (int.tryParse(input.text) ?? 1).clamp(1, 100)).ceil()} days · Reviews are separate'))
                            ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(t('取消', 'Cancel'))),
                      FilledButton(
                          onPressed: () {
                            final count = int.tryParse(input.text);
                            if (count == null || count < 1 || count > 100) {
                              message(t('请输入 1–100 的整数', 'Enter 1–100'));
                              return;
                            }
                            try {
                              s.setDaily(p, count);
                              Navigator.pop(context);
                              setState(() {});
                            } catch (e) {
                              message(e);
                            }
                          },
                          child: Text(t('保存并同步', 'Save and sync')))
                    ])));
    input.dispose();
  }

  Future<void> audioSettings() async {
    if (words.isEmpty) return;
    int gap = 5, repeats = 2;
    final start = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: Text(t('听写设置', 'Dictation settings')),
                    content: SizedBox(
                        width: 360,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          DropdownButtonFormField<int>(
                              initialValue: gap,
                              decoration: InputDecoration(
                                  labelText: t('单词间隔', 'Interval')),
                              items: [3, 5, 8, 10, 15]
                                  .map((v) => DropdownMenuItem(
                                      value: v,
                                      child: Text('$v ${t('秒', 'seconds')}')))
                                  .toList(),
                              onChanged: (v) => update(() => gap = v!)),
                          const SizedBox(height: 20),
                          DropdownButtonFormField<int>(
                              initialValue: repeats,
                              decoration: InputDecoration(
                                  labelText: t('每词次数', 'Repetitions')),
                              items: [1, 2, 3]
                                  .map((v) => DropdownMenuItem(
                                      value: v, child: Text('$v')))
                                  .toList(),
                              onChanged: (v) => update(() => repeats = v!))
                        ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(t('取消', 'Cancel'))),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(t('开始听写', 'Start')))
                    ])));
    if (start == true && mounted) playWords(gap, repeats);
  }

  Future<void> playWords(int gap, int repeats) async {
    await stopAudio();
    final token = ++playToken, snapshot = [...words];
    if (!mounted) return;
    setState(() => playing = true);
    try {
      for (int i = 0; i < snapshot.length; i++) {
        for (int n = 0; n < repeats; n++) {
          if (!mounted || token != playToken) return;
          setState(() => audioStatus = t(
              '第 ${i + 1}/${snapshot.length} 词 · 第 ${n + 1}/$repeats 次',
              'Word ${i + 1}/${snapshot.length} · Repeat ${n + 1}/$repeats'));
          await s.service.speak(snapshot[i].word, s.accent);
          if (n < repeats - 1)
            await Future<void>.delayed(const Duration(milliseconds: 600));
        }
        if (i < snapshot.length - 1)
          await Future<void>.delayed(Duration(seconds: gap));
      }
    } catch (e) {
      if (token == playToken) message(e);
    } finally {
      if (mounted && token == playToken) setState(() => playing = false);
    }
  }

  Widget plansPage() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading(
            t('让坚持，有迹可循。', 'See your progress grow.'),
            t('一本词书，一个节奏，慢慢走得更远。',
                'One book, your pace. Keep moving forward.')),
        LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 760
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: calendar()),
                    const SizedBox(width: 20),
                    Expanded(child: weekChart())
                  ])
                : Column(children: [
                    calendar(),
                    const SizedBox(height: 18),
                    weekChart()
                  ])),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, c) {
          final children = [
            bookLink(t('我的错词本', 'Mistake book'), s.mistakes.length,
                Icons.edit_outlined, () {
              changeList('mistakes');
              setState(() {
                page = 0;
                mode = 'recall';
              });
            }),
            bookLink(t('熟词本', 'Familiar words'), s.familiar.length,
                Icons.check_circle_outline, familiarDialog)
          ];
          return c.maxWidth >= 650
              ? Row(children: [
                  Expanded(child: children[0]),
                  const SizedBox(width: 18),
                  Expanded(child: children[1])
                ])
              : Column(children: [
                  children[0],
                  const SizedBox(height: 15),
                  children[1]
                ]);
        }),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
              child: Text(t('学习计划', 'Learning plans'),
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w600))),
          FilledButton.icon(
              onPressed: importing ? null : importPlan,
              icon: importing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add),
              label: Text(importing
                  ? t('正在解析…', 'Importing…')
                  : t('导入 PDF', 'Import PDF')))
        ]),
        const SizedBox(height: 16),
        ...s.plans.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: InkWell(
                onTap: () => planDetails(p),
                child: box(Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: InkWell(
                                onTap: () => planDetails(p),
                                child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: Text(p.name,
                                        style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600))))),
                        IconButton(
                            tooltip: t('删除词书', 'Delete book'),
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => deletePlan(p))
                      ]),
                      const SizedBox(height: 10),
                      Text(t(
                          '共 ${p.words.length} 词 · 每天 ${p.daily} 词 · 预计剩余 ${s.remainingDays(p)} 天',
                          '${p.words.length} words · ${p.daily}/day · ${s.remainingDays(p)} days left')),
                      const SizedBox(height: 15),
                      LinearProgressIndicator(
                          value: p.words.isEmpty
                              ? 0
                              : s.learned(p) / p.words.length),
                      const SizedBox(height: 12),
                      Wrap(
                          spacing: 14,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                                t('已学 ${s.learned(p)} 词 · 到期 ${s.due(p).length} 词',
                                    '${s.learned(p)} studied · ${s.due(p).length} due'),
                                style: TextStyle(
                                    fontSize: 12, color: cs.onSurfaceVariant)),
                            TextButton(
                                onPressed: () => editDaily(p),
                                child: Text(t('调整数量', 'Edit goal'))),
                            FilledButton.tonal(
                                onPressed: () {
                                  s.activeId = p.id;
                                  s.changed();
                                  changeList('today');
                                  setState(() => page = 0);
                                },
                                child: Text(t('进入学习', 'Start learning')))
                          ])
                    ])))))
      ]);
  Future<void> deletePlan(Plan p) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(t('删除词书？', 'Delete book?')),
                content: Text(t('删除「${p.name}」及其学习进度。历史学习统计、错词本与熟词本保留。',
                    'Delete ${p.name} and its progress. Study history, mistakes and familiar words are retained.')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(t('取消', 'Cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(t('删除', 'Delete')))
                ]));
    if (confirmed == true && mounted) {
      await stopAudio();
      s.removePlan(p);
      setState(() {
        grades.clear();
      });
    }
  }

  Future<void> planDetails(Plan p) => showDialog(
      context: context,
      builder: (context) => Dialog(
          child: SizedBox(
              width: 760,
              height: MediaQuery.sizeOf(context).height * .8,
              child: Column(children: [
                ListTile(
                    title: Text(p.name),
                    subtitle: Text(t('已学 ${s.learned(p)} / ${p.words.length} 词',
                        '${s.learned(p)} / ${p.words.length} studied')),
                    trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context))),
                Expanded(
                    child: ListView.builder(
                        itemCount: p.words.length,
                        itemBuilder: (context, i) {
                          final w = p.words[i], m = p.memory[wordKey(w.word)];
                          final status = s.familiar.containsKey(wordKey(w.word))
                              ? t('已熟悉', 'Familiar')
                              : m == null
                                  ? t('未学习', 'Not studied')
                                  : t('复习阶段 ${(m['stage'] as num).toInt() + 1} · 下次 ${dateLabel(m['due'] as int)}',
                                      'Review stage ${(m['stage'] as num).toInt() + 1} · Due ${dateLabel(m['due'] as int)}');
                          return ListTile(
                              title: Text(w.word),
                              subtitle: Text('${w.meaning}\n$status'),
                              isThreeLine: true,
                              onTap: () => wordCard(w.word));
                        }))
              ]))));
  Widget bookLink(String name, int count, IconData icon, VoidCallback action) =>
      InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(16),
          child: box(Row(children: [
            Icon(icon, color: cs.primary),
            const SizedBox(width: 15),
            Expanded(
                child: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('$count'),
            const Icon(Icons.chevron_right)
          ])));
  Widget calendar() {
    final d = dateOf(monthDay),
        first =
            dayOf(DateTime(dateOf(monthDay).year, dateOf(monthDay).month, 1));
    final last = DateTime(d.year, d.month + 1, 0).day,
        offset = dateOf(first).weekday - 1;
    return box(Column(children: [
      Row(children: [
        IconButton(
            onPressed: () => setState(
                () => monthDay = dayOf(DateTime(d.year, d.month - 1, 1))),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
            child: Center(
                child: Text('${d.year} / ${d.month}',
                    style: const TextStyle(fontWeight: FontWeight.w600)))),
        IconButton(
            onPressed: () => setState(
                () => monthDay = dayOf(DateTime(d.year, d.month + 1, 1))),
            icon: const Icon(Icons.chevron_right))
      ]),
      const SizedBox(height: 8),
      Row(
          children: List.generate(
              7,
              (i) => Expanded(
                  child: Center(
                      child: Text(
                          s.english
                              ? ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i]
                              : ['一', '二', '三', '四', '五', '六', '日'][i],
                          style: TextStyle(
                              fontSize: 11, color: cs.onSurfaceVariant)))))),
      const SizedBox(height: 9),
      GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7, mainAxisExtent: 38),
          itemCount: offset + last,
          itemBuilder: (context, index) {
            if (index < offset) return const SizedBox();
            final day = first + index - offset;
            return InkWell(
                onTap: () => setState(() => chartDay = day),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                    decoration: BoxDecoration(
                        color: day == chartDay ? cs.primary : null,
                        borderRadius: BorderRadius.circular(8)),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${index - offset + 1}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      day == chartDay ? cs.onPrimary : null)),
                          if (s.activity[day]?.isNotEmpty == true)
                            Container(
                                width: 4,
                                height: 4,
                                decoration: BoxDecoration(
                                    color: day == chartDay
                                        ? cs.onPrimary
                                        : cs.primary,
                                    shape: BoxShape.circle))
                        ])));
          })
    ]));
  }

  Widget weekChart() {
    final monday = chartDay - (dateOf(chartDay).weekday - 1),
        counts = List.generate(
            7,
            (i) =>
                s.activity[chartDay - (dateOf(chartDay).weekday - 1) + i]
                    ?.length ??
                0);
    final max = counts.fold<int>(1, (a, b) => a > b ? a : b);
    return box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t('本周学习量', 'Words studied this week'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Text('${dateLabel(monday)} — ${dateLabel(monday + 6)}',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
      const SizedBox(height: 12),
      ...List.generate(
          7,
          (i) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                SizedBox(
                    width: 44,
                    child: Text(
                        s.english
                            ? [
                                'Mon',
                                'Tue',
                                'Wed',
                                'Thu',
                                'Fri',
                                'Sat',
                                'Sun'
                              ][i]
                            : '周${['一', '二', '三', '四', '五', '六', '日'][i]}',
                        style: const TextStyle(fontSize: 12))),
                Expanded(
                    child: LinearProgressIndicator(
                        value: counts[i] / max,
                        minHeight: 12,
                        borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 15),
                SizedBox(width: 30, child: Text('${counts[i]}'))
              ]))),
      const SizedBox(height: 8),
      Text(t('同一天同一词只计一次', 'Each word counts once per day'),
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))
    ]));
  }

  Widget minePage() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading(t('我的学习角落', 'Your learning corner'),
            t('每一个认真记住的单词，都算数。', 'Every word you remember matters.')),
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('保持好奇，保持生长。', 'Stay curious. Keep growing.'),
              style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 23),
          Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(t('已坚持天数', 'Day streak'),
                    style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(width: 18),
                Text('${s.streak}', style: const TextStyle(fontSize: 48))
              ]),
          Text(
              t('连续学习天数；今天尚未学习时保留截至昨天的记录。',
                  'Consecutive study days, including your streak through yesterday.'),
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))
        ])),
        const SizedBox(height: 20),
        Card(
            child: Column(children: [
          ListTile(
              title: Text(t('更改系统语言', 'App language')),
              trailing: Text(s.english ? 'English' : '简体中文'),
              onTap: languageSettings),
          const Divider(height: 1),
          ListTile(
              title: Text(t('更改系统主题', 'App theme')),
              trailing: const Icon(Icons.palette_outlined),
              onTap: themeSettings),
          const Divider(height: 1),
          ListTile(
              title: Text(t('发音偏好', 'Pronunciation')),
              trailing: Text(s.accent == 'en-GB'
                  ? t('英式', 'British')
                  : t('美式', 'American')),
              onTap: accentSettings),
          const Divider(height: 1),
          ListTile(
              title: Text(t('词典与开源许可', 'Dictionary & licenses')),
              subtitle: Text('ECDICT · ${dictionaryCount ?? 770611}'),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Inkmory',
                  applicationVersion: '0.2.0'))
        ])),
        const SizedBox(height: 20),
        Text(
            t('学习记录和词典均保存在设备本地。',
                'Learning records and the dictionary stay on this device.'),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))
      ]);
  Future<void> languageSettings() async {
    await showDialog(
        context: context,
        builder: (context) => SimpleDialog(
            title: Text(t('更改系统语言', 'App language')),
            children: ['zh', 'en']
                .map((lang) => RadioListTile<String>(
                    value: lang,
                    groupValue: s.language,
                    title: Text(lang == 'zh' ? '简体中文' : 'English'),
                    onChanged: (value) {
                      s.language = value!;
                      s.changed();
                      Navigator.pop(context);
                    }))
                .toList()));
  }

  Future<void> accentSettings() async {
    await stopAudio();
    if (!mounted) return;
    await showDialog(
        context: context,
        builder: (context) => SimpleDialog(
            title: Text(t('发音偏好', 'Pronunciation')),
            children: ['en-GB', 'en-US']
                .map((lang) => RadioListTile<String>(
                    value: lang,
                    groupValue: s.accent,
                    title: Text(lang == 'en-GB'
                        ? t('英式英语', 'British English')
                        : t('美式英语', 'American English')),
                    onChanged: (value) {
                      s.accent = value!;
                      s.changed();
                      Navigator.pop(context);
                    }))
                .toList()));
  }

  Future<void> themeSettings() async {
    await showDialog(
        context: context,
        builder: (context) => SimpleDialog(
            title: Text(t('更改系统主题', 'App theme')),
            children: palettes.entries
                .map((e) => RadioListTile<String>(
                    value: e.key,
                    groupValue: s.theme,
                    secondary:
                        CircleAvatar(backgroundColor: e.value, radius: 10),
                    title: Text(t(
                        {
                          'forest': '苔绿纸白',
                          'blue': '雾蓝晴空',
                          'rose': '浅蔷薇',
                          'sand': '暖砂书页',
                          'night': '静谧夜读'
                        }[e.key]!,
                        {
                          'forest': 'Forest & Paper',
                          'blue': 'Misty Blue',
                          'rose': 'Soft Rose',
                          'sand': 'Warm Sand',
                          'night': 'Quiet Night'
                        }[e.key]!)),
                    onChanged: (value) {
                      s.theme = value!;
                      s.changed();
                      Navigator.pop(context);
                    }))
                .toList()));
  }

  Future<void> familiarDialog() async {
    await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: Text(t('熟词本', 'Familiar words')),
                    content: SizedBox(
                        width: 470,
                        height: 360,
                        child: s.familiar.isEmpty
                            ? Center(
                                child: Text(t('在单词卡右侧点击“已熟悉”添加',
                                    'Select “Familiar” on a word card to add words')))
                            : ListView(
                                children: s.familiar.values
                                    .toList()
                                    .map((w) => ListTile(
                                        title: Text(w.word),
                                        subtitle: Text(w.meaning, maxLines: 2),
                                        trailing: IconButton(
                                            tooltip: t('移出熟词本', 'Remove'),
                                            onPressed: () {
                                              s.toggleFamiliar(w);
                                              update(() {});
                                            },
                                            icon: const Icon(
                                                Icons.remove_circle_outline))))
                                    .toList())),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(t('关闭', 'Close')))
                    ])));
  }

  Future<void> importPlan() async {
    setState(() => importing = true);
    try {
      final raw = await s.service.call<Map>('importPdf');
      if (raw == null || !mounted) return;
      final data = Map<String, dynamic>.from(raw),
          imported = (raw['entries'] as List)
              .map((e) => Word.fromJson(Map<String, dynamic>.from(e)))
              .toList();
      final name = TextEditingController(
              text: data['name']
                  .toString()
                  .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')),
          daily = TextEditingController(text: '12');
      final selected = {for (final w in imported) wordKey(w.word)};
      setState(() => importing = false);
      await showDialog(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, update) => Dialog(
                  child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: 600,
                          maxHeight: MediaQuery.sizeOf(context).height * .88),
                      child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: SingleChildScrollView(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                Row(children: [
                                  Expanded(
                                      child: Text(t('导入词书预览', 'Import preview'),
                                          style:
                                              const TextStyle(fontSize: 20))),
                                  IconButton(
                                      onPressed: () => Navigator.pop(context),
                                      icon: const Icon(Icons.close))
                                ]),
                                Text(t('识别 ${imported.length} 词，请取消标题或误识别的词。',
                                    '${imported.length} words found. Deselect unwanted words.')),
                                const SizedBox(height: 16),
                                TextField(
                                    controller: name,
                                    decoration: InputDecoration(
                                        labelText: t('计划名称', 'Plan name'))),
                                const SizedBox(height: 14),
                                TextField(
                                    controller: daily,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => update(() {}),
                                    decoration: InputDecoration(
                                        labelText: t('每日新词（1–100）',
                                            'Daily new words (1–100)'))),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: Text(t(
                                        '已选 ${selected.length} 词 · 预计 ${(selected.length / (int.tryParse(daily.text) ?? 1).clamp(1, 100)).ceil()} 天',
                                        '${selected.length} selected · ${(selected.length / (int.tryParse(daily.text) ?? 1).clamp(1, 100)).ceil()} days'))),
                                SizedBox(
                                    height:
                                        MediaQuery.sizeOf(context).height * .30,
                                    child: ListView.builder(
                                        shrinkWrap: true,
                                        itemCount: imported.length,
                                        itemBuilder: (context, i) {
                                          final w = imported[i];
                                          return CheckboxListTile(
                                              value: selected
                                                  .contains(wordKey(w.word)),
                                              title: Text(w.word),
                                              subtitle: Text(w.meaning,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis),
                                              onChanged: (value) => update(() {
                                                    if (value == true) {
                                                      selected
                                                          .add(wordKey(w.word));
                                                    } else {
                                                      selected.remove(
                                                          wordKey(w.word));
                                                    }
                                                  }));
                                        })),
                                const SizedBox(height: 15),
                                FilledButton(
                                    onPressed: () {
                                      final count = int.tryParse(daily.text);
                                      if (count == null ||
                                          count < 1 ||
                                          count > 100 ||
                                          selected.isEmpty ||
                                          name.text.trim().isEmpty) {
                                        message(t('请填写计划名，选择词汇，并设置 1–100 词。',
                                            'Choose words, a plan name and a goal from 1 to 100.'));
                                        return;
                                      }
                                      s.addPlan(
                                          name.text.trim(),
                                          imported
                                              .where((w) => selected
                                                  .contains(wordKey(w.word)))
                                              .toList(),
                                          count);
                                      Navigator.pop(context);
                                      changeList('today');
                                      setState(() => page = 0);
                                    },
                                    child: Text(t('创建学习计划', 'Create plan')))
                              ])))))));
      name.dispose();
      daily.dispose();
    } catch (e) {
      message(e);
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> handwrite(Word w) async {
    FocusScope.of(context).unfocus();
    await stopAudio();
    if (!mounted) return;
    final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => InkDialog(
            store: s,
            word: w,
            noteKey:
                '${s.today}-${s.active?.id ?? 'mistakes'}-$list-${wordKey(w.word)}'));
    if (result != null && mounted) {
      controller(w).text = result;
      setState(() => grades.remove(wordKey(w.word)));
    }
  }

  Future<void> wordCard(String word) async {
    await stopAudio();
    if (!mounted) return;
    await showDialog(
        context: context,
        builder: (context) => WordCardDialog(store: s, word: word));
    if (mounted) setState(() {});
  }
}
