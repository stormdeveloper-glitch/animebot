import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../account.dart';
import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../video_cache.dart';
import '../widgets.dart';
import 'admin.dart';
import 'global_search.dart';
import 'home.dart' show fmtMs;
import 'player.dart';
import 'settings.dart';

const _showAdmin = bool.fromEnvironment('SHOW_ADMIN');

void _push(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Color, VoidCallback)>[
      (Icons.favorite_rounded, 'Sevimlilar', 'Saqlangan animelar', accent2, () => _push(context, const FavoritesScreen())),
      (Icons.download_done_rounded, 'Yuklanganlar', "Internetsiz ko'rish", green, () => _push(context, const DownloadsScreen())),
      (Icons.history_rounded, "Ko'rish tarixi", 'Qayerda to\'xtagansiz', violet, () => _push(context, const HistoryScreen())),
      (Icons.public_rounded, 'Global qidiruv', 'AniList bazasi', green, () => _push(context, const GlobalSearchScreen())),
      (Icons.photo_library_rounded, 'Galereya', 'Barcha posterlar', gold, () => _push(context, const GalleryScreen())),
      (Icons.sports_esports_rounded, "O'yinlar", 'Karta jangi, Taxminlash', accent, () => _push(context, const GamesScreen())),
      (Icons.shield_rounded, 'Adminlar', 'Jamoa', violet, () => _push(context, const AdminsScreen())),
      (Icons.feedback_rounded, 'Shikoyat / Taklif', 'Adminga yozish', accent2, () => _push(context, const ReportScreen())),
      (Icons.settings_rounded, 'Sozlamalar', 'Kesh, versiya', muted, () => _push(context, const SettingsScreen())),
      // Play versiyada yo'q (tekshiruvchi Telegram 2FA'dan o'ta olmaydi); adminlar saytdan foydalanadi
      if (_showAdmin)
        (Icons.admin_panel_settings_rounded, 'Admin panel', 'Faqat adminlar uchun', gold, () => _push(context, adminEntry())),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          const _AccountCard(),
          const SizedBox(height: 12),
          const _BotCard(),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++)
            FadeSlideIn(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Material(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                          color: items[i].$4.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
                      child: Icon(items[i].$1, color: items[i].$4),
                    ),
                    title: Text(items[i].$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(items[i].$3, style: TextStyle(color: muted, fontSize: 12)),
                    trailing: Icon(Icons.chevron_right_rounded, color: muted),
                    onTap: items[i].$5,
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

// ── Akkaunt: Telegram / Google bilan kirish va sinxron ──
class _AccountCard extends StatelessWidget {
  const _AccountCard();

  static Future<void> _login(BuildContext context, String method) async {
    final messenger = ScaffoldMessenger.of(context);
    var cancelled = false;
    final nav = Navigator.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 16),
          Expanded(
              child: Text(method == 'telegram'
                  ? "Telegram botda «Tasdiqlash» tugmasini bosing..."
                  : "Brauzerda Google akkauntingizni tanlang...")),
        ]),
        actions: [
          TextButton(
              onPressed: () {
                cancelled = true;
                nav.pop();
              },
              child: const Text('Bekor qilish')),
        ],
      ),
    );
    try {
      await Account.login(method, cancelled: () => cancelled);
      if (cancelled) return;
      nav.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Akkauntga kirildi, ma\'lumotlar sinxronlandi')));
    } catch (e) {
      if (cancelled) return;
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
  }

  static Future<void> _run(BuildContext context, Future<void> Function() f, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await f();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
  }

  static Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("Akkauntni o'chirish"),
        content: const Text(
            "Akkaunt va serverdagi sinxron ma'lumotlar butunlay o'chiriladi. Bu qurilmadagi tarix va sevimlilar qoladi."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("O'chirish", style: TextStyle(color: accent2))),
        ],
      ),
    );
    if (ok == true && context.mounted) await _run(context, Account.deleteAccount, "Akkaunt o'chirildi");
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Account.info,
        builder: (context, a, _) {
          final box = BoxDecoration(color: card, borderRadius: BorderRadius.circular(24));
          if (a == null) {
            return Container(
              padding: const EdgeInsets.all(18),
              decoration: box,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Akkauntga kirish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text("Sevimlilar va ko'rish tarixi barcha qurilmalaringizda bir xil bo'ladi",
                    style: TextStyle(color: muted, fontSize: 12.5)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                        onPressed: () => _login(context, 'telegram'),
                        icon: const Icon(Icons.telegram),
                        label: const Text('Telegram')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => _login(context, 'google'),
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                        label: const Text('Google')),
                  ),
                ]),
              ]),
            );
          }
          final name = '${a['name'] ?? ''}'.isEmpty ? 'AnimeUZ foydalanuvchisi' : '${a['name']}';
          final photo = '${a['photo'] ?? ''}';
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: box,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: card2,
                  foregroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
                  child: Text(name[0].toUpperCase()),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                    Text([if (a['telegram'] == true) 'Telegram', if (a['google'] == true) 'Google'].join(' · '),
                        style: TextStyle(color: muted, fontSize: 12.5)),
                  ]),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) => v == 'logout'
                      ? _run(context, Account.logout, 'Akkauntdan chiqildi')
                      : _delete(context),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'logout', child: Text('Chiqish')),
                    PopupMenuItem(value: 'delete', child: Text("Akkauntni o'chirish")),
                  ],
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ActionChip(
                  avatar: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Sinxronlash'),
                  onPressed: () => _run(context, Account.sync, 'Sinxronlandi'),
                ),
                if (a['telegram'] != true)
                  ActionChip(
                      avatar: const Icon(Icons.telegram, size: 18),
                      label: const Text("Telegram'ni ulash"),
                      onPressed: () => _login(context, 'telegram')),
                if (a['google'] != true)
                  ActionChip(
                      avatar: const Icon(Icons.g_mobiledata_rounded, size: 20),
                      label: const Text("Google'ni ulash"),
                      onPressed: () => _login(context, 'google')),
              ]),
            ]),
          );
        },
      );
}

class _BotCard extends StatelessWidget {
  const _BotCard();

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final u = await Api.botUsername();
      if (u.isEmpty) throw Exception();
      await launchUrl(Uri.parse('https://t.me/$u'), mode: LaunchMode.externalApplication);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Bot havolasini ochib bo'lmadi")));
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: gradAccent,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: const Row(children: [
            AppLogo(size: 52),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Telegram botimiz', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                SizedBox(height: 2),
                Text('Yangi qismlar haqida birinchi bo\'lib biling', style: TextStyle(fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.telegram, size: 34),
          ]),
        ),
      );
}

// ── Sevimlilar ──
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<Anime>> _f = Store.favorites();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sevimlilar')),
        body: FutureBuilder<List<Anime>>(
          future: _f,
          builder: (_, snap) {
            final list = snap.data;
            if (list == null) return const SizedBox.shrink();
            if (list.isEmpty) {
              return const EmptyState(Icons.favorite_border_rounded, "Hali sevimli anime yo'q.\nAnime sahifasida yurakchani bosing.");
            }
            return RefreshIndicator(
              onRefresh: () async => setState(() => _f = Store.favorites()),
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: posterGridDelegate,
                itemCount: list.length,
                itemBuilder: (_, i) => FadeSlideIn(index: i, child: PosterCard(list[i], heroTag: 'fav')),
              ),
            );
          },
        ),
      );
}

// ── Tarix ──
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<WatchEntry>> _f = Store.history();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text("Ko'rish tarixi")),
        body: FutureBuilder<List<WatchEntry>>(
          future: _f,
          builder: (context, snap) {
            final list = snap.data;
            if (list == null) return const SizedBox.shrink();
            if (list.isEmpty) return const EmptyState(Icons.history_toggle_off_rounded, 'Tarix bo\'sh');
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final e = list[i];
                return FadeSlideIn(
                  index: i,
                  child: Material(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(8),
                      leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(width: 46, height: 64, child: PosterImage(e.anime.poster))),
                      title: Text(e.anime.nom, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${e.qism}-qism · ${fmtMs(e.posMs)}', style: TextStyle(color: muted)),
                      trailing: const Icon(Icons.play_arrow_rounded, color: accent),
                      onTap: () async {
                        await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    PlayerScreen(anime: e.anime, episode: Episode(e.dataId, e.qism), startMs: e.posMs)));
                        setState(() => _f = Store.history());
                      },
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}

// ── Yuklanganlar (offline) ──
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});
  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  late Future<(List<(int, File, int)>, Map<int, (Anime, int)>)> _f = _load();

  static Future<(List<(int, File, int)>, Map<int, (Anime, int)>)> _load() async =>
      (await VideoCache.downloads(), await Store.episodeMeta());

  Future<void> _delete(int dataId, File f) async {
    await f.delete();
    await Store.forgetEpisode(dataId);
    if (mounted) setState(() => _f = _load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Yuklanganlar')),
        body: FutureBuilder(
          future: _f,
          builder: (context, snap) {
            if (snap.hasError) return ErrorRetry('${snap.error}', onRetry: () => setState(() => _f = _load()));
            if (!snap.hasData) return const SizedBox.shrink();
            final (files, meta) = snap.data!;
            if (files.isEmpty) {
              return const EmptyState(Icons.download_rounded,
                  "Hali to'liq yuklangan qism yo'q.\nQismni oxirigacha ko'rsangiz, shu yerda paydo bo'ladi.");
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: files.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final (dataId, file, size) = files[i];
                final m = meta[dataId];
                return FadeSlideIn(
                  index: i,
                  child: Material(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(8),
                      leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                              width: 46,
                              height: 64,
                              child: m == null
                                  ? ColoredBox(color: card2, child: Icon(Icons.movie_rounded))
                                  : PosterImage(m.$1.poster))),
                      title: Text(m?.$1.nom ?? 'Video #$dataId', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${m == null ? '' : '${m.$2}-qism · '}${VideoCache.formatSize(size)}',
                          style: TextStyle(color: muted)),
                      trailing: IconButton(
                        tooltip: "O'chirish",
                        icon: const Icon(Icons.delete_outline_rounded, color: accent2),
                        onPressed: () => _delete(dataId, file),
                      ),
                      onTap: m == null
                          ? null
                          : () => _push(context, PlayerScreen(anime: m.$1, episode: Episode(dataId, m.$2))),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}

// ── Galereya ──
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});
  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late Future<List<Anime>> _f = Api.animes();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Galereya')),
        body: FutureBuilder<List<Anime>>(
          future: _f,
          builder: (context, snap) {
            if (snap.hasError) return ErrorRetry("Yuklab bo'lmadi", onRetry: () => setState(() => _f = Api.animes()));
            final list = snap.data;
            return GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 130, childAspectRatio: .68, crossAxisSpacing: 6, mainAxisSpacing: 6),
              itemCount: list?.length ?? 12,
              itemBuilder: (_, i) => list == null
                  ? const Skeleton(radius: 10)
                  : GestureDetector(
                      onTap: () => _push(context, _PosterView(list[i])),
                      child: Hero(
                        tag: 'gal-${list[i].id}',
                        child: ClipRRect(borderRadius: BorderRadius.circular(10), child: PosterImage(list[i].poster)),
                      ),
                    ),
            );
          },
        ),
      );
}

class _PosterView extends StatelessWidget {
  final Anime anime;
  const _PosterView(this.anime);
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, title: Text(anime.nom)),
        body: Column(children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(child: Hero(tag: 'gal-${anime.id}', child: Image.network(anime.poster))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () => openAnime(context, anime, heroTag: 'gal-open'),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text("Animeni ochish"),
            ),
          ),
        ]),
      );
}

// ── Adminlar ──
class AdminsScreen extends StatelessWidget {
  const AdminsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Adminlar')),
        body: FutureBuilder<List<Admin>>(
          future: Api.admins(),
          builder: (_, snap) {
            if (snap.hasError) return const EmptyState(Icons.wifi_off_rounded, "Yuklab bo'lmadi");
            final list = snap.data;
            if (list == null) return const Center(child: CircularProgressIndicator());
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final a = list[i];
                return FadeSlideIn(
                  index: i,
                  child: Material(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: card2,
                        foregroundImage: a.photo.isNotEmpty ? NetworkImage(a.photo) : null,
                        child: Text(a.name.isNotEmpty ? a.name[0] : '?'),
                      ),
                      title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(a.username.isNotEmpty ? '@${a.username}' : '', style: TextStyle(color: muted)),
                      trailing: a.isSuper ? const Tag('Asoschi', gradient: gradAccent) : null,
                      onTap: a.link.isEmpty
                          ? null
                          : () => launchUrl(Uri.parse(a.link), mode: LaunchMode.externalApplication),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}

// ── Shikoyat / taklif ──
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _types = {'bug': 'Xatolik', 'suggestion': 'Taklif', 'complaint': 'Shikoyat', 'other': 'Boshqa'};
  String _type = 'suggestion';
  final _name = TextEditingController(), _user = TextEditingController(), _msg = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_msg.text.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _sending = true);
    try {
      await Api.report(_type, _name.text.trim(), _user.text.trim(), _msg.text.trim());
      messenger.showSnackBar(const SnackBar(content: Text('Rahmat! Xabaringiz adminga yuborildi')));
      nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Shikoyat / Taklif')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(spacing: 8, children: [
            for (final e in _types.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _type == e.key,
                showCheckmark: false,
                onSelected: (_) => setState(() => _type = e.key),
              ),
          ]),
          const SizedBox(height: 14),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Ismingiz (ixtiyoriy)')),
          const SizedBox(height: 10),
          TextField(controller: _user, decoration: const InputDecoration(hintText: 'Telegram username (ixtiyoriy)')),
          const SizedBox(height: 10),
          TextField(
              controller: _msg, minLines: 5, maxLines: 10, maxLength: 1500, decoration: const InputDecoration(hintText: 'Xabar...')),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded),
            label: const Text('Yuborish'),
          ),
        ]),
      );
}

// ── O'yinlar ── Google login (Firebase Auth) ulanmaguncha "Tez orada".
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text("O'yinlar")),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (final (i, g) in [
            (Icons.style_rounded, 'Karta jangi', 'Anime qahramonlari kartalari bilan jang', gradAccent),
            (Icons.psychology_alt_rounded, 'Taxminlash', 'Kadrdan animeni toping', gradViolet),
          ].indexed)
            FadeSlideIn(
              index: i,
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: g.$4, borderRadius: BorderRadius.circular(22)),
                child: Row(children: [
                  Icon(g.$1, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      Text(g.$3, style: const TextStyle(fontSize: 12.5)),
                    ]),
                  ),
                  const Tag('Tez orada', color: Color(0x55000000)),
                ]),
              ),
            ),
          Text("O'yinlar Google akkaunt bilan kirish qo'shilgach ochiladi.",
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
        ]),
      );
}
