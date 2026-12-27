import 'package:material_ui/material_ui.dart';

import 'chord_detector.dart';
import 'chords.dart';
import 'diagrams.dart';
import 'practice_screen.dart';
import 'progress.dart';
import 'progress_screen.dart';
import 'settings.dart';
import 'song_widgets.dart';
import 'songs.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChordTrainerApp(
      settings: await Settings.load(),
      progress: await Progress.load(),
    ),
  );
}

class ChordTrainerApp extends StatelessWidget {
  const ChordTrainerApp({
    super.key,
    required this.settings,
    required this.progress,
  });

  final Settings settings;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akkordtrainer',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: HomeScreen(initial: settings, progress: progress),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.initial, required this.progress});

  final Settings initial;
  final Progress progress;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Settings _settings = widget.initial;

  void _update(Settings settings) {
    setState(() => _settings = settings);
    settings.save();
  }

  Future<void> _start() async {
    void practice(BuildContext context, Song song) =>
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PracticeScreen(
              settings: _settings,
              progress: widget.progress,
              song: song,
            ),
          ),
        );
    if (_settings.level == Level.repertoire) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SongListScreen(settings: _settings, onSelected: practice),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PracticeScreen(settings: _settings, progress: widget.progress),
      ),
    );
    if (mounted) setState(() {}); // neuer Bestwert
  }

  String _levelInfo(Level level) => switch (level) {
    Level.beginner => chordsFor(
      _settings.instrument,
      level,
    ).map((c) => c.name(german: _settings.germanNames)).join(', '),
    Level.triads =>
      _settings.instrument == Instrument.guitar
          ? 'Alle 24 Akkorde, viele davon als Barré'
          : 'Alle 24 Akkorde, auch mit schwarzen Tasten',
    Level.sevenths => 'Vierklänge: 7, m7 und maj7',
    Level.songs => 'Akkorde, wie sie in Liedern aufeinander folgen',
    Level.repertoire => 'Bekannte Lieder mit Text durchspielen',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        label,
        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akkordtrainer'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ProgressScreen(
                  progress: widget.progress,
                  instrument: _settings.instrument,
                  germanNames: _settings.germanNames,
                ),
              ),
            ),
            child: const Text('Fortschritt'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            for (final instrument in [
                              Instrument.guitar,
                              Instrument.piano,
                            ]) ...[
                              if (instrument == Instrument.piano)
                                const SizedBox(width: 12),
                              Expanded(
                                child: _InstrumentCard(
                                  instrument: instrument,
                                  selected: _settings.instrument == instrument,
                                  onTap: () => _update(
                                    _settings.copyWith(instrument: instrument),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      heading('Akkorde'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          spacing: 8,
                          children: [
                            for (final level in Level.values)
                              _LevelCard(
                                title: switch (level) {
                                  Level.beginner => 'Einstieg',
                                  Level.triads => 'Alle Dur und Moll',
                                  Level.sevenths => 'Septakkorde',
                                  Level.songs => 'Liedfolgen',
                                  Level.repertoire => 'Echte Lieder',
                                },
                                info: _levelInfo(level),
                                selected: _settings.level == level,
                                onTap: () =>
                                    _update(_settings.copyWith(level: level)),
                              ),
                          ],
                        ),
                      ),
                      heading('Erkennung'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SegmentedButton<Strictness>(
                          segments: [
                            for (final s in Strictness.values)
                              ButtonSegment(value: s, label: Text(s.label)),
                          ],
                          selected: {_settings.strictness},
                          onSelectionChanged: (s) =>
                              _update(_settings.copyWith(strictness: s.single)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_settings.level != Level.repertoire)
                        SwitchListTile(
                          title: const Text('Auf Zeit'),
                          subtitle: Text(
                            'So viele Akkorde wie möglich in 60 Sekunden. '
                            'Bestwert: ${widget.progress.bestFor(_settings.instrument, _settings.level)}',
                          ),
                          value: _settings.timed,
                          onChanged: (v) =>
                              _update(_settings.copyWith(timed: v)),
                        ),
                      SwitchListTile(
                        title: const Text('Griffbild zeigen'),
                        subtitle: const Text('Aus: auswendig spielen'),
                        value: _settings.showDiagram,
                        onChanged: (v) =>
                            _update(_settings.copyWith(showDiagram: v)),
                      ),
                      SwitchListTile(
                        title: const Text('Deutsche Notennamen'),
                        subtitle: const Text('H und B statt B und Bb'),
                        value: _settings.germanNames,
                        onChanged: (v) =>
                            _update(_settings.copyWith(germanNames: v)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: _start,
                      child: Text(
                        _settings.level == Level.repertoire
                            ? 'Lied wählen'
                            : 'Üben',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Antippbare Fläche, von der in einer Gruppe genau eine gewählt ist.
class _ChoiceSurface extends StatelessWidget {
  const _ChoiceSurface({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

class _InstrumentCard extends StatelessWidget {
  const _InstrumentCard({
    required this.instrument,
    required this.selected,
    required this.onTap,
  });

  final Instrument instrument;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceSurface(
    selected: selected,
    onTap: onTap,
    child: Column(
      children: [
        SizedBox(
          height: 84,
          width: double.infinity,
          child: CustomPaint(painter: InstrumentArt(instrument)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            instrument == Instrument.guitar ? 'Gitarre' : 'Klavier',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.title,
    required this.info,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _ChoiceSurface(
      selected: selected,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    info,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }
}
