import 'package:material_ui/material_ui.dart';

/// Farben der Instrumente; in hellem und dunklem Design gleich.
abstract final class InstrumentColors {
  static const brass = Color(0xFFF2B63C);
  static const onBrass = Color(0xFF2A1C00);
  static const woodTop = Color(0xFF4A3026);
  static const woodBottom = Color(0xFF33201A);
  static const fret = Color(0xFFB9B4AC);
  static const string = Color(0xFFDCD8D0);
  static const nut = Color(0xFFF1EBDD);
  static const ebony = Color(0xFF1C1D22);
  static const ivory = Color(0xFFFCFCFA);
}

Color successColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF7FD69A)
    : const Color(0xFF1B7F43);

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF2B4A8B),
        brightness: brightness,
      ).copyWith(
        surface: dark ? const Color(0xFF11141B) : const Color(0xFFF3F5F9),
        surfaceContainer: dark ? const Color(0xFF1C212B) : Colors.white,
      );
  return ThemeData(
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
  );
}
