import 'dart:typed_data';

import 'package:akkord_trainer/chord_detector.dart';
import 'package:akkord_trainer/chords.dart';
import 'package:flutter_test/flutter_test.dart';

import 'synth.dart';

bool detects(List<int> notes, Chord target) {
  final matcher = ChordMatcher();
  return ChordAnalyzer()
      .addBytes(synth(notes))
      .any((a) => matcher.add(a, target, Strictness.normal));
}

void main() {
  for (final instrument in Instrument.values) {
    test('${instrument.name}: erkennt Einstiegsakkorde, lehnt andere ab', () {
      final chords = chordsFor(instrument, Level.beginner);
      for (final played in chords) {
        final notes = instrument == Instrument.guitar
            ? played.guitarShape.midiNotes
            : played.pianoNotes;
        final accepted = [
          for (final target in chords)
            if (detects(notes, target)) target,
        ];
        expect(accepted, [played], reason: 'gespielt: $played');
      }
    });
  }

  test('Umkehrung zählt, Einzelton und Quinte nicht', () {
    const c = Chord(0, Quality.major);
    expect(detects([52, 55, 60], c), isTrue);
    expect(detects([60], c), isFalse);
    expect(detects([60, 67], c), isFalse);
  });

  test('Stille ergibt nichts', () {
    final result = ChordAnalyzer().addBytes(Uint8List(32000));
    expect(result, hasLength(10));
    expect(result.every((a) => a.isSilent), isTrue);
  });

  test('ungerade Paketgrößen ändern das Ergebnis nicht', () {
    final audio = synth([60, 64, 67]);
    final whole = ChordAnalyzer().addBytes(audio);
    final analyzer = ChordAnalyzer();
    final pieces = [
      for (var i = 0; i < audio.length; i += 777)
        ...analyzer.addBytes(
          audio.sublist(i, (i + 777).clamp(0, audio.length)),
        ),
    ];
    expect(pieces.last.tones, whole.last.tones);
  });
}
