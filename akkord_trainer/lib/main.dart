import 'package:material_ui/material_ui.dart';

import 'chord_detector.dart';
import 'chords.dart';
import 'practice_screen.dart';
import 'progress.dart';
import 'progress_screen.dart';
import 'settings.dart';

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
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFB5541C),
        brightness: brightness,
      ),
    );
    return MaterialApp(
      title: 'Akkordtrainer',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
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
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(label, style: text.titleMedium),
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
                        child: SegmentedButton<Instrument>(
                          segments: const [
                            ButtonSegment(
                              value: Instrument.guitar,
                              label: Text('Gitarre'),
                            ),
                            ButtonSegment(
                              value: Instrument.piano,
                              label: Text('Klavier'),
                            ),
                          ],
                          selected: {_settings.instrument},
                          onSelectionChanged: (s) =>
                              _update(_settings.copyWith(instrument: s.single)),
                        ),
                      ),
                      heading('Akkorde'),
                      RadioGroup<Level>(
                        groupValue: _settings.level,
                        onChanged: (level) =>
                            _update(_settings.copyWith(level: level)),
                        child: Column(
                          children: [
                            for (final level in Level.values)
                              RadioListTile<Level>(
                                value: level,
                                title: Text(switch (level) {
                                  Level.beginner => 'Einstieg',
                                  Level.triads => 'Alle Dur und Moll',
                                  Level.sevenths => 'Septakkorde',
                                  Level.songs => 'Liedfolgen',
                                }),
                                subtitle: Text(_levelInfo(level)),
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
                      SwitchListTile(
                        title: const Text('Auf Zeit'),
                        subtitle: Text(
                          'So viele Akkorde wie möglich in 60 Sekunden. '
                          'Bestwert: ${widget.progress.bestFor(_settings.instrument, _settings.level)}',
                        ),
                        value: _settings.timed,
                        onChanged: (v) => _update(_settings.copyWith(timed: v)),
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
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PracticeScreen(
                              settings: _settings,
                              progress: widget.progress,
                            ),
                          ),
                        );
                        if (mounted) setState(() {}); // neuer Bestwert
                      },
                      child: const Text('Üben'),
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
