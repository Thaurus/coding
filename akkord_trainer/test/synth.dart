import 'dart:math';
import 'dart:typed_data';

import 'package:akkord_trainer/chord_detector.dart';

/// Künstlicher Saitenklang mit Obertönen und Ausklang als 16-bit-PCM.
Uint8List synth(List<int> midiNotes, {double seconds = 1.5}) {
  final random = Random(1);
  final out = Int16List((seconds * ChordAnalyzer.sampleRate).round());
  for (var i = 0; i < out.length; i++) {
    final t = i / ChordAnalyzer.sampleRate;
    var v = (random.nextDouble() - 0.5) * 0.002;
    for (final n in midiNotes) {
      final f = 440 * pow(2, (n - 69) / 12);
      for (var h = 1; h <= 8; h++) {
        v += 0.04 * pow(0.6, h - 1) * exp(-t * h) * sin(2 * pi * f * h * t);
      }
    }
    out[i] = (v * 32767).round();
  }
  return Uint8List.sublistView(out);
}
