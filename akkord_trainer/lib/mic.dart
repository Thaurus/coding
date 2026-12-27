import 'dart:typed_data';

import 'package:record/record.dart';

import 'chord_detector.dart';

/// Tonquelle für die Erkennung; in Tests durch eine Attrappe ersetzt.
abstract class AudioInput {
  /// Liefert 16-bit-PCM oder null, wenn die Mikrofon-Berechtigung fehlt.
  Future<Stream<Uint8List>?> start();
  Future<void> stop();
  Future<void> dispose();
}

class MicInput implements AudioInput {
  final _recorder = AudioRecorder();

  @override
  Future<Stream<Uint8List>?> start() async {
    if (!await _recorder.hasPermission()) return null;
    return _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: ChordAnalyzer.sampleRate,
        numChannels: 1,
        audioInterruption: AudioInterruptionMode.pauseResume,
        // Android garantiert für diese Quelle keinen automatischen Pegel; die
        // Sprachoptimierung anderer Quellen würde Akkorde verfälschen.
        androidConfig: AndroidRecordConfig(
          audioSource: AndroidAudioSource.voiceRecognition,
        ),
      ),
    );
  }

  @override
  Future<void> stop() => _recorder.stop();

  @override
  Future<void> dispose() => _recorder.dispose();
}
