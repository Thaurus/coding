import 'package:material_ui/material_ui.dart';

import 'chords.dart';
import 'progress.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({
    super.key,
    required this.progress,
    required this.instrument,
    required this.germanNames,
  });

  final Progress progress;
  final Instrument instrument;
  final bool germanNames;

  @override
  Widget build(BuildContext context) {
    final ranking = progress.ranking(instrument);
    final slowest = ranking.isEmpty ? 1.0 : ranking.first.$2;
    final name = instrument == Instrument.guitar ? 'Gitarre' : 'Klavier';
    return Scaffold(
      appBar: AppBar(title: Text('Fortschritt $name')),
      body: ranking.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Hier siehst du nach dem ersten Üben, welche Akkorde schon '
                  'sitzen und welche noch dauern.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'Zeit bis zum richtigen Akkord, langsamste zuerst. '
                    'Langsame Akkorde kommen beim Üben öfter dran.',
                  ),
                ),
                for (final (chord, seconds) in ranking)
                  ListTile(
                    leading: SizedBox(
                      width: 72,
                      child: Text(
                        chord.name(german: germanNames),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    title: LinearProgressIndicator(
                      value: slowest == 0 ? 0 : seconds / slowest,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    trailing: Text(
                      '${seconds.toStringAsFixed(1).replaceAll('.', ',')} s',
                    ),
                  ),
              ],
            ),
    );
  }
}
