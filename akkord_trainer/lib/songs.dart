import 'chords.dart';

/// Textstück ab einem Akkordwechsel (oder Zeilenanfang) bis zum nächsten.
class SongPiece {
  const SongPiece(this.text, this.step, {required this.startsChord});

  final String text;

  /// Index in [Song.chords]; -1 im Auftakt vor dem ersten Akkord.
  final int step;
  final bool startsChord;
}

class Song {
  Song(this.title, String sheet) {
    var step = -1;
    for (final line in sheet.trim().split('\n')) {
      final pieces = <SongPiece>[];
      for (final match in _piece.allMatches(line.trim())) {
        final name = match[1];
        final text = match[2]!;
        if (name == null && text.isEmpty) continue;
        if (name != null) {
          chords.add(_parse(name));
          step++;
        }
        pieces.add(SongPiece(text, step, startsChord: name != null));
      }
      lines.add(pieces);
    }
  }

  static final _piece = RegExp(r'(?:\[(\w+)\])?([^\[]*)');

  final String title;
  final List<Chord> chords = [];
  final List<List<SongPiece>> lines = [];

  /// Zeile, in der der Akkord [step] beginnt.
  int lineOf(int step) => lines.indexWhere(
    (line) => line.any((p) => p.startsChord && p.step == step),
  );

  static Chord _parse(String name) => Chord(
    const {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9}[name[0]]!,
    name.endsWith('m') ? Quality.minor : Quality.major,
  );
}

/// Spielt die Akkorde eines Lieds der Reihe nach, am Ende wieder von vorn.
class SongDeck implements Deck {
  SongDeck(this.song);

  final Song song;
  int _index = 0;

  @override
  Chord next() => song.chords[_index++ % song.chords.length];
}

/// Traditionelle, gemeinfreie Lieder, leichte zuerst. Notiert ist jeder
/// Akkord*wechsel*; derselbe Akkord steht nie zweimal hintereinander.
final songs = [
  Song('Hänschen klein', '''
[C]Hänschen klein [G]ging allein
[C]in die weite Welt hinein.
Stock und Hut [G]steht ihm gut,
[C]ist gar wohlgemut.
[G]Doch die Mutter weinet sehr,
[C]hat ja nun kein Hänschen mehr.
Da besinnt [G]sich das Kind,
[C]läuft nach Haus geschwind.'''),
  Song('What Shall We Do with the Drunken Sailor', '''
[Em]What shall we do with the drunken sailor,
[D]what shall we do with the drunken sailor,
[Em]what shall we do with the drunken sailor
[D]early in the [Em]morning?'''),
  Song('Alle meine Entchen', '''
[C]Alle meine Entchen
[F]schwimmen auf dem [C]See,
[F]schwimmen auf dem [C]See,
[G]Köpfchen in das [C]Wasser,
[G]Schwänzchen in die [C]Höh.'''),
  Song('Happy Birthday', '''
Happy [G]birthday to [D]you,
happy birthday to [G]you,
happy birthday, dear [C]friend,
happy [G]birthday [D]to [G]you!'''),
  Song('Amazing Grace', '''
A[G]mazing grace, how [C]sweet the [G]sound
that saved a wretch like [D]me.
I [G]once was lost, but [C]now am [G]found,
was blind, but [D]now I [G]see.'''),
  Song('When the Saints Go Marching In', '''
Oh when the [G]saints go marching in,
oh when the saints go marching [D]in,
oh Lord, I [G]want to be in that [C]number,
when the [G]saints go [D]marching [G]in.'''),
  Song('Die Gedanken sind frei', '''
Die Ge[C]danken sind frei,
wer [G]kann sie er[C]raten,
sie fliehen vorbei
wie [G]nächtliche [C]Schatten.
Kein [G]Mensch kann sie [C]wissen,
kein [G]Jäger er[C]schießen.
Es [F]bleibet da[C]bei:
Die Ge[G]danken sind [C]frei.'''),
  Song('Stille Nacht', '''
[G]Stille Nacht, heilige Nacht!
Alles [D]schläft, einsam [G]wacht
nur das [C]traute, hoch[G]heilige Paar.
Holder [C]Knabe im [G]lockigen Haar,
schlaf in [D]himmlischer [G]Ruh,
schlaf in [D]himmlischer [G]Ruh.'''),
  Song('Jingle Bells', '''
[G]Jingle bells, jingle bells,
jingle all the way.
[C]Oh, what fun it [G]is to ride
in a [A]one-horse open [D]sleigh, hey!
[G]Jingle bells, jingle bells,
jingle all the way.
[C]Oh, what fun it [G]is to ride
in a [D]one-horse open [G]sleigh.'''),
  Song('House of the Rising Sun', '''
There [Am]is a [C]house in [D]New Or[F]leans,
they [Am]call the [C]Rising [E]Sun,
and it's [Am]been the [C]ruin of [D]many a poor [F]boy,
and [Am]God, I [E]know I'm [Am]one.'''),
];
