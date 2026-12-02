import 'package:material_ui/material_ui.dart';

// Sayt (style.css) ranglari
const bg = Color(0xFF0D0B15);
const card = Color(0xFF1B172A);
const card2 = Color(0xFF241F38);
const accent = Color(0xFFFF6B4A);
const accent2 = Color(0xFFE8476B);
const violet = Color(0xFF8B7BFF);
const green = Color(0xFF3EE6A8);
const gold = Color(0xFFFFC46B);
const muted = Color(0x9EBDB5DA);
const border = Color(0x16FFFFFF);

const gradAccent = LinearGradient(colors: [Color(0xFFFF8A5C), accent, accent2]);
const gradViolet = LinearGradient(colors: [Color(0xFFA597FF), violet, Color(0xFF6A5CF0)]);

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(primary: accent, secondary: violet, surface: card),
    appBarTheme: const AppBarTheme(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xF20D0B15),
      indicatorColor: accent.withValues(alpha: .18),
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? Colors.white : muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? accent : muted)),
    ),
    chipTheme: base.chipTheme.copyWith(backgroundColor: card, side: BorderSide.none, selectedColor: accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      hintStyle: const TextStyle(color: muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
    }),
  );
}
