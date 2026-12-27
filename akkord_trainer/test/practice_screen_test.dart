import 'dart:async';
import 'dart:typed_data';

import 'package:akkord_trainer/chords.dart';
import 'package:akkord_trainer/mic.dart';
import 'package:akkord_trainer/practice_screen.dart';
import 'package:akkord_trainer/progress.dart';
import 'package:akkord_trainer/settings.dart';
import 'package:akkord_trainer/songs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'synth.dart';

class FakeInput implements AudioInput {
  FakeInput({this.allowed = true});

  bool allowed;
  StreamController<Uint8List>? audio;
  int starts = 0;
  int stops = 0;

  @override
  Future<Stream<Uint8List>?> start() async {
    if (!allowed) return null;
    starts++;
    return (audio = StreamController<Uint8List>(onCancel: () async {})).stream;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async {}
}

class FixedDeck extends ChordDeck {
  FixedDeck(super.chords);
  int _i = 0;
  @override
  Chord next() => chords[_i++ % chords.length];
}

const c = Chord(0, Quality.major);
const am = Chord(9, Quality.minor);

Future<Progress> open(
  WidgetTester tester,
  FakeInput input, {
  bool timed = false,
}) async {
  final progress = Progress();
  await tester.pumpWidget(
    MaterialApp(
      home: PracticeScreen(
        settings: Settings(instrument: Instrument.piano, timed: timed),
        progress: progress,
        input: input,
        deck: FixedDeck([c, am]),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return progress;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('richtiger Akkord bringt den nächsten, falscher nicht', (
    tester,
  ) async {
    final input = FakeInput();
    await open(tester, input);
    expect(find.text('C-Dur'), findsOneWidget);

    input.audio!.add(synth(am.pianoNotes));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('C-Dur'), findsOneWidget);

    input.audio!.add(synth(c.pianoNotes));
    await tester.pump();
    await tester.pump();
    expect(find.text('Richtig!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('A-Moll'), findsOneWidget);
    expect(find.text('1 Akkord'), findsOneWidget);
  });

  testWidgets('Runde auf Zeit endet mit Bestwert und startet neu', (
    tester,
  ) async {
    final input = FakeInput();
    final progress = await open(tester, input, timed: true);
    input.audio!.add(synth(c.pianoNotes));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('Neuer Bestwert!'), findsOneWidget);
    expect(progress.bestFor(Instrument.piano, Level.beginner), 1);
    expect(input.stops, 1);
    expect(
      (await Progress.load()).bestFor(Instrument.piano, Level.beginner),
      1,
    );

    await tester.tap(find.text('Noch eine Runde'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('0 Akkorde'), findsOneWidget);
    expect(input.starts, 2);
  });

  testWidgets('Lied läuft durch und lässt sich wiederholen', (tester) async {
    final input = FakeInput();
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeScreen(
          settings: const Settings(instrument: Instrument.piano, timed: true),
          progress: Progress(),
          song: Song('Test', '[C]Erste Zeile,\n[Am]zweite'),
          input: input,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Erste\u00A0Zeile,'), findsOneWidget);
    input.audio!.add(synth(c.pianoNotes));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('A-Moll'), findsOneWidget);
    await tester.tap(find.byTooltip('Überspringen'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Lied geschafft!'), findsOneWidget);
    expect(find.text('1 von 2 Akkorden gespielt.'), findsOneWidget);
    await tester.tap(find.text('Noch einmal'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('C-Dur'), findsOneWidget);
  });

  testWidgets('Überspringen zählt nicht', (tester) async {
    await open(tester, FakeInput());
    await tester.tap(find.text('Überspringen'));
    await tester.pump();
    expect(find.text('A-Moll'), findsOneWidget);
    expect(find.text('0 Akkorde'), findsOneWidget);
  });

  testWidgets('verweigertes Mikrofon lässt sich erneut anfragen', (
    tester,
  ) async {
    final input = FakeInput(allowed: false);
    await open(tester, input);
    expect(find.textContaining('Ohne Mikrofon'), findsOneWidget);
    input.allowed = true;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    await tester.pump();
    expect(input.starts, 1);
    expect(find.textContaining('Ohne Mikrofon'), findsNothing);
  });

  testWidgets('Mikrofon pausiert im Hintergrund', (tester) async {
    final input = FakeInput();
    await open(tester, input);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump();
    expect(input.stops, 1);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump();
    expect(input.starts, 2);
  });
}
