import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'chords.dart';

class ChordDiagram extends StatelessWidget {
  const ChordDiagram({
    super.key,
    required this.chord,
    required this.instrument,
  });

  final Chord chord;
  final Instrument instrument;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final guitar = instrument == Instrument.guitar;
    return AspectRatio(
      aspectRatio: guitar ? 0.85 : 2.4,
      child: CustomPaint(
        painter: guitar
            ? _GuitarPainter(chord.guitarShape, scheme)
            : _PianoPainter(chord.pianoNotes, scheme),
      ),
    );
  }
}

class _GuitarPainter extends CustomPainter {
  _GuitarPainter(this.shape, this.scheme);

  final GuitarShape shape;
  final ColorScheme scheme;

  static const _fretCount = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final left = size.width * 0.16;
    final right = size.width * 0.92;
    final top = size.height * 0.13;
    final bottom = size.height * 0.98;
    final stringGap = (right - left) / 5;
    final fretGap = (bottom - top) / _fretCount;
    final radius = min(stringGap, fretGap) * 0.36;
    final first = shape.firstFret;

    final line = Paint()
      ..color = scheme.outline
      ..strokeWidth = 2;
    for (var s = 0; s < 6; s++) {
      final x = left + s * stringGap;
      canvas.drawLine(Offset(x, top), Offset(x, bottom), line);
    }
    for (var f = 0; f <= _fretCount; f++) {
      final y = top + f * fretGap;
      canvas.drawLine(Offset(left, y), Offset(right, y), line);
    }
    if (first == 1) {
      canvas.drawLine(
        Offset(left - 1, top),
        Offset(right + 1, top),
        Paint()
          ..color = scheme.onSurface
          ..strokeWidth = 7,
      );
    } else {
      _text(
        canvas,
        '$first',
        Offset(left / 2 - radius * 0.3, top + fretGap / 2),
        radius * 1.5,
        scheme.onSurface,
      );
    }

    final dot = Paint()..color = scheme.primary;
    double fretY(int fret) => top + (fret - first + 0.5) * fretGap;
    final barre = shape.barreFret;
    if (barre != null) {
      final from = shape.frets.indexWhere((f) => f >= 0);
      canvas.drawRRect(
        RRect.fromLTRBR(
          left + from * stringGap - radius,
          fretY(barre) - radius,
          right + radius,
          fretY(barre) + radius,
          Radius.circular(radius),
        ),
        dot,
      );
    }
    for (var s = 0; s < 6; s++) {
      final fret = shape.frets[s];
      final x = left + s * stringGap;
      if (fret > 0) {
        canvas.drawCircle(Offset(x, fretY(fret)), radius, dot);
      } else {
        _text(
          canvas,
          fret == 0 ? '○' : '✕',
          Offset(x, top / 2),
          radius * 1.4,
          fret == 0 ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }
    }
  }

  void _text(Canvas canvas, String text, Offset center, double size, Color c) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: c, fontSize: size, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_GuitarPainter old) =>
      old.shape != shape || old.scheme != scheme;
}

/// Zwei Oktaven ab C4.
class _PianoPainter extends CustomPainter {
  _PianoPainter(this.notes, this.scheme);

  final List<int> notes;
  final ColorScheme scheme;

  static const _whites = [0, 2, 4, 5, 7, 9, 11];

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / 14;
    final border = Paint()
      ..color = Colors.black54
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    void key(Rect rect, int note, Color color, double dotRadius) {
      final r = RRect.fromRectAndCorners(
        rect,
        bottomLeft: const Radius.circular(5),
        bottomRight: const Radius.circular(5),
      );
      final pressed = notes.contains(note);
      canvas.drawRRect(r, Paint()..color = pressed ? scheme.primary : color);
      canvas.drawRRect(r, border);
      if (pressed) {
        canvas.drawCircle(
          Offset(rect.center.dx, rect.bottom - dotRadius * 2.2),
          dotRadius,
          Paint()..color = scheme.onPrimary,
        );
      }
    }

    for (var i = 0; i < 14; i++) {
      key(
        Rect.fromLTWH(i * width, 0, width, size.height),
        60 + 12 * (i ~/ 7) + _whites[i % 7],
        Colors.white,
        width * 0.2,
      );
    }
    for (var i = 0; i < 14; i++) {
      final step = i % 7;
      if (step == 2 || step == 6) continue; // kein Halbton nach E und H
      key(
        Rect.fromLTWH(
          (i + 1) * width - width * 0.3,
          0,
          width * 0.6,
          size.height * 0.62,
        ),
        61 + 12 * (i ~/ 7) + _whites[step],
        const Color(0xFF222222),
        width * 0.15,
      );
    }
  }

  @override
  bool shouldRepaint(_PianoPainter old) =>
      old.notes != notes || old.scheme != scheme;
}
