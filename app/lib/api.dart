import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Server manzili: flutter run --dart-define=API_BASE=https://sayt.up.railway.app
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8080');

class Anime {
  final int id;
  final String nom, janri, aniType, tavsif, yili, fandub;
  final int epCount, qidiruv;

  Anime.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        nom = j['nom'] ?? '',
        janri = j['janri'] ?? '',
        aniType = j['aniType'] ?? '',
        tavsif = j['tavsif'] ?? '',
        yili = '${j['yili'] ?? ''}',
        fandub = j['fandub'] ?? '',
        epCount = j['ep_count'] ?? 0,
        qidiruv = j['qidiruv'] ?? 0;

  String get poster => '$apiBase/poster/$id';
}

class Episode {
  final int dataId, qism;
  Episode.fromJson(Map<String, dynamic> j)
      : dataId = j['data_id'],
        qism = j['qism'];
}

class ApiError implements Exception {
  final int status;
  final String code;
  ApiError(this.status, this.code);
  @override
  String toString() => code == 'update_required' ? 'Ilovani yangilang' : 'Server xatosi ($code)';
}

class Api {
  static Future<Map<String, String>> appHeaders() async {
    final info = await PackageInfo.fromPlatform();
    return {
      'X-App-Package': info.packageName,
      'X-App-Version': info.version,
      'X-Firebase-AppCheck': await _appCheckToken(),
    };
  }

  // Token olinmasa bo'sh yuboriladi, server o'zi invalid_license qaytaradi
  static Future<String> _appCheckToken() async {
    try {
      return await FirebaseAppCheck.instance.getToken() ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<Map<String, dynamic>> _get(String path, {bool app = false}) async {
    final res = await http.get(Uri.parse('$apiBase$path'), headers: app ? await appHeaders() : null);
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (res.statusCode != 200) throw ApiError(res.statusCode, '${body['error']}');
    return body;
  }

  static Future<List<Anime>> animes({String q = ''}) async {
    final j = await _get('/api/animes?q=${Uri.encodeQueryComponent(q)}');
    return [for (final a in j['animes']) Anime.fromJson(a)];
  }

  static Future<List<Episode>> episodes(int animeId) async {
    final j = await _get('/api/app/episodes/$animeId', app: true);
    return [for (final e in j['episodes']) Episode.fromJson(e)];
  }
}
