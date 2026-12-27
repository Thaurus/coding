// Misst die Erkennung mit echten Einzelton-Aufnahmen (16 kHz, s16le, mono).
//   dart run tool/eval.dart <ordner> piano guitar-acoustic   mit <ordner>/{piano,guitar-*}/pcm/C4.raw
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:akkord_trainer/chord_detector.dart';
import 'package:akkord_trainer/chords.dart';

const names = ['C', 'Cs', 'D', 'Ds', 'E', 'F', 'Fs', 'G', 'Gs', 'A', 'As', 'B'];
final rnd = Random(1);

Map<int, Int16List> load(String dir) => {
  for (final f in Directory(dir).listSync().whereType<File>())
    () {
      final m = RegExp(r'([A-G]s?)(\d)\.raw$').firstMatch(f.path)!;
      return names.indexOf(m[1]!) + 12 * (int.parse(m[2]!) + 1);
    }(): Int16List.sublistView(
      f.readAsBytesSync(),
    ),
};

/// Mischt Noten zu 2,5 s Klang: versetzt angeschlagen, verstimmt, mit Rauschen
/// und dem schwachen Bass eines Handymikrofons.
List<Analysis> play(Map<int, Int16List> s, List<int> notes, double noise) {
  final mix = Float64List(40000);
  var start = 3000;
  final tuning = (rnd.nextDouble() - 0.5) * 0.3;
  for (final n in notes) {
    final src = s.keys.reduce((a, b) => (a - n).abs() <= (b - n).abs() ? a : b);
    final step = pow(2, (n - src + tuning + (rnd.nextDouble() - .5) * .1) / 12);
    final gain = 0.5 + rnd.nextDouble() * 0.5;
    for (var i = start; i < mix.length; i++) {
      final p = (i - start) * step, k = p.floor();
      if (k + 1 >= s[src]!.length) break;
      mix[i] += gain * (s[src]![k] * (1 - (p - k)) + s[src]![k + 1] * (p - k));
    }
    start += 150 + rnd.nextInt(300);
  }
  var low = 0.0, peak = 1.0;
  for (var i = 0; i < mix.length; i++) {
    low += 0.055 * (mix[i] - low); // Hochpass ~140 Hz
    mix[i] -= low;
    peak = max(peak, mix[i].abs());
  }
  final out = Int16List(mix.length);
  for (var i = 0; i < mix.length; i++) {
    final v = mix[i] / peak * 0.2 + (rnd.nextDouble() * 2 - 1) * noise;
    out[i] = (v * 32767).round().clamp(-32768, 32767);
  }
  return ChordAnalyzer().addBytes(Uint8List.sublistView(out));
}

bool accepted(List<Analysis> a, Chord c, Strictness s) {
  final m = ChordMatcher();
  return a.any((x) => m.add(x, c, s));
}

void main(List<String> args) {
  for (final set in args.skip(1)) {
    final samples = load('${args[0]}/$set/pcm');
    final inst = set == 'piano' ? Instrument.piano : Instrument.guitar;
    List<int> notes(Chord c) =>
        inst == Instrument.piano ? c.pianoNotes : c.guitarShape.midiNotes;
    for (final noise in [0.002, 0.01]) {
      for (final level in Level.values) {
        final chords = chordsFor(inst, level);
        final takes = [
          for (final c in chords)
            for (var i = 0; i < 2; i++) (c, play(samples, notes(c), noise)),
        ];
        final singles = [
          for (final c in chords) (c, play(samples, [notes(c)[0]], noise)),
        ];
        final dyads = [
          for (final c in chords)
            (c, play(samples, [notes(c)[0], notes(c)[0] + 7], noise)),
        ];
        final line = StringBuffer('$set rauschen=$noise ${level.name}:');
        for (final s in Strictness.values) {
          final missed = [
            for (final (c, a) in takes)
              if (!accepted(a, c, s)) c,
          ];
          final wrong = <String, int>{};
          var pairs = 0;
          for (final (c, a) in takes) {
            for (final t in chords) {
              if (t == c) continue;
              pairs++;
              if (accepted(a, t, s)) {
                wrong.update('$c→$t', (v) => v + 1, ifAbsent: () => 1);
              }
            }
          }
          int count(List<(Chord, List<Analysis>)> l) =>
              l.where((e) => accepted(e.$2, e.$1, s)).length;
          line.write(
            '\n  ${s.label}: erkannt ${takes.length - missed.length}/${takes.length} $missed'
            ' falsch ${wrong.values.fold(0, (a, b) => a + b)}/$pairs ${wrong.keys.take(6).toList()}'
            ' einzelton ${count(singles)}/${singles.length} quinte ${count(dyads)}/${dyads.length}',
          );
        }
        print(line);
      }
    }
  }
}
