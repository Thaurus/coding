# Akkordtrainer

Zeigt einen Akkord an, hört über das Mikrofon zu und springt zum nächsten,
sobald er richtig gespielt wurde. Für Klavier und Gitarre.

## Auf dem Handy starten

Entwickleroptionen und USB-Debugging einschalten, Handy anschließen, dann:

    flutter run --release

Oder eine APK bauen: `flutter build apk --release`
(liegt danach unter `build/app/outputs/flutter-apk/app-release.apk`).

## Aufbau

- `lib/chords.dart` – Akkorde, Griffe, Zufallsreihenfolge
- `lib/songs.dart` – Lieder mit Text; neue einfach dort ergänzen
- `lib/chord_detector.dart` – Erkennung (Spektrum → Töne → Vergleich)
- `lib/practice_screen.dart` – Übungsbildschirm
- `lib/diagrams.dart` – Griffbild und Klaviatur
- `lib/theme.dart` – Farben
- `lib/progress.dart` – Zeiten je Akkord und Bestwerte
- `lib/mic.dart` – Mikrofon
- `tool/eval.dart` – misst die Trefferquote mit echten Instrumentenaufnahmen

Es zählt nur, *welche* Töne klingen, nicht in welcher Lage: Umkehrungen und
andere Griffe desselben Akkords gelten als richtig.
