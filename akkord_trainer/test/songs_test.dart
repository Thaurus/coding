import 'package:akkord_trainer/songs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jeder Liedakkord ist ein Wechsel und hat eine Textzeile', () {
    for (final song in songs) {
      for (var i = 0; i < song.chords.length; i++) {
        expect(song.lineOf(i), isNonNegative, reason: '${song.title} $i');
        if (i > 0) {
          expect(
            song.chords[i],
            isNot(song.chords[i - 1]),
            reason: '${song.title} $i',
          );
        }
      }
    }
  });

  test('Auftakt, Silbentrennung und Folgezeile', () {
    final song = Song('x', 'A[G]mazing [C]grace\nohne Wechsel\n[Am]Ende');
    expect(song.chords.join(' '), 'G C Am');
    expect(song.lines[0].map((p) => (p.text, p.step)), [
      ('A', -1),
      ('mazing ', 0),
      ('grace', 1),
    ]);
    expect(song.lines[1].single.step, 1);
    expect(song.lines[1].single.startsChord, isFalse);
    expect(song.lineOf(2), 2);
  });
}
