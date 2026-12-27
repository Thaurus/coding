import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'chords.dart';
import 'theme.dart';

class ChordDiagram extends StatelessWidget {
  const ChordDiagram({
    super.key,
    required this.chord,
    required this.instrument,
    required this.germanNames,
  });

  final Chord chord;
  final Instrument instrument;
  final bool germanNames;

  @override
  Widget build(BuildContext context) {
    final guitar = instrument == Instrument.guitar;
    return AspectRatio(
      aspectRatio: guitar ? 0.85 : 2.1,
      child: CustomPaint(
        painter: guitar
            ? _GuitarPainter(
                chord,
                germanNames,
                Theme.of(context).colorScheme.onSurface,
              )
            : _PianoPainter(chord, germanNames),
      ),
    );
  }
}

void _drawText(
  Canvas canvas,
  String text,
  Offset center,
  double size,
  Color c,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: c, fontSize: size, fontWeight: FontWeight.w700),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
}

class _GuitarPainter extends CustomPainter {
  _GuitarPainter(this.chord, this.german, this.ink);

  final Chord chord;
  final bool german;
  final Color ink;

  static const _fretCount = 4;
  static const _inlays = {3, 5, 7, 9, 15, 17};

  @override
  void paint(Canvas canvas, Size size) {
    final shape = chord.guitarShape;
    final first = shape.firstFret;
    final board = Rect.fromLTRB(
      size.width * 0.12,
      size.height * 0.12,
      size.width * 0.98,
      size.height,
    );
    final left = board.left + board.width * 0.08;
    final stringGap = board.width * 0.84 / 5;
    final fretGap = board.height * 0.97 / _fretCount;
    final radius = min(stringGap * 0.44, fretGap * 0.36);
    double stringX(int s) => left + s * stringGap;
    double fretY(int fret) => board.top + (fret - first + 0.5) * fretGap;

    canvas.drawRRect(
      RRect.fromRectAndCorners(
        board,
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [InstrumentColors.woodTop, InstrumentColors.woodBottom],
        ).createShader(board),
    );

    for (var i = 0; i < _fretCount; i++) {
      if (_inlays.contains(first + i)) {
        canvas.drawCircle(
          Offset(stringX(2) + stringGap / 2, fretY(first + i)),
          radius * 0.4,
          Paint()..color = InstrumentColors.nut.withValues(alpha: 0.35),
        );
      }
    }
    for (var f = 1; f <= _fretCount; f++) {
      final y = board.top + f * fretGap;
      canvas.drawLine(
        Offset(board.left, y),
        Offset(board.right, y),
        Paint()
          ..color = InstrumentColors.fret
          ..strokeWidth = 3,
      );
    }
    final isOpenPosition = first == 1;
    canvas.drawRect(
      Rect.fromLTWH(
        board.left,
        board.top - 3,
        board.width,
        isOpenPosition ? 9 : 3,
      ),
      Paint()
        ..color = isOpenPosition ? InstrumentColors.nut : InstrumentColors.fret,
    );
    if (!isOpenPosition) {
      _drawText(
        canvas,
        '$first.',
        Offset(board.left / 2, fretY(first)),
        radius,
        ink,
      );
    }

    for (var s = 0; s < 6; s++) {
      final muted = shape.frets[s] < 0;
      canvas.drawLine(
        Offset(stringX(s), board.top),
        Offset(stringX(s), board.bottom),
        Paint()
          ..color = InstrumentColors.string.withValues(
            alpha: muted ? 0.3 : 0.95,
          )
          ..strokeWidth = 4 - s * 0.5,
      );
    }

    final brass = Paint()..color = InstrumentColors.brass;
    final barre = shape.barreFret;
    if (barre != null) {
      final from = shape.frets.indexWhere((f) => f >= 0);
      canvas.drawRRect(
        RRect.fromLTRBR(
          stringX(from) - radius,
          fretY(barre) - radius,
          stringX(5) + radius,
          fretY(barre) + radius,
          Radius.circular(radius),
        ),
        brass,
      );
    }
    for (var s = 0; s < 6; s++) {
      final fret = shape.frets[s];
      final above = Offset(stringX(s), board.top / 2 - 2);
      if (fret < 0) {
        final d = radius * 0.4;
        final cross = Paint()
          ..color = ink.withValues(alpha: 0.6)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(above - Offset(d, d), above + Offset(d, d), cross);
        canvas.drawLine(above - Offset(d, -d), above + Offset(d, -d), cross);
        continue;
      }
      final note = chord.toneName(GuitarShape.tuning[s] + fret, german: german);
      if (fret == 0) {
        canvas.drawCircle(
          above,
          radius * 0.85,
          Paint()
            ..color = ink.withValues(alpha: 0.6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        _drawText(canvas, note, above, radius * 0.85, ink);
      } else {
        final center = Offset(stringX(s), fretY(fret));
        canvas.drawCircle(center, radius, brass);
        _drawText(canvas, note, center, radius, InstrumentColors.onBrass);
      }
    }
  }

  @override
  bool shouldRepaint(_GuitarPainter old) =>
      old.chord != chord || old.german != german || old.ink != ink;
}

/// Zwei Oktaven ab C4.
class _PianoPainter extends CustomPainter {
  _PianoPainter(this.chord, this.german);

  final Chord chord;
  final bool german;

  static const _whites = [0, 2, 4, 5, 7, 9, 11];

  @override
  void paint(Canvas canvas, Size size) {
    final notes = chord.pianoNotes;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = InstrumentColors.ebony,
    );
    final keys = Rect.fromLTRB(
      size.width * 0.015,
      size.height * 0.08,
      size.width * 0.985,
      size.height * 0.965,
    );
    // Roter Filzstreifen wie am echten Klavier.
    canvas.drawRect(
      Rect.fromLTWH(keys.left, keys.top - 4, keys.width, 4),
      Paint()..color = const Color(0xFF9E2B35),
    );
    final width = keys.width / 14;

    void key(Rect rect, int note, Color color) {
      final r = RRect.fromRectAndCorners(
        rect,
        bottomLeft: Radius.circular(width * 0.16),
        bottomRight: Radius.circular(width * 0.16),
      );
      final pressed = notes.contains(note);
      canvas.drawRRect(
        r,
        Paint()..color = pressed ? InstrumentColors.brass : color,
      );
      if (pressed) {
        _drawText(
          canvas,
          chord.toneName(note, german: german),
          Offset(rect.center.dx, rect.bottom - width * 0.5),
          rect.width * 0.56,
          InstrumentColors.onBrass,
        );
      }
    }

    for (var i = 0; i < 14; i++) {
      key(
        Rect.fromLTWH(
          keys.left + i * width + 1,
          keys.top,
          width - 2,
          keys.height,
        ),
        60 + 12 * (i ~/ 7) + _whites[i % 7],
        InstrumentColors.ivory,
      );
    }
    for (var i = 0; i < 14; i++) {
      final step = i % 7;
      if (step == 2 || step == 6) continue; // kein Halbton nach E und H
      final rect = Rect.fromLTWH(
        keys.left + (i + 1) * width - width * 0.32,
        keys.top,
        width * 0.64,
        keys.height * 0.62,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(1.5),
          Radius.circular(width * 0.16),
        ),
        Paint()..color = InstrumentColors.ebony,
      );
      key(rect, 61 + 12 * (i ~/ 7) + _whites[step], const Color(0xFF2B2D34));
    }
  }

  @override
  bool shouldRepaint(_PianoPainter old) =>
      old.chord != chord || old.german != german;
}

/// Kleines Bild des Instruments für die Auswahl: liegendes Griffbrett bzw.
/// ein Stück Klaviatur.
class InstrumentArt extends CustomPainter {
  const InstrumentArt(this.instrument);

  final Instrument instrument;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    if (instrument == Instrument.guitar) {
      canvas.drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [InstrumentColors.woodTop, InstrumentColors.woodBottom],
          ).createShader(area),
      );
      final fretGap = size.width / 3.4;
      for (var f = 1; f <= 3; f++) {
        canvas.drawLine(
          Offset(f * fretGap, 0),
          Offset(f * fretGap, size.height),
          Paint()
            ..color = InstrumentColors.fret
            ..strokeWidth = 3,
        );
      }
      final gap = size.height / 6;
      for (var s = 0; s < 6; s++) {
        canvas.drawLine(
          Offset(0, (s + 0.5) * gap),
          Offset(size.width, (s + 0.5) * gap),
          Paint()
            ..color = InstrumentColors.string
            ..strokeWidth = 1 + s * 0.4,
        );
      }
      for (final (fret, string) in [(0.5, 1), (1.5, 3), (2.5, 4)]) {
        canvas.drawCircle(
          Offset(fret * fretGap, (string + 0.5) * gap),
          gap * 0.6,
          Paint()..color = InstrumentColors.brass,
        );
      }
      return;
    }
    canvas.drawRect(area, Paint()..color = InstrumentColors.ebony);
    final width = size.width / 7;
    for (var i = 0; i < 7; i++) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          i * width + 1,
          -8,
          (i + 1) * width - 1,
          size.height - 3,
          const Radius.circular(4),
        ),
        Paint()
          ..color = i.isEven && i < 5
              ? InstrumentColors.brass
              : InstrumentColors.ivory,
      );
    }
    for (final i in [1, 2, 4, 5, 6]) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          (i - 0.3) * width,
          -8,
          (i + 0.3) * width,
          size.height * 0.58,
          const Radius.circular(3),
        ),
        Paint()..color = InstrumentColors.ebony,
      );
    }
  }

  @override
  bool shouldRepaint(InstrumentArt old) => old.instrument != instrument;
}
