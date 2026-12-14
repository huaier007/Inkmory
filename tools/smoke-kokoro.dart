import 'dart:io';
import 'dart:ffi';
import 'dart:isolate';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:piper_phonemize/piper_phonemize.dart' as piper;

Future<void> main() async {
  final package = await Isolate.resolvePackageUri(
      Uri.parse('package:sherpa_onnx_windows/placeholder.dart'));
  if (package == null) throw StateError('Windows sherpa package missing');
  final base = File.fromUri(package).parent.parent.path;
  DynamicLibrary.open('$base/windows/x64/onnxruntime.dll');
  sherpa.initBindings('$base/windows/x64');
  await piper.initBindingsAsync();
  final p = await Isolate.resolvePackageUri(
      Uri.parse('package:piper_phonemize/piper_phonemize.dart'));
  piper.PiperPhonemize.initialize(
      '${File.fromUri(p!).parent.parent.path}/espeak-ng-data');
  final tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
          kokoro: const sherpa.OfflineTtsKokoroModelConfig(
              model: 'assets/kokoro/model.int8.onnx',
              voices: 'assets/kokoro/voices.bin',
              tokens: 'assets/kokoro/tokens.txt'),
          numThreads: 2)));
  if (tts.numSpeakers != 11)
    throw StateError('Wrong voice count: ${tts.numSpeakers}');
  try {
    for (final entry in {'en-us': 1, 'en': 7}.entries) {
      final phones = piper.PiperPhonemize.phonemize('water', voice: entry.key);
      print('Before synthesis ${entry.key}: $phones');
      final audio = tts.generateWithConfig(
          text: '',
          config: sherpa.OfflineTtsGenerationConfig(
              sid: entry.value, speed: .9, phonemeCodepoints: phones));
      if (audio.samples.isEmpty) throw StateError('Empty audio');
      sherpa.writeWave(
          filename: 'build/kokoro-${entry.key}.wav',
          samples: audio.samples,
          sampleRate: audio.sampleRate);
      print(
          '${entry.key}: ${audio.samples.length} samples at ${audio.sampleRate} Hz; phones=$phones');
    }
  } finally {
    tts.free();
  }
}
