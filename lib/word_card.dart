// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';

class WordCardDialog extends StatefulWidget {
  final StudyStore store;
  final String word;
  const WordCardDialog({super.key, required this.store, required this.word});
  @override
  State<WordCardDialog> createState() => _WordCardState();
}

class _WordCardState extends State<WordCardDialog> {
  StudyStore get s => widget.store;
  String t(String zh, String en) => s.tr(zh, en);
  late String selected = widget.word, accent = s.accent;
  Json? result;
  String? error, audioError;
  bool speaking = false;
  int request = 0;
  final scroll = ScrollController();
  final List<String> history = [];
  Future<void> pronounce(String text) async {
    if (speaking) return;
    setState(() {
      speaking = true;
      audioError = null;
    });
    try {
      await s.service.speak(text, accent);
    } catch (e) {
      if (mounted) setState(() => audioError = e.toString());
    } finally {
      if (mounted) setState(() => speaking = false);
    }
  }

  Widget inflections(Word entry) {
    final labels = {
      'p': t('过去式', 'Past'),
      'd': t('过去分词', 'Past participle'),
      'i': t('现在分词', 'Present participle'),
      '3': t('三单', 'Third-person'),
      's': t('复数', 'Plural'),
      'r': t('比较级', 'Comparative'),
      't': t('最高级', 'Superlative')
    };
    final items = (entry.data['exchange'] ?? '').toString().split('/').where(
        (x) => x.contains(':') && !x.startsWith('0:') && !x.startsWith('1:'));
    return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: items.map((x) {
          final i = x.indexOf(':');
          final word = x.substring(i + 1);
          return ActionChip(
              label: Text(
                  '${labels[x.substring(0, i)] ?? x.substring(0, i)} · $word'),
              onPressed: () => load(word));
        }).toList());
  }

  @override
  void initState() {
    super.initState();
    load(selected);
  }

  @override
  void dispose() {
    request++;
    s.service.stop().catchError((_) {});
    scroll.dispose();
    super.dispose();
  }

  Future<void> load(String word) async {
    if (result != null && wordKey(word) != wordKey(selected))
      history.add(selected);
    final ticket = ++request;
    s.service.stop().catchError((_) {});
    setState(() {
      result = null;
      error = null;
      audioError = null;
      selected = word;
    });
    try {
      final data = await s.service.detail(word);
      if (mounted && ticket == request) {
        setState(() => result = data);
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    } catch (e) {
      if (mounted && ticket == request) setState(() => error = e.toString());
    }
  }

  Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(height: 1),
        const SizedBox(height: 17),
        Text(title,
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        child
      ]));
  @override
  Widget build(BuildContext context) {
    final entry = result == null
        ? null
        : Word.fromJson(Map<String, dynamic>.from(result!['entry']));
    final extra =
        Map<String, dynamic>.from(s.supplements[wordKey(selected)] ?? {});
    final lemmas = (result?['lemmas'] as List? ?? [])
        .map((e) => Word.fromJson(Map<String, dynamic>.from(e)))
        .where((w) => wordKey(w.word) != wordKey(selected))
        .toList();
    return Dialog(
        child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: 600,
                maxHeight: MediaQuery.sizeOf(context).height * .9),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
                  child: Row(children: [
                    if (history.isNotEmpty)
                      IconButton(
                          tooltip: t('返回上一个单词', 'Previous word'),
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () {
                            final previous = history.removeLast();
                            result = null;
                            load(previous);
                          }),
                    Expanded(
                        child: Text(t('单词卡', 'Word card'),
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant))),
                    IconButton(
                        tooltip: t('复制单词和释义', 'Copy word and meaning'),
                        onPressed: result == null
                            ? null
                            : () async {
                                final data =
                                    Map<String, dynamic>.from(result!['entry']);
                                await Clipboard.setData(ClipboardData(
                                    text:
                                        '${data['word']}\n${dictionaryText(data['translation'])}'));
                                if (mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(t('已复制', 'Copied'))));
                              },
                        icon: const Icon(Icons.copy_outlined)),
                    IconButton(
                        key: const ValueKey('close-word-card'),
                        tooltip: t('关闭', 'Close'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close))
                  ])),
              const Divider(height: 1),
              Flexible(
                  child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(25, 20, 25, 26),
                      child: result == null
                          ? Padding(
                              padding: const EdgeInsets.all(25),
                              child: error == null
                                  ? const CircularProgressIndicator()
                                  : Column(children: [
                                      Text(error!),
                                      TextButton(
                                          onPressed: () => load(selected),
                                          child: Text(t('重试', 'Retry')))
                                    ]))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                            child: Text(entry!.word,
                                                style: const TextStyle(
                                                    fontSize: 32,
                                                    fontFamily: 'serif'))),
                                        const SizedBox(width: 12),
                                        OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                                backgroundColor: s.familiar
                                                        .containsKey(
                                                            wordKey(entry.word))
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                    : null,
                                                foregroundColor: s.familiar
                                                        .containsKey(
                                                            wordKey(entry.word))
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .onPrimary
                                                    : null),
                                            key:
                                                const ValueKey('card-familiar'),
                                            onPressed: () {
                                              s.toggleFamiliar(entry);
                                              setState(() {});
                                            },
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (s.familiar.containsKey(
                                                      wordKey(entry.word))) ...[
                                                    const Icon(Icons.check,
                                                        size: 18),
                                                    const SizedBox(width: 6)
                                                  ],
                                                  Text(s.familiar.containsKey(
                                                          wordKey(entry.word))
                                                      ? t('移出熟词本',
                                                          'Remove from familiar')
                                                      : t('加入熟词本',
                                                          'Add to familiar'))
                                                ]))
                                      ]),
                                  const SizedBox(height: 10),
                                  Text(
                                      entry.phonetic.isEmpty
                                          ? t('音标暂缺', 'No phonetic')
                                          : '/${entry.phonetic}/',
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant)),
                                  if ((entry.data['tag'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                            (entry.data['tag'] as String)
                                                .toUpperCase(),
                                            style:
                                                const TextStyle(fontSize: 11))),
                                  const SizedBox(height: 16),
                                  Wrap(
                                      spacing: 9,
                                      runSpacing: 9,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        ChoiceChip(
                                            label: Text(t('英式', 'British')),
                                            selected: accent == 'en-GB',
                                            onSelected: (_) {
                                              s.service
                                                  .stop()
                                                  .catchError((_) {});
                                              setState(() => accent = 'en-GB');
                                            }),
                                        ChoiceChip(
                                            label: Text(t('美式', 'American')),
                                            selected: accent == 'en-US',
                                            onSelected: (_) {
                                              s.service
                                                  .stop()
                                                  .catchError((_) {});
                                              setState(() => accent = 'en-US');
                                            }),
                                        IconButton(
                                            tooltip: t('播放发音', 'Pronounce'),
                                            onPressed: speaking
                                                ? null
                                                : () async {
                                                    setState(() {
                                                      speaking = true;
                                                      audioError = null;
                                                    });
                                                    try {
                                                      await s.service.speak(
                                                          entry.word, accent);
                                                    } catch (e) {
                                                      if (mounted)
                                                        setState(() =>
                                                            audioError =
                                                                e.toString());
                                                    } finally {
                                                      if (mounted)
                                                        setState(() =>
                                                            speaking = false);
                                                    }
                                                  },
                                            icon: Icon(speaking
                                                ? Icons.graphic_eq
                                                : Icons.volume_up_outlined))
                                      ]),
                                  if (audioError != null)
                                    Text(audioError!,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error)),
                                  section(
                                      t('释义', 'Meaning'),
                                      Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            SelectableText(entry.meaning,
                                                style: const TextStyle(
                                                    height: 1.8)),
                                            if (dictionaryText(
                                                    entry.data['definition'])
                                                .isNotEmpty)
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 13),
                                                  child: SelectableText(
                                                      dictionaryText(entry
                                                          .data['definition']),
                                                      style: TextStyle(
                                                          fontSize: 13,
                                                          height: 1.7,
                                                          color: Theme.of(
                                                                  context)
                                                              .colorScheme
                                                              .onSurfaceVariant)))
                                          ])),
                                  if (lemmas.isNotEmpty)
                                    section(
                                        t('词干／原形', 'Lemma / base form'),
                                        Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: lemmas
                                                .map((w) => ActionChip(
                                                    label: Text(w.word),
                                                    onPressed: () =>
                                                        load(w.word)))
                                                .toList())),
                                  if ((entry.data['exchange'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    section(t('词形变化', 'Inflections'),
                                        inflections(entry)),
                                  section(
                                      t('常见搭配', 'Collocations'),
                                      extra['collocations'] == null
                                          ? Text(t('此词暂无补充搭配。',
                                              'No supplementary collocations yet.'))
                                          : Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: (extra['collocations']
                                                      as List)
                                                  .map((pair) => Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              bottom: 12),
                                                      child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(pair['text'],
                                                                style: const TextStyle(
                                                                    fontSize:
                                                                        16,
                                                                    fontFamily:
                                                                        'serif')),
                                                            Text(
                                                                pair[
                                                                    'translation'],
                                                                style: TextStyle(
                                                                    fontSize:
                                                                        13,
                                                                    color: Theme.of(
                                                                            context)
                                                                        .colorScheme
                                                                        .onSurfaceVariant))
                                                          ])))
                                                  .toList())),
                                  section(
                                      t('例句', 'Example'),
                                      Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (extra['example'] != null)
                                              TextButton.icon(
                                                  onPressed: speaking
                                                      ? null
                                                      : () => pronounce(
                                                          extra['example']
                                                              .toString()),
                                                  icon: const Icon(
                                                      Icons.volume_up_outlined,
                                                      size: 18),
                                                  label: Text(t(
                                                      '朗读例句', 'Read example'))),
                                            SelectableText(
                                                extra['example'] ??
                                                    t('此词暂无补充例句。',
                                                        'No supplementary example yet.'),
                                                style: const TextStyle(
                                                    height: 1.7)),
                                            if (extra['translation'] != null)
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 7),
                                                  child: Text(
                                                      extra['translation'],
                                                      style: TextStyle(
                                                          fontSize: 13,
                                                          color: Theme.of(
                                                                  context)
                                                              .colorScheme
                                                              .onSurfaceVariant)))
                                          ])),
                                  ...[
                                    'synonyms',
                                    'antonyms'
                                  ].map((type) => section(
                                      type == 'synonyms'
                                          ? t('近义词', 'Synonyms')
                                          : t('反义词', 'Antonyms'),
                                      Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (extra['sense'] != null)
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 10),
                                                  child: Text(
                                                      '${t('所示词义', 'Sense')}: ${extra['sense']}',
                                                      style: const TextStyle(
                                                          fontSize: 12))),
                                            if (extra[type] == null ||
                                                (extra[type] as List).isEmpty)
                                              Text(t('此词义暂无补充记录。',
                                                  'No supplementary entry for this sense.'))
                                            else
                                              Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: (extra[type]
                                                          as List)
                                                      .map((item) => ActionChip(
                                                          label: Text(
                                                              '${item['word']} · ${item['meaning']}'),
                                                          onPressed: () => load(
                                                              item['word'])))
                                                      .toList())
                                          ]))),
                                  section(
                                      t('数据来源', 'Sources'),
                                      Text(
                                          t('ECDICT · MIT：音标、释义、词形。搭配、例句和近反义词为生成学习内容，未覆盖的词会明确提示缺失。词典音标以英式为主，口音选择只影响语音。',
                                              'ECDICT · MIT: phonetics, definitions and inflections. Collocations, examples and word relationships are generated learning content; missing content is indicated. Accent selection affects speech only.'),
                                          style: TextStyle(
                                              fontSize: 11,
                                              height: 1.7,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant)))
                                ])))
            ])));
  }
}
