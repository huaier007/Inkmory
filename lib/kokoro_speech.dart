import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:piper_phonemize/piper_phonemize.dart' as piper;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// One background model, shared by dictation and all word cards.
class KokoroSpeech {
  static final instance = KokoroSpeech();
  static const channel = MethodChannel('inkmory/services');
  Future<void>? _ready;
  SendPort? _worker;
  late String _directory;
  int _generation = 0;
  Future<void> _initialize() async {
    final paths = await channel.invokeMapMethod<String, dynamic>('speechPaths');
    _directory = paths!['model'] as String;
    for (final name in ['model.int8.onnx', 'voices.bin', 'tokens.txt']) {
      final file = File('$_directory/$name');
      if (!await file.exists()) {
        final bytes = await rootBundle.load('assets/kokoro/$name');
        final pending = File('${file.path}.pending');
        await pending.writeAsBytes(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
            flush: true);
        await pending.rename(file.path);
      }
    }
    // Load the matching inference runtime before the phonemizer's native code.
    sherpa.initBindings();
    await piper.initBindingsAsync();
    piper.PiperPhonemize.initialize(await piper.extractEspeakNgData());
    final response = ReceivePort();
    await Isolate.spawn(_synthesizeWorker, [_directory, response.sendPort]);
    final result = await response.first.timeout(const Duration(minutes: 2));
    response.close();
    if (result is! SendPort) throw StateError('Kokoro 初始化失败：$result');
    _worker = result;
  }

  Future<void> speak(String text, String accent) async {
    final generation = ++_generation;
    try {
      await (_ready ??= _initialize());
    } catch (_) {
      _ready = null;
      rethrow;
    }
    if (generation != _generation) return;
    final british = accent == 'en-GB';
    final key = sha256
        .convert(utf8.encode('kokoro-v019-speed09-$accent-$text'))
        .toString();
    final paths = await channel.invokeMapMethod<String, dynamic>('speechPaths');
    final output = '${paths!['cache']}/$key.wav';
    if (!await File(output).exists()) {
      final phonemes =
          piper.PiperPhonemize.phonemize(text, voice: british ? 'en' : 'en-us');
      final response = ReceivePort();
      _worker!.send([phonemes, british ? 7 : 1, output, response.sendPort]);
      final error = await response.first.timeout(const Duration(minutes: 2));
      response.close();
      if (error != null) throw StateError('语音合成失败：$error');
    }
    if (generation != _generation) return;
    await channel.invokeMethod('playSpeechFile', {'path': output});
  }

  Future<void> stop() async {
    _generation++;
    await channel.invokeMethod('stopSpeak');
  }
}

@pragma('vm:entry-point')
void _synthesizeWorker(List<dynamic> args) {
  final directory = args[0] as String, ready = args[1] as SendPort;
  try {
    sherpa.initBindings();
    final tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
            kokoro: sherpa.OfflineTtsKokoroModelConfig(
                model: '$directory/model.int8.onnx',
                voices: '$directory/voices.bin',
                tokens: '$directory/tokens.txt'),
            numThreads: 2)));
    if (tts.numSpeakers != 11) {
      tts.free();
      throw StateError('Kokoro voice mapping requires 11 speakers');
    }
    final requests = ReceivePort();
    ready.send(requests.sendPort);
    requests.listen((dynamic value) {
      final m = value as List;
      final reply = m[3] as SendPort;
      try {
        final audio = tts.generateWithConfig(
            text: '',
            config: sherpa.OfflineTtsGenerationConfig(
                sid: m[1] as int,
                speed: .9,
                phonemeCodepoints:
                    (m[0] as List).map((s) => List<int>.from(s)).toList()));
        if (audio.samples.isEmpty) throw StateError('模型未生成音频');
        final output = m[2] as String;
        sherpa.writeWave(
            filename: '$output.pending',
            samples: audio.samples,
            sampleRate: audio.sampleRate);
        File('$output.pending').renameSync(output);
        reply.send(null);
      } catch (e) {
        reply.send(e.toString());
      }
    });
  } catch (e) {
    ready.send(e.toString());
  }
}
