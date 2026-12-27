import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'chord_detector.dart';
import 'chords.dart';
import 'diagrams.dart';
import 'mic.dart';
import 'progress.dart';
import 'settings.dart';
import 'song_widgets.dart';
import 'songs.dart';
import 'theme.dart';

enum _MicState { starting, listening, denied, failed }

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    required this.settings,
    required this.progress,
    this.song,
    this.input,
    this.deck,
  });

  final Settings settings;
  final Progress progress;

  /// Lied zum Durchspielen; ohne Lied wird endlos oder auf Zeit geübt.
  final Song? song;
  final AudioInput? input;
  final Deck? deck;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  static const _successPause = Duration(milliseconds: 900);
  static const _roundSeconds = 60;

  late final AudioInput _input = widget.input ?? MicInput();
  late final Deck _deck = widget.deck ?? _createDeck();
  late final AppLifecycleListener _lifecycle;
  final _matcher = ChordMatcher();

  ChordAnalyzer _analyzer = ChordAnalyzer();
  StreamSubscription<Uint8List>? _audio;
  Timer? _nextTimer;
  Timer? _clock;

  late Chord _chord = _deck.next();
  late Chord _upcoming = _deck.next();
  final _watch = Stopwatch();
  int _secondsLeft = _roundSeconds;
  late bool _showDiagram = widget.settings.showDiagram;
  Analysis _analysis = const Analysis(0, []);
  _MicState _mic = _MicState.starting;
  bool _success = false;
  int _solved = 0;

  /// Position im Lied.
  int _step = 0;
  bool _songFinished = false;

  bool get _timed => widget.settings.timed && widget.song == null;

  /// Start und Stopp laufen nacheinander, damit ein schneller App-Wechsel
  /// nicht zwei Aufnahmen gleichzeitig öffnet.
  Future<void> _micQueue = Future.value();

  Deck _createDeck() {
    final Settings(:instrument, :level) = widget.settings;
    if (widget.song case final song?) return SongDeck(song);
    if (level == Level.songs) return ProgressionDeck();
    final chords = chordsFor(instrument, level);
    return ChordDeck(chords, weak: widget.progress.weakest(instrument, chords));
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onPause: () => _enqueue(_stopListening),
      onResume: () => _enqueue(_startListening),
    );
    _enqueue(_startListening);
    if (_timed) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _lifecycle.dispose();
    _nextTimer?.cancel();
    _enqueue(() async {
      await _stopListening();
      await _input.dispose();
    });
    super.dispose();
  }

  /// Zählt nur, solange zugehört wird: Berechtigungsdialog und App-Wechsel
  /// kosten keine Zeit.
  void _tick() {
    if (_audio == null) return;
    setState(() => _secondsLeft--);
    if (_secondsLeft > 0) return;
    _clock?.cancel();
    _nextTimer?.cancel();
    _enqueue(_stopListening);
    _showResult();
  }

  Future<void> _showResult() async {
    final Settings(:instrument, :level) = widget.settings;
    final isBest = widget.progress.recordRound(instrument, level, _solved);
    final best = widget.progress.bestFor(instrument, level);
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(_countLabel),
        content: Text(
          isBest ? 'Neuer Bestwert!' : 'Dein Bestwert in dieser Stufe: $best',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Beenden'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Noch eine Runde'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (again != true) return Navigator.pop(context);
    setState(() {
      _solved = 0;
      _secondsLeft = _roundSeconds;
    });
    _nextChord();
    _enqueue(_startListening);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  String get _countLabel => _solved == 1 ? '1 Akkord' : '$_solved Akkorde';

  bool get _roundOver => _timed && _secondsLeft <= 0;

  void _enqueue(Future<void> Function() action) {
    _micQueue = _micQueue.then((_) => action()).catchError((Object e) {
      debugPrint('Mikrofon: $e');
      _setMic(_MicState.failed);
    });
  }

  void _setMic(_MicState state) {
    if (mounted) setState(() => _mic = state);
  }

  Future<void> _startListening() async {
    if (!mounted || _audio != null || _roundOver) return;
    final stream = await _input.start();
    if (stream == null) return _setMic(_MicState.denied);
    _analyzer = ChordAnalyzer();
    _matcher.reset();
    _audio = stream.listen(
      _onAudio,
      onError: (Object e) => _setMic(_MicState.failed),
    );
    _watch.start();
    _setMic(_MicState.listening);
  }

  Future<void> _stopListening() async {
    if (_audio == null) return;
    _watch.stop();
    await _audio?.cancel();
    _audio = null;
    await _input.stop();
  }

  void _retryMic() {
    _enqueue(_stopListening);
    _enqueue(_startListening);
  }

  void _onAudio(Uint8List bytes) {
    if (!mounted || _roundOver) return;
    for (final analysis in _analyzer.addBytes(bytes)) {
      setState(() => _analysis = analysis);
      if (!_success &&
          !_songFinished &&
          _matcher.add(analysis, _chord, widget.settings.strictness)) {
        _onSuccess();
      }
    }
  }

  void _onSuccess() {
    HapticFeedback.mediumImpact();
    widget.progress.record(widget.settings.instrument, _chord, _watch.elapsed);
    setState(() {
      _success = true;
      _solved++;
    });
    _nextTimer = Timer(_successPause, _nextChord);
  }

  void _skip() {
    widget.progress.recordSkip(widget.settings.instrument, _chord);
    _nextChord();
  }

  Future<void> _finishSong() async {
    setState(() => _songFinished = true);
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Lied geschafft!'),
        content: Text(
          '$_solved von ${widget.song!.chords.length} Akkorden gespielt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anderes Lied'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Noch einmal'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (again != true) return Navigator.pop(context);
    _solved = 0;
    _step = -1;
    _songFinished = false;
    _nextChord();
  }

  void _nextChord() {
    _nextTimer?.cancel();
    if (widget.song case final song?) {
      if (_step + 1 == song.chords.length) {
        _finishSong();
        return;
      }
      _step++;
    }
    _matcher.reset();
    _watch.reset();
    setState(() {
      _chord = _upcoming;
      _upcoming = _deck.next();
      _success = false;
      _showDiagram = widget.settings.showDiagram;
    });
  }

  bool _hears(int pitchClass) =>
      _success ||
      (!_analysis.isSilent &&
          _analysis.tones[pitchClass] >= widget.settings.strictness.minTone);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final green = successColor(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final diagram = Center(
      child: _showDiagram
          ? ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ChordDiagram(
                chord: _chord,
                instrument: widget.settings.instrument,
                germanNames: widget.settings.germanNames,
              ),
            )
          : FilledButton.tonalIcon(
              onPressed: () => setState(() => _showDiagram = true),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Griff zeigen'),
            ),
    );
    final prompt = FittedBox(
      fit: BoxFit.scaleDown,
      child: _prompt(context, green),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      color: _success
          ? Color.alphaBlend(green.withValues(alpha: 0.22), scheme.surface)
          : scheme.surface,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(widget.song?.title ?? _countLabel),
          actions: [
            if (widget.song == null)
              TextButton.icon(
                onPressed: _success ? null : _skip,
                icon: const Icon(Icons.skip_next),
                label: const Text('Überspringen'),
              )
            else
              IconButton(
                onPressed: _success ? null : _skip,
                icon: const Icon(Icons.skip_next),
                tooltip: 'Überspringen',
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              children: [
                if (_timed) _countdown(context),
                if (widget.song case final song?)
                  LinearProgressIndicator(
                    value: _step / song.chords.length,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    semanticsLabel: 'Fortschritt im Lied',
                  ),
                Expanded(
                  child: landscape
                      ? Row(
                          children: [
                            Expanded(child: Center(child: prompt)),
                            const SizedBox(width: 20),
                            Expanded(child: diagram),
                          ],
                        )
                      : Column(
                          children: [
                            const SizedBox(height: 8),
                            prompt,
                            const SizedBox(height: 24),
                            Expanded(child: diagram),
                          ],
                        ),
                ),
                const SizedBox(height: 16),
                _micStatus(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _countdown(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _secondsLeft <= 10 ? scheme.error : scheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: LinearProgressIndicator(
              value: _secondsLeft / _roundSeconds,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: color,
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '$_secondsLeft s',
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _prompt(BuildContext context, Color green) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final german = widget.settings.germanNames;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: _success ? 1.12 : 1,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          child: Text(
            _chord.name(german: german),
            style: TextStyle(
              fontSize: 108,
              height: 1.15,
              letterSpacing: -3,
              fontWeight: FontWeight.w800,
              color: _success ? green : scheme.onSurface,
            ),
          ),
        ),
        SizedBox(
          height: 32,
          child: _success
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle, color: green),
                    const SizedBox(width: 8),
                    Text(
                      'Richtig!',
                      style: theme.textTheme.titleLarge?.copyWith(color: green),
                    ),
                  ],
                )
              : Text(
                  _chord.longName(german: german),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final pc in _chord.pitchClasses)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _ToneBadge(
                  name: _chord.toneName(pc, german: german),
                  heard: _hears(pc),
                  color: green,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.song case final song?)
          SongLyrics(song: song, step: _step, germanNames: german)
        else
          Text.rich(
            TextSpan(
              text: 'Danach  ',
              children: [
                TextSpan(
                  text: _upcoming.name(german: german),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  Widget _micStatus(BuildContext context) {
    final message = switch (_mic) {
      _MicState.denied =>
        'Ohne Mikrofon kann die App dich nicht hören. Erlaube den Zugriff, '
            'notfalls in den Android-Einstellungen der App.',
      _MicState.failed =>
        'Das Mikrofon ließ sich nicht starten. Vielleicht nutzt es gerade '
            'eine andere App.',
      _ => null,
    };
    if (message != null) {
      return Row(
        children: [
          Expanded(child: Text(message)),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: _retryMic,
            child: const Text('Erneut versuchen'),
          ),
        ],
      );
    }
    // -56 dB (Stille) bis -10 dB auf die Balkenbreite abgebildet.
    final db = 20 * log(max(_analysis.level, 1e-6)) / ln10;
    return Row(
      children: [
        Icon(Icons.mic, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: LinearProgressIndicator(
            value: ((db + 56) / 46).clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Mikrofonpegel',
          ),
        ),
      ],
    );
  }
}

class _ToneBadge extends StatelessWidget {
  const _ToneBadge({
    required this.name,
    required this.heard,
    required this.color,
  });

  final String name;
  final bool heard;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: heard ? '$name erkannt' : name,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: heard ? color : Colors.transparent,
          border: Border.all(color: heard ? color : scheme.outline, width: 2),
        ),
        child: Text(
          name,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: heard ? scheme.surface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
