import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'chords.dart';

/// Merkt sich, wie schnell jeder Akkord sitzt, und die Bestwerte auf Zeit.
class Progress {
  Progress([Map<String, double>? seconds, Map<String, int>? best])
    : _seconds = seconds ?? {},
      _best = best ?? {};

  static const _maxSeconds = 30.0;

  final Map<String, double> _seconds;
  final Map<String, int> _best;

  static Future<Progress> load() async {
    final p = await SharedPreferences.getInstance();
    final seconds = jsonDecode(p.getString('seconds') ?? '{}') as Map;
    final best = jsonDecode(p.getString('best') ?? '{}') as Map;
    return Progress(
      {
        for (final e in seconds.entries)
          e.key as String: (e.value as num).toDouble(),
      },
      {for (final e in best.entries) e.key as String: e.value as int},
    );
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('seconds', jsonEncode(_seconds));
    await p.setString('best', jsonEncode(_best));
  }

  String _key(Instrument instrument, Chord chord) =>
      '${instrument.name}/$chord';

  /// Durchschnittliche Zeit bis zum richtigen Akkord, neuere Versuche zählen
  /// stärker. Null, wenn noch nie gespielt.
  double? secondsFor(Instrument instrument, Chord chord) =>
      _seconds[_key(instrument, chord)];

  void record(Instrument instrument, Chord chord, Duration time) {
    final value = (time.inMilliseconds / 1000).clamp(0.0, _maxSeconds);
    _seconds.update(
      _key(instrument, chord),
      (old) => old * 0.7 + value * 0.3,
      ifAbsent: () => value,
    );
    _save();
  }

  void recordSkip(Instrument instrument, Chord chord) =>
      record(instrument, chord, const Duration(seconds: 15));

  /// Gespielte Akkorde, langsamste zuerst.
  List<(Chord, double)> ranking(Instrument instrument) => [
    for (final q in Quality.values)
      for (var r = 0; r < 12; r++)
        if (secondsFor(instrument, Chord(r, q)) case final s?) (Chord(r, q), s),
  ]..sort((a, b) => b.$2.compareTo(a.$2));

  /// Das langsamste Drittel der schon gespielten [chords].
  Set<Chord> weakest(Instrument instrument, List<Chord> chords) {
    final known = ranking(instrument).map((e) => e.$1).where(chords.contains);
    return known.take(known.length ~/ 3).toSet();
  }

  int bestFor(Instrument instrument, Level level) =>
      _best['${instrument.name}/${level.name}'] ?? 0;

  /// Liefert true bei neuem Bestwert.
  bool recordRound(Instrument instrument, Level level, int solved) {
    if (solved <= bestFor(instrument, level)) return false;
    _best['${instrument.name}/${level.name}'] = solved;
    _save();
    return true;
  }
}
