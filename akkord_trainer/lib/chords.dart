import 'dart:math';

enum Instrument { piano, guitar }

enum Level { beginner, triads, sevenths, songs, repertoire }

enum Quality {
  major('', 'Dur', [0, 4, 7]),
  minor('m', 'Moll', [0, 3, 7]),
  dom7('7', 'Septakkord', [0, 4, 7, 10]),
  min7('m7', 'Moll-Septakkord', [0, 3, 7, 10]),
  maj7('maj7', 'Major-Septakkord', [0, 4, 7, 11]);

  const Quality(this.suffix, this.label, this.intervals);

  final String suffix;
  final String label;
  final List<int> intervals;
}

/// Name einer Tonklasse (0 = C). [german] schaltet H/B statt B/Bb ein.
String noteName(int pitchClass, {required bool german, bool sharps = false}) {
  final pc = pitchClass % 12;
  if (pc == 10) return german ? 'B' : 'Bb';
  if (pc == 11) return german ? 'H' : 'B';
  return (sharps
      ? const ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A']
      : const ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A'])[pc];
}

class Chord {
  const Chord(this.root, this.quality);

  final int root;
  final Quality quality;

  bool get _isMinor => quality == Quality.minor || quality == Quality.min7;

  /// Grundtöne, deren Akkorde man mit b statt mit # schreibt.
  bool get _usesFlats => _isMinor
      ? const {0, 2, 3, 5, 7, 10}.contains(root)
      : const {0, 3, 5, 8, 10}.contains(root);

  String name({required bool german}) =>
      '${toneName(root, german: german)}${quality.suffix}';

  String longName({required bool german}) =>
      '${toneName(root, german: german)}-${quality.label}';

  /// Name eines Tons in der zum Akkord passenden Schreibweise.
  String toneName(int note, {required bool german}) =>
      noteName(note, german: german, sharps: !_usesFlats);

  /// Alle Tonklassen, Grundton zuerst.
  List<int> get pitchClasses => [
    for (final i in quality.intervals) (root + i) % 12,
  ];

  /// Tonklassen, die zwingend zu hören sein müssen. Bei Septakkorden fehlt die
  /// Quinte in vielen Gitarrengriffen (z. B. C7), deshalb ist sie dort optional.
  List<int> get requiredPitchClasses => [
    for (final i in quality.intervals)
      if (i != 7 || quality.intervals.length == 3) (root + i) % 12,
  ];

  /// MIDI-Noten in Grundstellung ab C4.
  List<int> get pianoNotes => [
    for (final i in quality.intervals) 60 + root + i,
  ];

  GuitarShape get guitarShape =>
      _openShapes[(root, quality)] ?? _barreShape(root, quality);

  @override
  bool operator ==(Object other) =>
      other is Chord && other.root == root && other.quality == quality;

  @override
  int get hashCode => Object.hash(root, quality);

  @override
  String toString() => name(german: false);
}

/// Gitarrengriff: Bund je Saite von tiefer E- bis hoher e-Saite, -1 = stumm.
class GuitarShape {
  const GuitarShape(this.frets, {this.barreFret});

  static const tuning = [40, 45, 50, 55, 59, 64];

  final List<int> frets;
  final int? barreFret;

  List<int> get midiNotes => [
    for (var s = 0; s < 6; s++)
      if (frets[s] >= 0) tuning[s] + frets[s],
  ];

  /// Erster im Diagramm gezeichneter Bund.
  int get firstFret =>
      frets.reduce(max) <= 4 ? 1 : frets.where((f) => f > 0).reduce(min);
}

const _openShapes = <(int, Quality), GuitarShape>{
  (0, Quality.major): GuitarShape([-1, 3, 2, 0, 1, 0]),
  (2, Quality.major): GuitarShape([-1, -1, 0, 2, 3, 2]),
  (4, Quality.major): GuitarShape([0, 2, 2, 1, 0, 0]),
  (7, Quality.major): GuitarShape([3, 2, 0, 0, 0, 3]),
  (9, Quality.major): GuitarShape([-1, 0, 2, 2, 2, 0]),
  (2, Quality.minor): GuitarShape([-1, -1, 0, 2, 3, 1]),
  (4, Quality.minor): GuitarShape([0, 2, 2, 0, 0, 0]),
  (9, Quality.minor): GuitarShape([-1, 0, 2, 2, 1, 0]),
  (0, Quality.dom7): GuitarShape([-1, 3, 2, 3, 1, 0]),
  (2, Quality.dom7): GuitarShape([-1, -1, 0, 2, 1, 2]),
  (4, Quality.dom7): GuitarShape([0, 2, 0, 1, 0, 0]),
  (7, Quality.dom7): GuitarShape([3, 2, 0, 0, 0, 1]),
  (9, Quality.dom7): GuitarShape([-1, 0, 2, 0, 2, 0]),
  (11, Quality.dom7): GuitarShape([-1, 2, 1, 2, 0, 2]),
  (2, Quality.min7): GuitarShape([-1, -1, 0, 2, 1, 1]),
  (4, Quality.min7): GuitarShape([0, 2, 0, 0, 0, 0]),
  (9, Quality.min7): GuitarShape([-1, 0, 2, 0, 1, 0]),
  (0, Quality.maj7): GuitarShape([-1, 3, 2, 0, 0, 0]),
  (2, Quality.maj7): GuitarShape([-1, -1, 0, 2, 2, 2]),
  (4, Quality.maj7): GuitarShape([0, 2, 1, 1, 0, 0]),
  (5, Quality.maj7): GuitarShape([-1, -1, 3, 2, 1, 0]),
  (7, Quality.maj7): GuitarShape([3, 2, 0, 0, 0, 2]),
  (9, Quality.maj7): GuitarShape([-1, 0, 2, 1, 2, 0]),
};

const _eForms = <Quality, List<int>>{
  Quality.major: [0, 2, 2, 1, 0, 0],
  Quality.minor: [0, 2, 2, 0, 0, 0],
  Quality.dom7: [0, 2, 0, 1, 0, 0],
  Quality.min7: [0, 2, 0, 0, 0, 0],
  Quality.maj7: [0, 2, 1, 1, 0, 0],
};

const _aForms = <Quality, List<int>>{
  Quality.major: [-1, 0, 2, 2, 2, 0],
  Quality.minor: [-1, 0, 2, 2, 1, 0],
  Quality.dom7: [-1, 0, 2, 0, 2, 0],
  Quality.min7: [-1, 0, 2, 0, 1, 0],
  Quality.maj7: [-1, 0, 2, 1, 2, 0],
};

/// Verschiebt die E- oder A-Form dorthin, wo sie am tiefsten Bund liegt.
GuitarShape _barreShape(int root, Quality quality) {
  final eFret = (root - 4) % 12;
  final aFret = (root - 9) % 12;
  final useE = aFret == 0 || (eFret != 0 && eFret < aFret);
  final fret = useE ? eFret : aFret;
  final form = (useE ? _eForms : _aForms)[quality]!;
  return GuitarShape([
    for (final f in form) f < 0 ? -1 : f + fret,
  ], barreFret: fret);
}

List<Chord> chordsFor(Instrument instrument, Level level) {
  List<Chord> all(List<Quality> qualities) => [
    for (final q in qualities)
      for (var r = 0; r < 12; r++) Chord(r, q),
  ];
  return switch (level) {
    Level.beginner => [
      const Chord(0, Quality.major),
      const Chord(2, Quality.major),
      const Chord(4, Quality.major),
      if (instrument == Instrument.piano) const Chord(5, Quality.major),
      const Chord(7, Quality.major),
      const Chord(9, Quality.major),
      const Chord(2, Quality.minor),
      const Chord(4, Quality.minor),
      const Chord(9, Quality.minor),
    ],
    Level.triads ||
    Level.songs ||
    Level.repertoire => all([Quality.major, Quality.minor]),
    Level.sevenths => all([Quality.dom7, Quality.min7, Quality.maj7]),
  };
}

abstract class Deck {
  Chord next();
}

/// Zieht Akkorde in zufälliger Reihenfolge: jeder einmal pro Durchgang, die aus
/// [weak] doppelt, und nie derselbe zweimal hintereinander.
class ChordDeck implements Deck {
  ChordDeck(this.chords, {this.weak = const {}, Random? random})
    : _random = random ?? Random();

  final List<Chord> chords;
  final Set<Chord> weak;
  final Random _random;
  final List<Chord> _bag = [];
  Chord? _last;

  @override
  Chord next() {
    if (_bag.every((c) => c == _last)) {
      _bag.addAll(chords);
      _bag.addAll(chords.where(weak.contains));
    }
    final choices = [
      for (var i = 0; i < _bag.length; i++)
        if (_bag[i] != _last) i,
    ];
    return _last = _bag.removeAt(choices[_random.nextInt(choices.length)]);
  }
}

/// Spielt typische Liedfolgen in gängigen Tonarten, jede zweimal.
class ProgressionDeck implements Deck {
  ProgressionDeck([Random? random]) : _random = random ?? Random();

  static const _keys = [0, 2, 4, 7, 9];

  /// Halbtonabstand zum Grundton der Tonart und Tongeschlecht.
  static const _patterns = [
    [
      (0, Quality.major),
      (7, Quality.major),
      (9, Quality.minor),
      (5, Quality.major),
    ],
    [
      (9, Quality.minor),
      (5, Quality.major),
      (0, Quality.major),
      (7, Quality.major),
    ],
    [
      (0, Quality.major),
      (9, Quality.minor),
      (5, Quality.major),
      (7, Quality.major),
    ],
    [
      (0, Quality.major),
      (5, Quality.major),
      (7, Quality.major),
      (5, Quality.major),
    ],
  ];

  final Random _random;
  final List<Chord> _queue = [];
  Chord? _last;

  @override
  Chord next() {
    while (_queue.isEmpty) {
      final key = _keys[_random.nextInt(_keys.length)];
      final song = [
        for (final (step, quality)
            in _patterns[_random.nextInt(_patterns.length)])
          Chord((key + step) % 12, quality),
      ];
      if (song.first != _last) _queue.addAll([...song, ...song]);
    }
    return _last = _queue.removeAt(0);
  }
}
