import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// Ko'rish tarixidagi yozuv: qaysi animening qaysi qismi qayerda to'xtagani.
class WatchEntry {
  final Anime anime;
  final int dataId, qism, posMs, ts;
  WatchEntry(this.anime, this.dataId, this.qism, this.posMs, this.ts);

  Map<String, dynamic> toJson() => {'anime': anime.raw, 'dataId': dataId, 'qism': qism, 'posMs': posMs, 'ts': ts};
  static WatchEntry fromJson(Map<String, dynamic> j) =>
      WatchEntry(Anime.fromJson(j['anime']), j['dataId'], j['qism'], j['posMs'], j['ts']);
}

/// Lokal saqlash: sevimlilar, ko'rish tarixi, AI device_id.
class Store {
  static SharedPreferences? _p;
  static Future<SharedPreferences> get _prefs async => _p ??= await SharedPreferences.getInstance();

  // ── Sevimlilar ──
  static Future<List<Anime>> favorites() async {
    final raw = (await _prefs).getString('favorites');
    if (raw == null) return [];
    return [for (final a in jsonDecode(raw) as List) Anime.fromJson(a)];
  }

  static Future<bool> isFavorite(int id) async => (await favorites()).any((a) => a.id == id);

  /// Holatni almashtiradi va yangi holatni qaytaradi.
  static Future<bool> toggleFavorite(Anime anime) async {
    final list = await favorites();
    final had = list.any((a) => a.id == anime.id);
    if (had) {
      list.removeWhere((a) => a.id == anime.id);
    } else {
      list.insert(0, anime);
    }
    await (await _prefs).setString('favorites', jsonEncode([for (final a in list) a.raw]));
    // Sinxron uchun: qachon qo'shilgan/olib tashlangani (boshqa qurilmadagi o'zgarish bilan solishtiriladi)
    await (await _prefs).setString('fav_times', jsonEncode({...await _favTimes(), '${anime.id}': _now()}));
    onChanged?.call();
    return !had;
  }

  // ── Akkaunt sinxroni (account.dart) ──
  /// Sevimli yoki tarix o'zgarganda chaqiriladi (Account.syncSoon).
  static void Function()? onChanged;
  static int _now() => DateTime.now().millisecondsSinceEpoch;

  static Future<Map<String, dynamic>> _favTimes() async =>
      jsonDecode((await _prefs).getString('fav_times') ?? '{}') as Map<String, dynamic>;

  /// Serverga yuboriladigan holat: sevimlilar (o'chirilganlari ham, vaqti bilan) va tarix.
  static Future<Map<String, dynamic>> syncPayload() async {
    final favs = await favorites();
    final times = await _favTimes();
    final onIds = {for (final a in favs) '${a.id}'};
    return {
      'fav': [
        // eski versiyada qo'shilgan (vaqtsiz) sevimlilar t=1: boshqa qurilmadagi har qanday o'zgarish ustun
        for (final a in favs) {'id': a.id, 't': times['${a.id}'] ?? 1, 'on': true, 'a': a.raw},
        for (final e in times.entries)
          if (!onIds.contains(e.key)) {'id': int.parse(e.key), 't': e.value, 'on': false},
      ],
      'hist': [for (final e in await history()) e.toJson()],
    };
  }

  /// Server birlashtirgan holatni lokal saqlashga yozadi.
  static Future<void> applySync(Map<String, dynamic> merged) async {
    final p = await _prefs;
    final fav = (merged['fav'] as Map<String, dynamic>? ?? {}).entries.toList()
      ..sort((a, b) => (b.value['t'] as int).compareTo(a.value['t'] as int));
    await p.setString('favorites', jsonEncode([for (final e in fav) if (e.value['on'] == true && e.value['a'] != null) e.value['a']]));
    await p.setString('fav_times', jsonEncode({for (final e in fav) e.key: e.value['t']}));
    final hist = (merged['hist'] as Map<String, dynamic>? ?? {}).values.toList()
      ..sort((a, b) => (b['ts'] as int).compareTo(a['ts'] as int));
    await p.setString('history', jsonEncode(hist.take(50).toList()));
  }

  // ── Ko'rish tarixi ──
  static Future<List<WatchEntry>> history() async {
    final raw = (await _prefs).getString('history');
    if (raw == null) return [];
    final list = [for (final e in jsonDecode(raw) as List) WatchEntry.fromJson(e)];
    return list..sort((a, b) => b.ts.compareTo(a.ts));
  }

  static Future<WatchEntry?> lastFor(int animeId) async {
    for (final e in await history()) {
      if (e.anime.id == animeId) return e;
    }
    return null;
  }

  static Future<void> saveProgress(Anime anime, int dataId, int qism, int posMs) async {
    final list = (await history())..removeWhere((e) => e.anime.id == anime.id);
    list.insert(0, WatchEntry(anime, dataId, qism, posMs, DateTime.now().millisecondsSinceEpoch));
    await (await _prefs).setString('history', jsonEncode([for (final e in list.take(50)) e.toJson()]));
    onChanged?.call();
  }

  // ── Yuklangan qismlar ma'lumoti (fayl nomida faqat dataId bor) ──
  static Future<Map<int, (Anime, int)>> episodeMeta() async {
    final raw = (await _prefs).getString('episode_meta');
    if (raw == null) return {};
    return {
      for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
        int.parse(e.key): (Anime.fromJson(e.value['anime']), e.value['qism'] as int),
    };
  }

  static Future<void> _saveMeta(Map<int, (Anime, int)> m) async => (await _prefs).setString(
    'episode_meta',
    jsonEncode({
      for (final e in m.entries) '${e.key}': {'anime': e.value.$1.raw, 'qism': e.value.$2},
    }),
  );

  static Future<void> rememberEpisode(Anime anime, int dataId, int qism) async =>
      _saveMeta((await episodeMeta())..[dataId] = (anime, qism));

  static Future<void> forgetEpisode(int dataId) async => _saveMeta((await episodeMeta())..remove(dataId));

  // ── Mavzu (dark/light/system) ──
  static Future<String?> themeMode() async => (await _prefs).getString('theme_mode');
  static Future<void> setThemeMode(String m) async => (await _prefs).setString('theme_mode', m);

  // ── Push bildirishnomalar (sukut: yoqilgan) ──
  static Future<bool> pushEnabled() async => (await _prefs).getBool('push_enabled') ?? true;
  static Future<void> setPushEnabled(bool on) async => (await _prefs).setBool('push_enabled', on);

  // ── AI uchun qurilma ID ──
  static Future<String> deviceId() async {
    final p = await _prefs;
    var id = p.getString('device_id');
    if (id == null) {
      final r = Random.secure();
      id = 'app-${List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
      await p.setString('device_id', id);
    }
    return id;
  }
}
