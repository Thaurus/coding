import 'dart:math';
import 'dart:typed_data';

import 'chords.dart';

enum Strictness {
  relaxed('Locker', 0.12, 0.7),
  normal('Normal', 0.18, 1.0),
  strict('Streng', 0.25, 1.5);

  const Strictness(this.label, this.minTone, this.dominance);

  final String label;

  /// So stark muss jeder Akkordton mindestens sein (relativ zum stärksten).
  final double minTone;

  /// Um diesen Faktor muss der leiseste Akkordton den lautesten akkordfremden
  /// Ton übertreffen.
  final double dominance;
}

/// Ergebnis eines Analyseschritts.
class Analysis {
  const Analysis(this.level, this.tones);

  /// Effektivwert des Signals (0..1).
  final double level;

  /// Stärke jeder Tonklasse, auf den stärksten Ton normiert. Leer bei Stille.
  final List<double> tones;

  bool get isSilent => tones.isEmpty;

  bool matches(Chord chord, Strictness strictness) {
    if (isSilent) return false;
    var weakest = 1.0;
    for (final pc in chord.requiredPitchClasses) {
      weakest = min(weakest, tones[pc]);
    }
    final allowed = chord.pitchClasses;
    var foreign = 0.0;
    for (var pc = 0; pc < 12; pc++) {
      if (!allowed.contains(pc)) foreign = max(foreign, tones[pc]);
    }
    return weakest >= strictness.minTone &&
        weakest >= strictness.dominance * foreign;
  }
}

/// Zerlegt Mikrofonsignal (16 bit PCM, mono, [sampleRate]) in Tonklassen.
///
/// Ein einzelner Ton enthält Obertöne, die wie andere Noten aussehen (ein C
/// enthält G und E). Darum wird das Spektrum nicht direkt abgelesen, sondern als
/// Summe von Klängen mit Obertonreihe erklärt (nichtnegative Zerlegung).
class ChordAnalyzer {
  ChordAnalyzer() {
    for (var i = 0; i < _size; i++) {
      _window[i] = 0.5 - 0.5 * cos(2 * pi * i / _size);
    }
    for (var n = 0; n < _noteCount; n++) {
      for (var h = 1; h <= 10; h++) {
        final bin = n + (12 * log(h) / ln2).round();
        if (bin < _binCount) {
          _templates[n][bin] += pow(_harmonicDecay, h - 1).toDouble();
        }
      }
    }
  }

  static const sampleRate = 16000;
  static const hop = 1600;
  static const _size = 8192;
  static const _silence = 0.0015;

  static const _lowNote = 38;
  static const _noteCount = 51; // D2..E6
  static const _binCount = 72;
  static const _harmonicDecay = 0.75;
  static const _compression = 0.6;
  static const _floorBlock = 128;
  static const _overNoise = 4.0;

  final _window = Float64List(_size);
  final _templates = List.generate(_noteCount, (_) => Float64List(_binCount));
  final _ring = Float64List(_size);
  int _pos = 0;
  int _sinceHop = 0;
  int? _pendingByte;

  /// Nimmt PCM-Bytes beliebiger Länge an; liefert alle 100 ms eine Analyse.
  List<Analysis> addBytes(Uint8List bytes) {
    final result = <Analysis>[];
    for (final byte in bytes) {
      final low = _pendingByte;
      if (low == null) {
        _pendingByte = byte;
        continue;
      }
      _pendingByte = null;
      _ring[_pos] = (low | (byte << 8)).toSigned(16) / 32768;
      _pos = (_pos + 1) % _size;
      if (++_sinceHop == hop) {
        _sinceHop = 0;
        result.add(_analyze());
      }
    }
    return result;
  }

  Analysis _analyze() {
    // Pegel nur aus dem jüngsten Hop, damit die Anzeige schnell reagiert.
    var mean = 0.0;
    for (final v in _ring) {
      mean += v;
    }
    mean /= _size;
    var energy = 0.0;
    for (var i = 1; i <= hop; i++) {
      final v = _ring[(_pos - i) % _size] - mean;
      energy += v * v;
    }
    final level = sqrt(energy / hop);
    if (level < _silence) return Analysis(level, const []);

    final re = Float64List(_size);
    final im = Float64List(_size);
    for (var i = 0; i < _size; i++) {
      re[i] = (_ring[(_pos + i) % _size] - mean) * _window[i];
    }
    _fft(re, im);
    final activation = _decompose(_semitonePeaks(re, im));

    final tones = List.filled(12, 0.0);
    for (var n = 0; n < _noteCount; n++) {
      tones[(n + _lowNote) % 12] += activation[n];
    }
    final strongest = tones.reduce(max);
    if (strongest <= 0) return Analysis(level, const []);
    return Analysis(level, [for (final t in tones) t / strongest]);
  }

  /// Stärkste Spektralspitze je Halbton, gestaucht damit leise Töne zählen.
  Float64List _semitonePeaks(Float64List re, Float64List im) {
    const binHz = sampleRate / _size;
    final last = (440 * pow(2, (_lowNote + _binCount - 69) / 12) / binHz)
        .floor();
    final mag = Float64List(last + 2);
    var peak = 0.0;
    for (var i = 0; i < mag.length; i++) {
      mag[i] = sqrt(re[i] * re[i] + im[i] * im[i]);
      if (i * binHz > 70) peak = max(peak, mag[i]);
    }
    final out = Float64List(_binCount);
    if (peak == 0) return out;
    final floor = _noiseFloor(mag);
    for (var i = 2; i <= last; i++) {
      final m = mag[i];
      if (m < max(0.004 * peak, _overNoise * floor[i ~/ _floorBlock]) ||
          m < mag[i - 1] ||
          m <= mag[i + 1]) {
        continue;
      }
      final denominator = mag[i - 1] - 2 * m + mag[i + 1];
      final offset = denominator == 0
          ? 0.0
          : 0.5 * (mag[i - 1] - mag[i + 1]) / denominator;
      final midi = 69 + 12 * log((i + offset) * binHz / 440) / ln2;
      final bin = midi.round() - _lowNote;
      if (bin < 0 || bin >= _binCount) continue;
      out[bin] = max(out[bin], pow(m / peak, _compression).toDouble());
    }
    return out;
  }

  /// Median je Frequenzblock: Spitzen eines Klangs sind selten, Rauschen füllt
  /// den Block, also beschreibt der Median das Rauschen.
  static Float64List _noiseFloor(Float64List mag) {
    final floor = Float64List(mag.length ~/ _floorBlock + 1);
    for (var b = 0; b < floor.length; b++) {
      final start = min(b * _floorBlock, max(0, mag.length - _floorBlock));
      final block = mag.sublist(start, min(start + _floorBlock, mag.length))
        ..sort();
      floor[b] = block[block.length ~/ 2];
    }
    return floor;
  }

  /// Multiplikative Updates für min |spectrum - templates·x|² mit x ≥ 0.
  Float64List _decompose(Float64List spectrum) {
    final x = Float64List(_noteCount)..fillRange(0, _noteCount, 0.1);
    final model = Float64List(_binCount);
    for (var iteration = 0; iteration < 80; iteration++) {
      model.fillRange(0, _binCount, 0);
      for (var n = 0; n < _noteCount; n++) {
        for (var b = n; b < _binCount; b++) {
          model[b] += _templates[n][b] * x[n];
        }
      }
      for (var n = 0; n < _noteCount; n++) {
        var numerator = 0.0, denominator = 1e-9;
        for (var b = n; b < _binCount; b++) {
          numerator += _templates[n][b] * spectrum[b];
          denominator += _templates[n][b] * model[b];
        }
        x[n] *= numerator / denominator;
      }
    }
    return x;
  }

  static void _fft(Float64List re, Float64List im) {
    final n = re.length;
    for (var i = 1, j = 0; i < n; i++) {
      var bit = n >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        final t = re[i];
        re[i] = re[j];
        re[j] = t;
      }
    }
    for (var len = 2; len <= n; len <<= 1) {
      final half = len >> 1;
      for (var k = 0; k < half; k++) {
        final wr = cos(2 * pi * k / len), wi = -sin(2 * pi * k / len);
        for (var a = k; a < n; a += len) {
          final b = a + half;
          final tr = re[b] * wr - im[b] * wi;
          final ti = re[b] * wi + im[b] * wr;
          re[b] = re[a] - tr;
          im[b] = im[a] - ti;
          re[a] += tr;
          im[a] += ti;
        }
      }
    }
  }
}

/// Meldet Erfolg erst, wenn der Akkord mehrere Schritte lang stabil klingt.
class ChordMatcher {
  static const framesNeeded = 3;

  int _streak = 0;

  void reset() => _streak = 0;

  bool add(Analysis analysis, Chord target, Strictness strictness) {
    _streak = analysis.matches(target, strictness) ? _streak + 1 : 0;
    return _streak >= framesNeeded;
  }
}
