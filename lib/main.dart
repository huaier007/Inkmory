import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const InkmoryApp());

class InkmoryApp extends StatelessWidget {
  const InkmoryApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Inkmory',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff385e72),
      useMaterial3: true,
    ),
    home: const StudyPage(),
  );
}

class StudyPage extends StatefulWidget {
  const StudyPage({super.key});
  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  static const channel = MethodChannel('inkmory/services');
  List<Map<String, dynamic>> tasks = [];
  Map<String, dynamic>? current;
  bool busy = false, erasing = false, answered = false;
  String message = '正在加载每日任务…';

  @override
  void initState() {
    super.initState();
    loadTasks();
  }

  Future<dynamic> command(String name, [Map<String, dynamic>? args]) async {
    try {
      return await channel.invokeMethod<dynamic>(name, args);
    } on PlatformException catch (e) {
      if (mounted) setState(() => message = e.message ?? '操作失败');
    }
    return null;
  }

  Future<void> loadTasks() async {
    final rows = await command('tasks') as List<dynamic>?;
    if (!mounted || rows == null) return;
    setState(() {
      tasks = rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
      current = tasks.isEmpty ? null : tasks.first;
      answered = false;
      message = current == null ? '今日任务已完成，明天继续复习。' : '听发音后，用触控笔写出单词。';
    });
  }

  Future<void> check() async {
    if (current == null || busy || answered) return;
    final word = current!;
    setState(() {
      busy = true;
      message = '正在识别，首次使用需要下载英语模型…';
    });
    try {
      final candidates = await command('recognize') as List<dynamic>?;
      if (!mounted || candidates == null) return;
      if (candidates.isEmpty) {
        setState(() => message = '未识别到文字，请重新书写。');
        return;
      }
      final text = candidates.first.toString().trim();
      final correct =
          text.toLowerCase() == word['word'].toString().toLowerCase();
      // Only the top candidate is graded, so lower-ranked guesses cannot hide mistakes.
      await channel.invokeMethod<void>('answer', {
        'id': word['id'],
        'correct': correct,
      });
      if (mounted)
        setState(() {
          answered = true;
          message = correct
              ? '✓ 拼写正确：$text'
              : '识别为 $text，正确拼写：${word['word']}，已加入错词本。';
        });
    } on PlatformException catch (e) {
      if (mounted) setState(() => message = e.message ?? '保存学习结果失败');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> next() async {
    await command('clear');
    await loadTasks();
  }

  Future<void> mistakes() async {
    final rows = await command('mistakes') as List<dynamic>?;
    if (!mounted || rows == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('错词本'),
        content: SizedBox(
          width: 420,
          child: rows.isEmpty
              ? const Text('暂无错词')
              : ListView(
                  shrinkWrap: true,
                  children: rows
                      .map(
                        (r) => ListTile(
                          title: Text('${r['word']} · ${r['meaning']}'),
                          subtitle: Text('错误 ${r['mistakes']} 次'),
                          onTap: () {
                            Navigator.pop(context);
                            command('clear');
                            setState(() {
                              current = Map<String, dynamic>.from(r as Map);
                              answered = false;
                              message = '错词复习';
                            });
                          },
                        ),
                      )
                      .toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Inkmory · 听写练习'),
      actions: [
        TextButton(
          onPressed: busy ? null : loadTasks,
          child: Text('每日任务 (${tasks.length})'),
        ),
        TextButton(onPressed: busy ? null : mistakes, child: const Text('错词本')),
      ],
    ),
    body: Column(
      children: [
        ListTile(
          title: Text(current?['meaning']?.toString() ?? '今日学习已完成'),
          subtitle: Text(message),
          trailing: IconButton(
            tooltip: '播放发音',
            onPressed: current == null || busy
                ? null
                : () => command('speak', {'word': current!['word']}),
            icon: const Icon(Icons.volume_up),
          ),
        ),
        Expanded(
          child: AbsorbPointer(
            absorbing: busy || answered,
            child: const AndroidView(viewType: 'inkmory/canvas'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton(
                onPressed: busy || answered ? null : () => command('undo'),
                child: const Text('撤销'),
              ),
              OutlinedButton(
                onPressed: busy || answered
                    ? null
                    : () {
                        setState(() => erasing = !erasing);
                        command('eraser', {'enabled': erasing});
                      },
                child: Text(erasing ? '切换画笔' : '橡皮擦'),
              ),
              OutlinedButton(
                onPressed: busy || answered ? null : () => command('clear'),
                child: const Text('清空'),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => command('save'),
                child: const Text('保存笔记'),
              ),
              FilledButton(
                onPressed: current == null || busy || answered ? null : check,
                child: Text(busy ? '识别中…' : '识别并检查'),
              ),
              FilledButton.tonal(
                onPressed: !answered || busy ? null : next,
                child: const Text('下一词'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
