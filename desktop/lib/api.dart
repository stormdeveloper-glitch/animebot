import 'dart:convert';

import 'package:http/http.dart' as http;

/// Server manzili: --dart-define=API_BASE=... (sukut: ishlayotgan sayt)
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://animes.uz');

String absUrl(String url) => url.startsWith('/') ? '$apiBase$url' : url;

class Anime {
  final Map<String, dynamic> raw; // sevimlilar/tarixda shu holicha saqlanadi
  final int id;
  final String nom, janri, aniType, tavsif, yili, fandub, yoshToifa;
  final int epCount, qidiruv;

  Anime.fromJson(Map<String, dynamic> j)
      : raw = j,
        id = j['id'],
        nom = j['nom'] ?? '',
        janri = j['janri'] ?? '',
        aniType = j['aniType'] ?? '',
        tavsif = j['tavsif'] ?? '',
        yili = '${j['yili'] ?? ''}',
        fandub = j['fandub'] ?? '',
        yoshToifa = j['yosh_toifa'] ?? '',
        epCount = j['ep_count'] ?? 0,
        qidiruv = j['qidiruv'] ?? 0;

  String get poster => '$apiBase/poster/$id';
  bool get ongoing => aniType.toLowerCase().contains('ongoing');
}

class Episode {
  final int dataId, qism;
  Episode(this.dataId, this.qism);
  Episode.fromJson(Map<String, dynamic> j)
      : dataId = j['data_id'],
        qism = j['qism'];
}

class Stats {
  final int users, animes, eps;
  Stats.fromJson(Map<String, dynamic> j)
      : users = j['users'] ?? 0,
        animes = j['animes'] ?? 0,
        eps = j['eps'] ?? 0;
}

class Admin {
  final String name, username, link, photo;
  final bool isSuper;
  Admin.fromJson(Map<String, dynamic> j)
      : name = j['name'] ?? '',
        username = j['username'] ?? '',
        link = j['link'] ?? '',
        photo = absUrl(j['photo'] ?? ''),
        isSuper = j['is_super'] == true;
}

class Edit {
  final int id;
  final String title, description, author, videoUrl, thumbUrl;
  final List<String> tags;
  Edit.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        title = j['title'] ?? '',
        description = j['description'] ?? '',
        author = j['author'] ?? '',
        videoUrl = absUrl(j['video_url'] ?? ''),
        thumbUrl = absUrl(j['thumbnail_url'] ?? ''),
        tags = [for (final t in j['tags'] ?? const []) '$t'];
}

class GlobalAnime {
  final int id;
  final String title, native, cover, banner, description, status, format, siteUrl;
  final int? score, episodes, year;
  final List<String> genres;
  GlobalAnime.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        title = j['title'] ?? '',
        native = j['title_native'] ?? '',
        // server keshidagi tiniq nusxa, bo'lmasa AniList URL
        cover = absUrl(j['poster_url'] ?? j['cover'] ?? ''),
        banner = j['banner'] ?? '',
        description = j['description'] ?? '',
        status = j['status'] ?? '',
        format = j['format'] ?? '',
        siteUrl = j['site_url'] ?? '',
        score = j['score'],
        episodes = j['episodes'],
        year = j['year'],
        genres = [for (final g in j['genres'] ?? const []) '$g'];
}

class ApiError implements Exception {
  final int status;
  final String code;
  ApiError(this.status, this.code);
  @override
  String toString() => switch (code) {
        _ => code,
      };
}

class Api {
  static Map<String, dynamic> _decode(http.Response res) {
    // 502/504 kabi javoblar JSON emas (proksi sahifasi) — xom FormatException o'rniga tushunarli xabar
    if (res.statusCode >= 500) throw ApiError(res.statusCode, "Server javob bermadi, birozdan so'ng qayta urining");
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (res.statusCode != 200 || body['ok'] == false) {
      throw ApiError(res.statusCode, '${body['error'] ?? 'Server xatosi'}');
    }
    return body;
  }

  static Future<Map<String, dynamic>> _get(String path) async {
    // timeout: server osilib qolsa ekran abadiy "yuklanmoqda"da qolmasin
    Future<http.Response> get() => http.get(Uri.parse('$apiBase$path')).timeout(const Duration(seconds: 20));
    final res = await get();
    // server ba'zan birinchi so'rovda 504 qaytaradi (sovuq kesh) — bir marta qayta so'raymiz
    return _decode(res.statusCode >= 500 ? await get() : res);
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async => _decode(await http
      .post(Uri.parse('$apiBase$path'), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)));

  static String _q(String s) => Uri.encodeQueryComponent(s);

  // Google Play "Sexual content" siyosati: xentai ilovada ko'rsatilmaydi (sayt/bot o'zgarmaydi)
  static final _hentai = RegExp(r'xentai|hentai', caseSensitive: false);
  static bool isHentai(String genres) => _hentai.hasMatch(genres);

  // Kompyuter versiyasi: App Check yo'q, saytning o'zi ishlatadigan ochiq API olinadi (18+ ni ilova o'zi yashiradi)
  /// data_id -> /media/ manzili (Telegram proxy shu yerdan yuklaydi).
  static final publicStreams = <int, String>{};

  static Future<List<Anime>> animes({String q = ''}) async {
    final j = await _get('/api/animes?q=${_q(q)}');
    return [for (final a in j['animes']) Anime.fromJson(a)]
        .where((a) => !isHentai(a.janri) && a.yoshToifa != '18+')
        .toList();
  }

  static Future<List<Episode>> episodes(int animeId) async {
    final j = await _get('/api/episodes/$animeId');
    final out = <Episode>[];
    for (final e in j['episodes'] ?? const []) {
      if (e['video_url'] == null) continue; // server bera olmaydigan (juda katta) qism
      publicStreams[e['data_id']] = absUrl(e['video_url']);
      out.add(Episode.fromJson(e));
    }
    return out;
  }

  static Future<Stats> stats() async => Stats.fromJson(await _get('/api/stats'));

  static Future<List<Admin>> admins() async => [for (final a in (await _get('/api/admins'))['admins']) Admin.fromJson(a)];

  static Future<String> botUsername() async => '${(await _get('/api/bot-info'))['username'] ?? ''}';

  static Future<void> report(String type, String name, String username, String message) =>
      _post('/api/report', {'type': type, 'name': name, 'username': username, 'message': message});

  static Future<List<Edit>> edits({String q = '', String tag = ''}) async {
    final j = await _get('/api/anime-edits?q=${_q(q)}&tag=${_q(tag)}');
    return [for (final e in j['edits']) Edit.fromJson(e)];
  }

  static Future<String> aiChat(String message, String deviceId) async =>
      '${(await _post('/api/ai/chat', {'message': message, 'device_id': deviceId}))['reply'] ?? ''}';

  /// (qolgan, limit)
  static Future<(int, int)> aiQuota(String deviceId) async {
    final j = await _get('/api/ai/quota?device_id=${_q(deviceId)}');
    return ((j['remaining'] ?? 0) as int, (j['limit'] ?? 0) as int);
  }

  static Future<List<GlobalAnime>> anilistSearch(String q) async {
    final j = await _get('/api/anilist/search?q=${_q(q)}&per=24');
    return [for (final a in j['results']) GlobalAnime.fromJson(a)].where((a) => !isHentai(a.genres.join(','))).toList();
  }

  static Future<GlobalAnime> anilistDetail(int id) async =>
      GlobalAnime.fromJson((await _get('/api/anilist/detail?id=$id'))['result']);
}
