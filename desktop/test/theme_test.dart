import 'package:app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test("mavzu nomini o'qish: noma'lum/bo'sh bo'lsa qorong'i", () {
    expect(parseThemeMode('light'), ThemeMode.light);
    expect(parseThemeMode('system'), ThemeMode.system);
    expect(parseThemeMode('dark'), ThemeMode.dark);
    expect(parseThemeMode(null), ThemeMode.dark);
    expect(parseThemeMode('xyz'), ThemeMode.dark);
  });
  test('getter ranglar tanlangan mavzuga ergashadi', () {
    themeMode.value = ThemeMode.light;
    expect(isLight, true);
    expect(bg, const Color(0xFFF6F4FB));
    themeMode.value = ThemeMode.dark;
    expect(bg, const Color(0xFF0D0B15));
    expect(buildTheme(light: true).brightness, Brightness.light);
  });
}
