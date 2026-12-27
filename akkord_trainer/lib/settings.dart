import 'package:shared_preferences/shared_preferences.dart';

import 'chord_detector.dart';
import 'chords.dart';

class Settings {
  const Settings({
    this.instrument = Instrument.guitar,
    this.level = Level.beginner,
    this.strictness = Strictness.normal,
    this.showDiagram = true,
    this.timed = false,
    this.germanNames = true,
  });

  final Instrument instrument;
  final Level level;
  final Strictness strictness;
  final bool showDiagram;

  /// Runde auf Zeit statt endlosem Üben.
  final bool timed;
  final bool germanNames;

  Settings copyWith({
    Instrument? instrument,
    Level? level,
    Strictness? strictness,
    bool? showDiagram,
    bool? timed,
    bool? germanNames,
  }) => Settings(
    instrument: instrument ?? this.instrument,
    level: level ?? this.level,
    strictness: strictness ?? this.strictness,
    showDiagram: showDiagram ?? this.showDiagram,
    timed: timed ?? this.timed,
    germanNames: germanNames ?? this.germanNames,
  );

  static Future<Settings> load() async {
    final p = await SharedPreferences.getInstance();
    const d = Settings();
    return Settings(
      instrument:
          Instrument.values.asNameMap()[p.getString('instrument')] ??
          d.instrument,
      level: Level.values.asNameMap()[p.getString('level')] ?? d.level,
      strictness:
          Strictness.values.asNameMap()[p.getString('strictness')] ??
          d.strictness,
      showDiagram: p.getBool('showDiagram') ?? d.showDiagram,
      timed: p.getBool('timed') ?? d.timed,
      germanNames: p.getBool('germanNames') ?? d.germanNames,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('instrument', instrument.name);
    await p.setString('level', level.name);
    await p.setString('strictness', strictness.name);
    await p.setBool('showDiagram', showDiagram);
    await p.setBool('timed', timed);
    await p.setBool('germanNames', germanNames);
  }
}
