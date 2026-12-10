import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'screens/anime_page.dart';
import 'store.dart';

const pushTopic = 'new_episodes';

/// Bildirishnoma ma'lumotidan anime_id (int yoki matn) — noto'g'ri bo'lsa null.
int? parseAnimeId(Map<String, dynamic> data) {
  final v = data['anime_id'];
  if (v is int) return v > 0 ? v : null;
  final n = int.tryParse('${v ?? ''}'.trim());
  return n != null && n > 0 ? n : null;
}

/// Sayt havolasidan anime_id: `https://animes.uz/poster/12` yoki `/poster/12`; boshqa yo'l bo'lsa null.
int? parseAnimeLink(String link) {
  final s = Uri.tryParse(link)?.pathSegments ?? const [];
  return s.length == 2 && s[0] == 'poster' ? parseAnimeId({'anime_id': s[1]}) : null;
}

/// Push: `new_episodes` topic'ga obuna, bosilganda anime sahifasini ochish.
// shortcut: ilova ochiq paytda kelgan bildirishnoma ko'rsatilmaydi (flutter_local_notifications kerak), talab bo'lsa qo'shiladi.
class Push {
  static final navigatorKey = GlobalKey<NavigatorState>();

  static Future<void> init() async {
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) await _open(initial.data);
    // App Links: ilova yopiq bo'lsa havola boshlang'ich yo'l bo'lib keladi, ochiq bo'lsa observer'ga
    WidgetsBinding.instance.addObserver(_LinkObserver());
    final linked = parseAnimeLink(WidgetsBinding.instance.platformDispatcher.defaultRouteName);
    if (linked != null) await openId(linked);
    if (await Store.pushEnabled()) await _subscribe();
  }

  /// Sozlamalardagi kalit. Ruxsat berilmasa false qaytaradi.
  static Future<bool> setEnabled(bool on) async {
    if (on) {
      if (!await _subscribe()) return false;
    } else {
      await FirebaseMessaging.instance.unsubscribeFromTopic(pushTopic);
    }
    await Store.setPushEnabled(on);
    return true;
  }

  static Future<bool> _subscribe() async {
    // Android 13+: POST_NOTIFICATIONS ruxsati so'raladi (pastroq versiyalarda darhol authorized)
    final s = await FirebaseMessaging.instance.requestPermission();
    if (s.authorizationStatus == AuthorizationStatus.denied) return false;
    await FirebaseMessaging.instance.subscribeToTopic(pushTopic);
    return true;
  }

  static Future<void> _open(Map<String, dynamic> data) async {
    final id = parseAnimeId(data);
    if (id != null) await openId(id);
  }

  /// Anime sahifasini id bo'yicha ochadi. Topilmasa (yoki internet yo'q) false.
  static Future<bool> openId(int id) async {
    try {
      final anime = (await Api.animes()).where((a) => a.id == id).firstOrNull;
      if (anime == null) return false;
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => AnimePage(anime)));
      return true;
    } catch (_) {
      return false; // internet yo'q: ilova shunchaki bosh sahifada ochiladi
    }
  }
}

class _LinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    final id = parseAnimeLink(routeInformation.uri.toString());
    if (id == null) return false;
    await Push.openId(id);
    return true;
  }
}
