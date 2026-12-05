import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';

import 'store.dart';

/// Tanlangan mavzu (standart: qorong'i). Sozlamalarda o'zgaradi.
final themeMode = ValueNotifier(ThemeMode.dark);

ThemeMode parseThemeMode(String? s) => ThemeMode.values.firstWhere((m) => m.name == s, orElse: () => ThemeMode.dark);

bool get isLight => switch (themeMode.value) {
      ThemeMode.light => true,
      ThemeMode.dark => false,
      ThemeMode.system => PlatformDispatcher.instance.platformBrightness == Brightness.light,
    };

Future<void> loadThemeMode() async => themeMode.value = parseThemeMode(await Store.themeMode());

Future<void> setThemeMode(ThemeMode m) async {
  themeMode.value = m;
  rebuildAll();
  await Store.setThemeMode(m.name);
}

/// Pastdagi ranglar getter: ular `Theme.of` orqali emas, shuning uchun mavzu almashganda hamma qayta quriladi.
void rebuildAll() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}

// Sayt (style.css) ranglari; aksentlar ikkala mavzuda bir xil
Color get bg => isLight ? const Color(0xFFF6F4FB) : const Color(0xFF0D0B15);
Color get card => isLight ? const Color(0xFFFFFFFF) : const Color(0xFF1B172A);
Color get card2 => isLight ? const Color(0xFFEEEAF7) : const Color(0xFF241F38);
Color get muted => isLight ? const Color(0xFF6E6787) : const Color(0x9EBDB5DA);
Color get border => isLight ? const Color(0x1A000000) : const Color(0x16FFFFFF);
Color get fg => isLight ? const Color(0xFF16131F) : Colors.white;
const accent = Color(0xFFFF6B4A);
const accent2 = Color(0xFFE8476B);
const violet = Color(0xFF8B7BFF);
const green = Color(0xFF3EE6A8);
const gold = Color(0xFFFFC46B);

const gradAccent = LinearGradient(colors: [Color(0xFFFF8A5C), accent, accent2]);
const gradViolet = LinearGradient(colors: [Color(0xFFA597FF), violet, Color(0xFF6A5CF0)]);

ThemeData buildTheme({bool light = false}) {
  final base = ThemeData(brightness: light ? Brightness.light : Brightness.dark, useMaterial3: true);
  final bg = light ? const Color(0xFFF6F4FB) : const Color(0xFF0D0B15);
  final card = light ? Colors.white : const Color(0xFF1B172A);
  final muted = light ? const Color(0xFF6E6787) : const Color(0x9EBDB5DA);
  final fg = light ? const Color(0xFF16131F) : Colors.white;
  return base.copyWith(
    scaffoldBackgroundColor: bg,
    colorScheme: light
        ? ColorScheme.light(primary: accent, secondary: violet, surface: card, onSurface: fg)
        : ColorScheme.dark(primary: accent, secondary: violet, surface: card),
    appBarTheme: AppBarTheme(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg.withValues(alpha: .95),
      indicatorColor: accent.withValues(alpha: .18),
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? fg : muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? accent : muted)),
    ),
    chipTheme: base.chipTheme.copyWith(backgroundColor: card, side: BorderSide.none, selectedColor: accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      hintStyle: TextStyle(color: muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
    }),
  );
}
