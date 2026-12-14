// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';

class InkDialog extends StatefulWidget {
  final StudyStore store;
  final Word word;
  final String noteKey;
  const InkDialog(
      {super.key,
      required this.store,
      required this.word,
      required this.noteKey});
  @override
  State<InkDialog> createState() => _InkState();
}

class _InkState extends State<InkDialog> {
  bool eraser = false, busy = false;
  String status = '';
  StudyStore get s => widget.store;
  String t(String zh, String en) => s.tr(zh, en);
  Future<void> recognize() async {
    setState(() => busy = true);
    try {
      final result = await s.service.call<List>('recognize');
      if (!mounted) return;
      if (result == null || result.isEmpty) {
        setState(() =>
            status = t('未识别到文字，请重新书写。', 'No text recognized. Try again.'));
        return;
      }
      Navigator.pop(context, result.first.toString().trim());
    } catch (e) {
      if (mounted)
        setState(() => status =
            e is PlatformException ? e.message ?? e.code : e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
      alignment: Alignment.bottomCenter,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SizedBox(
          width: 1000,
          height: MediaQuery.sizeOf(context).height / 3,
          child: Column(children: [
            Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Row(children: [
                  Expanded(
                      child: Text(
                          widget.word.meaning.split('\n').take(2).join(' '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis)),
                  IconButton(
                      onPressed: busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close))
                ])),
            Expanded(
                child: AbsorbPointer(
                    absorbing: busy,
                    child: AndroidView(
                        viewType: 'inkmory/canvas',
                        creationParams: {
                          'noteKey': widget.noteKey,
                          'paperColor':
                              Theme.of(context).colorScheme.surface.toARGB32(),
                          'inkColor': Theme.of(context)
                              .colorScheme
                              .onSurface
                              .toARGB32(),
                          'gridColor': Theme.of(context)
                              .colorScheme
                              .outlineVariant
                              .toARGB32()
                        },
                        creationParamsCodec: const StandardMessageCodec()))),
            if (status.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(status, maxLines: 3)),
            Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Wrap(spacing: 10, runSpacing: 8, children: [
                  OutlinedButton(
                      onPressed: busy ? null : () => s.service.call('undo'),
                      child: Text(t('撤销', 'Undo'))),
                  OutlinedButton(
                      onPressed: busy
                          ? null
                          : () {
                              setState(() => eraser = !eraser);
                              s.service.call('eraser', {'enabled': eraser});
                            },
                      child:
                          Text(eraser ? t('画笔', 'Pen') : t('橡皮擦', 'Eraser'))),
                  OutlinedButton(
                      onPressed: busy ? null : () => s.service.call('clear'),
                      child: Text(t('清空', 'Clear'))),
                  FilledButton(
                      onPressed: busy ? null : recognize,
                      child: Text(busy
                          ? t('识别中…', 'Recognizing…')
                          : t('识别并填入', 'Recognize & insert')))
                ]))
          ])));
}
