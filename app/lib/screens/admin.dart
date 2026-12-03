import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Saytdagi admin panel bilan bir xil kirish: login + parol + adminlar ro'yxatidagi Telegram ID
/// + Telegram'da tasdiqlash (2FA). Hamma tekshiruv serverda; sessiya faqat xotirada turadi.
class AdminApi {
  static String? _cookie; // animeuz_admin_session=...

  static bool get loggedIn => _cookie != null;

  static Map<String, dynamic> _decode(http.Response r) {
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode == 401) _cookie = null; // sessiya tugagan
    if (r.statusCode != 200 || j['ok'] == false) throw ApiError(r.statusCode, '${j['error'] ?? 'Server xatosi'}');
    return j;
  }

  static Future<String> login(String login, String password, String telegramId) async {
    final r = await http.post(Uri.parse('$apiBase/api/admin/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'login': login, 'password': password, 'telegram_id': telegramId}));
    return '${_decode(r)['session_id']}';
  }

  /// pending | approved | denied | expired ...
  static Future<String> status(String sessionId) async {
    final r = await http
        .get(Uri.parse('$apiBase/api/admin/login/status?session_id=${Uri.encodeQueryComponent(sessionId)}'));
    final status = '${_decode(r)['status']}';
    final m = RegExp(r'animeuz_admin_session=[^;,\s]+').firstMatch(r.headers['set-cookie'] ?? '');
    if (status == 'approved' && m != null) _cookie = m.group(0);
    return status;
  }

  static Future<Map<String, dynamic>> get(String path) async =>
      _decode(await http.get(Uri.parse('$apiBase$path'), headers: {'Cookie': _cookie ?? ''}));

  static Future<void> logout() async {
    final c = _cookie;
    _cookie = null;
    if (c == null) return;
    try {
      await http.post(Uri.parse('$apiBase/api/admin/logout'), headers: {'Cookie': c});
    } catch (_) {}
  }
}

/// Ko'proq → Admin panel: kirmagan bo'lsa login, kirgan bo'lsa panel.
Widget adminEntry() => AdminApi.loggedIn ? const AdminPanelScreen() : const AdminLoginScreen();

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});
  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _login = TextEditingController(), _pass = TextEditingController(), _tg = TextEditingController();
  bool _busy = false, _waiting = false;
  String? _error;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    _login.dispose();
    _pass.dispose();
    _tg.dispose();
    super.dispose();
  }

  void _fail(String msg) => setState(() {
        _waiting = _busy = false;
        _error = msg;
      });

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sid = await AdminApi.login(_login.text.trim(), _pass.text, _tg.text.trim());
      _pass.clear();
      setState(() => _waiting = true);
      final started = DateTime.now();
      _poll = Timer.periodic(const Duration(seconds: 2), (t) async {
        try {
          final s = await AdminApi.status(sid);
          if (!mounted) return t.cancel();
          if (s == 'approved' && AdminApi.loggedIn) {
            t.cancel();
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminPanelScreen()));
          } else if (s != 'pending' || DateTime.now().difference(started).inMinutes >= 5) {
            t.cancel();
            _fail(s == 'denied' ? "Telegram'da rad etildi" : 'Tasdiqlash muddati tugadi, qayta urining');
          }
        } catch (e) {
          t.cancel();
          if (mounted) _fail('$e');
        }
      });
    } catch (e) {
      _fail('$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Admin panel')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Icon(Icons.admin_panel_settings_rounded, size: 64, color: violet),
          const SizedBox(height: 10),
          const Text('Faqat adminlar uchun',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text("Kirish Telegram'dagi tasdiqlash bilan himoyalangan",
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
          const SizedBox(height: 22),
          if (_waiting) ...[
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 14),
            const Text("Telegram botga tasdiqlash xabari yuborildi.\n\"Tasdiqlash\" tugmasini bosing.",
                textAlign: TextAlign.center),
          ] else ...[
            TextField(controller: _login, decoration: const InputDecoration(hintText: 'Login')),
            const SizedBox(height: 10),
            TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(hintText: 'Parol')),
            const SizedBox(height: 10),
            TextField(
                controller: _tg, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Telegram ID')),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : _submit,
              child: const Text('Kirish'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: accent2)),
          ],
        ]),
      );
}

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});
  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  late Future<Map<String, dynamic>> _stats = AdminApi.get('/api/admin/stats');
  late Future<Map<String, dynamic>> _animes = AdminApi.get('/api/admin/animes');
  late final Future<Map<String, dynamic>> _users = AdminApi.get('/api/admin/users');
  Timer? _debounce;
  bool _kicked = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _logout() async {
    await AdminApi.logout();
    if (mounted) Navigator.pop(context);
  }

  // Sessiya tugasa (401) login ekraniga qaytaramiz
  Widget _error(Object? error) {
    if (error is ApiError && error.status == 401 && !_kicked) {
      _kicked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminLoginScreen()));
      });
    }
    return EmptyState(Icons.error_outline_rounded, '$error');
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Admin panel'),
            actions: [IconButton(tooltip: 'Chiqish', onPressed: _logout, icon: const Icon(Icons.logout_rounded))],
            bottom: const TabBar(tabs: [Tab(text: 'Statistika'), Tab(text: 'Animelar'), Tab(text: 'Foydalanuvchilar')]),
          ),
          body: TabBarView(children: [_statsTab(), _animesTab(), _usersTab()]),
        ),
      );

  Widget _statsTab() => FutureBuilder<Map<String, dynamic>>(
        future: _stats,
        builder: (_, s) {
          if (s.hasError) return _error(s.error);
          final d = s.data;
          if (d == null) return const Center(child: CircularProgressIndicator());
          final items = [
            (Icons.people_alt_rounded, 'Foydalanuvchilar', d['users'], violet),
            (Icons.workspace_premium_rounded, 'VIP', d['vip'], gold),
            (Icons.movie_filter_rounded, 'Animelar', d['animes'], accent),
            (Icons.video_library_rounded, 'Qismlar', d['eps'], green),
          ];
          return RefreshIndicator(
            onRefresh: () async => setState(() => _stats = AdminApi.get('/api/admin/stats')),
            child: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.4,
              children: [
                for (final (i, it) in items.indexed)
                  FadeSlideIn(
                    index: i,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(it.$1, color: it.$4, size: 28),
                        const SizedBox(height: 6),
                        Text('${it.$3 ?? 0}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                        Text(it.$2, style: const TextStyle(color: muted, fontSize: 12)),
                      ]),
                    ),
                  ),
              ],
            ),
          );
        },
      );

  Widget _animesTab() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            decoration: const InputDecoration(hintText: 'Anime qidirish', prefixIcon: Icon(Icons.search_rounded)),
            onChanged: (q) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                if (!mounted) return;
                setState(() => _animes = AdminApi.get('/api/admin/animes?q=${Uri.encodeQueryComponent(q.trim())}'));
              });
            },
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _animes,
            builder: (_, s) {
              if (s.hasError) return _error(s.error);
              final list = (s.data?['animes'] as List?)?.cast<Map<String, dynamic>>();
              if (list == null) return const Center(child: CircularProgressIndicator());
              if (list.isEmpty) return const EmptyState(Icons.search_off_rounded, 'Topilmadi');
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final a = list[i];
                  final addUrl = '${a['add_episode_url'] ?? ''}';
                  return Material(
                    color: card,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(width: 40, height: 56, child: PosterImage('$apiBase/poster/${a['id']}')),
                      ),
                      title: Text('${a['nom']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('ID ${a['id']} · ${a['ep_count']} qism · ${a['aniType'] ?? ''}',
                          style: const TextStyle(color: muted, fontSize: 12)),
                      trailing: addUrl.isEmpty
                          ? null
                          : IconButton(
                              tooltip: "Botda qism qo'shish",
                              icon: const Icon(Icons.add_circle_outline_rounded, color: accent),
                              onPressed: () => launchUrl(Uri.parse(addUrl), mode: LaunchMode.externalApplication),
                            ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]);

  Widget _usersTab() => FutureBuilder<Map<String, dynamic>>(
        future: _users,
        builder: (_, s) {
          if (s.hasError) return _error(s.error);
          final list = (s.data?['users'] as List?)?.cast<Map<String, dynamic>>();
          if (list == null) return const Center(child: CircularProgressIndicator());
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final u = list[i];
              final banned = '${u['ban']}' == '1' || u['ban'] == true;
              return Material(
                color: card,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  leading: Icon(banned ? Icons.block_rounded : Icons.person_rounded, color: banned ? accent2 : violet),
                  title: Text('${u['user_id']}'),
                  subtitle: Text('${u['status'] ?? ''}', style: const TextStyle(color: muted)),
                  trailing: banned ? const Tag('Ban', color: Color(0x55E8476B)) : null,
                ),
              );
            },
          );
        },
      );
}
