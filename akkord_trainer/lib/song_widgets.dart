import 'package:material_ui/material_ui.dart';

import 'settings.dart';
import 'songs.dart';

class SongListScreen extends StatelessWidget {
  const SongListScreen({
    super.key,
    required this.settings,
    required this.onSelected,
  });

  final Settings settings;
  final void Function(BuildContext context, Song song) onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Lied wählen')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: songs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final song = songs[i];
          return ListTile(
            tileColor: scheme.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            title: Text(
              song.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              song.chords
                  .toSet()
                  .map((c) => c.name(german: settings.germanNames))
                  .join(', '),
            ),
            trailing: const Icon(Icons.play_arrow),
            onTap: () => onSelected(context, song),
          );
        },
      ),
    );
  }
}

/// Aktuelle und nächste Textzeile mit Akkorden darüber.
class SongLyrics extends StatelessWidget {
  const SongLyrics({
    super.key,
    required this.song,
    required this.step,
    required this.germanNames,
  });

  final Song song;
  final int step;
  final bool germanNames;

  @override
  Widget build(BuildContext context) {
    final line = song.lineOf(step);
    return Column(
      children: [
        for (var i = line; i < line + 2; i++)
          SizedBox(
            width: 350,
            height: 48,
            child: i < song.lines.length
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final piece in song.lines[i])
                          _piece(context, piece),
                      ],
                    ),
                  )
                : null,
          ),
      ],
    );
  }

  Widget _piece(BuildContext context, SongPiece piece) {
    final scheme = Theme.of(context).colorScheme;
    final active = piece.step == step;
    final color = active ? scheme.primary : scheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          piece.startsChord
              ? song.chords[piece.step].name(german: germanNames)
              : '',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          // Geschützte Leerzeichen, damit der Wortabstand am Rand erhalten
          // bleibt.
          piece.text.replaceAll(' ', '\u00A0'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    );
  }
}
