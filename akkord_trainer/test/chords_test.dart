import 'dart:math';

import 'package:akkord_trainer/chords.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jeder Griff enthält genau die Töne seines Akkords', () {
    for (final quality in Quality.values) {
      for (var root = 0; root < 12; root++) {
        final chord = Chord(root, quality);
        for (final notes in [chord.guitarShape.midiNotes, chord.pianoNotes]) {
          final played = notes.map((n) => n % 12).toSet();
          expect(
            chord.pitchClasses.toSet().containsAll(played),
            isTrue,
            reason: '$chord enthält fremde Töne: $played',
          );
          expect(
            played.containsAll(chord.requiredPitchClasses),
            isTrue,
            reason: '$chord fehlen Töne: $played',
          );
        }
        expect(
          chord.guitarShape.midiNotes.first % 12,
          root,
          reason: '$chord: Grundton nicht im Bass',
        );
        expect(chord.pianoNotes.last, lessThan(84));
        final shape = chord.guitarShape;
        for (final f in shape.frets.where((f) => f > 0)) {
          expect(f - shape.firstFret, inInclusiveRange(0, 3), reason: '$chord');
        }
      }
    }
  });

  test('deutsche und internationale Namen', () {
    expect(const Chord(11, Quality.minor).name(german: true), 'Hm');
    expect(const Chord(11, Quality.minor).name(german: false), 'Bm');
    expect(const Chord(10, Quality.major).name(german: true), 'B');
    expect(const Chord(10, Quality.major).name(german: false), 'Bb');
  });

  test('Stapel wiederholt nie direkt und bringt alle Akkorde', () {
    final chords = chordsFor(Instrument.guitar, Level.beginner);
    final deck = ChordDeck(chords, random: Random(3));
    final drawn = [for (var i = 0; i < chords.length * 50; i++) deck.next()];
    expect(drawn.take(chords.length).toSet(), chords.toSet());
    for (var i = 1; i < drawn.length; i++) {
      expect(drawn[i], isNot(drawn[i - 1]));
    }
  });

  test('Töne sind passend zum Akkord geschrieben', () {
    String tones(int root, Quality q) {
      final chord = Chord(root, q);
      return chord.pitchClasses
          .map((pc) => chord.toneName(pc, german: true))
          .join(' ');
    }

    expect(tones(4, Quality.major), 'E G# H');
    expect(tones(9, Quality.major), 'A C# E');
    expect(tones(0, Quality.minor), 'C Eb G');
    expect(tones(5, Quality.minor), 'F Ab C');
    expect(tones(8, Quality.major), 'Ab C Eb');
    expect(tones(8, Quality.minor), 'G# H D#');
    expect(tones(7, Quality.minor), 'G B D');
  });

  test('schwache Akkorde kommen doppelt so oft', () {
    final chords = chordsFor(Instrument.piano, Level.beginner);
    final deck = ChordDeck(chords, weak: {chords[0]}, random: Random(3));
    final drawn = [for (var i = 0; i < 1000; i++) deck.next()];
    int count(Chord c) => drawn.where((d) => d == c).length;
    expect(count(chords[0]) / count(chords[1]), closeTo(2, 0.1));
  });

  test('Liedfolgen: vier Akkorde, zweimal, ohne direkte Wiederholung', () {
    final deck = ProgressionDeck(Random(5));
    Chord? last;
    for (var song = 0; song < 50; song++) {
      final played = [for (var i = 0; i < 8; i++) deck.next()];
      expect(played.sublist(0, 4), played.sublist(4));
      for (final chord in played) {
        expect(chord, isNot(last));
        last = chord;
      }
    }
  });
}
