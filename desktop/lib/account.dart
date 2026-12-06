import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart' show apiBase;
import 'store.dart';

/// AnimeUZ akkaunti: Telegram yoki Google bilan kirish (ikkalasi bitta akkauntga ulanadi)
/// va sevimlilar / ko'rish tarixini serverdagi akkaunt orqali barcha qurilmalarda sinxronlash.
/// Server tomoni: app_accounts.py, /api/account/*.
class Account {
  /// Kirilgan akkaunt ({name, photo, telegram, google}) yoki null.
  static final info = ValueNotifier<Map<String, dynamic>?>(null);
  static String? _token;
  static Timer? _debounce;
  static bool _syncing = false;

  static Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString('account_token');
    final cached = p.getString('account_info');
    if (_token != null && cached != null) info.value = jsonDecode(cached);
    Store.onChanged = syncSoon;
    if (_token != null) unawaited(sync().catchError((_) {}));
  }

  static Map<String, String> get _auth => {if (_token != null) 'Authorization': 'Bearer $_token'};

  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) async {
    final req = http.Request(method, Uri.parse('$apiBase$path'))
      ..headers.addAll({..._auth, 'Content-Type': 'application/json'});
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 30)));
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (res.statusCode == 401) await _forget(); // token bekor qilingan (o'chirilgan akkaunt yoki boshqa qurilmadan chiqilgan)
    if (res.statusCode != 200 || j['ok'] == false) throw Exception(j['error'] ?? 'Server xatosi');
    return j;
  }

  /// [method]: 'telegram' yoki 'google'. Kirilgan bo'lsa — shu usul joriy akkauntga ulanadi.
  /// Bot yoki brauzerda tasdiqlanguncha kutadi; [cancelled] true qaytarsa to'xtaydi.
  static Future<void> login(String method, {bool Function()? cancelled}) async {
    final start = await _call('POST', '/api/account/login/start');
    final code = start['code'] as String;
    await launchUrl(Uri.parse(start['${method}_url']), mode: LaunchMode.externalApplication);
    final until = DateTime.now().add(Duration(seconds: (start['expires_in'] as num?)?.toInt() ?? 600));
    while (DateTime.now().isBefore(until)) {
      await Future.delayed(const Duration(seconds: 2));
      if (cancelled?.call() ?? false) return;
      final Map<String, dynamic> st;
      try {
        st = await _call('GET', '/api/account/login/status?code=${Uri.encodeQueryComponent(code)}');
      } catch (_) {
        continue; // tarmoq uzilishi — kutishda davom etamiz
      }
      switch (st['status']) {
        case 'pending':
          continue;
        case 'approved':
          _token = st['token'];
          await _remember(st['account']);
          await sync();
          return;
        case 'rejected':
          throw Exception(st['error'] ?? 'Rad etildi');
        default:
          throw Exception("Kirish vaqti tugadi. Qaytadan urinib ko'ring.");
      }
    }
    throw Exception("Kirish vaqti tugadi. Qaytadan urinib ko'ring.");
  }

  static Future<void> _remember(Map<String, dynamic> account) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('account_token', _token!);
    await p.setString('account_info', jsonEncode(account));
    info.value = account;
  }

  static Future<void> _forget() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('account_token');
    await p.remove('account_info');
    _token = null;
    info.value = null;
  }

  /// Lokal holatni serverga yuboradi va birlashtirilgan natijani qabul qiladi.
  static Future<void> sync() async {
    if (_token == null || _syncing) return;
    _syncing = true;
    try {
      final merged = await _call('POST', '/api/account/sync', await Store.syncPayload());
      await Store.applySync(merged);
      final me = await _call('GET', '/api/account/me');
      await _remember(me['account']);
    } finally {
      _syncing = false;
    }
  }

  /// Ko'rish paytida progress tez-tez saqlanadi — serverga ko'pi bilan 30 soniyada bir yuboriladi.
  static void syncSoon() {
    if (_token == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 30), () => sync().catchError((_) {}));
  }

  static Future<void> logout() async {
    try {
      await sync();
      await _call('POST', '/api/account/logout');
    } catch (_) {}
    await _forget();
  }

  /// Akkaunt va serverdagi sinxron ma'lumot butunlay o'chiriladi (qurilmadagi tarix qoladi).
  static Future<void> deleteAccount() async {
    await _call('DELETE', '/api/account');
    await _forget();
  }
}
