import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'ad_banner.dart';
import 'api.dart';
import 'screens/anime_page.dart';
import 'screens/settings.dart';

const bg = Color(0xFF0D0B15);
const card = Color(0xFF1B172A);
const accent = Color(0xFFFF6B4A);
const violet = Color(0xFF8B7BFF);
const muted = Color(0x9EBDB5DA);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAGglKs40LfyEp6ZXdo_2E3ws6vv82ueWE',
      appId: '1:821095843200:android:2acd62b54a10e4f1612d65',
      messagingSenderId: '821095843200',
      projectId: 'animebot-uz',
      storageBucket: 'animebot-uz.firebasestorage.app',
    ),
  );
  // Litsenziya: release'da Play Integrity, debug'da konsolga yoziladigan debug token
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
  );
  MobileAds.instance.initialize(); // kutmaymiz: ilova ochilishini sekinlashtirmasin
  runApp(const AnimeApp());
}

class AnimeApp extends StatelessWidget {
  const AnimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AnimeBot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: accent, secondary: violet, surface: card),
        appBarTheme: const AppBarTheme(backgroundColor: bg, elevation: 0),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Anime>> _future = Api.animes();
  String _query = '';

  void _search(String q) => setState(() {
        _query = q.trim();
        _future = Api.animes(q: _query);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: FutureBuilder<List<Anime>>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return _Message('Yuklab bo\'lmadi', onRetry: () => _search(_query));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final all = snap.data!;
            return RefreshIndicator(
              onRefresh: () async => _search(_query),
              child: CustomScrollView(slivers: [
                SliverToBoxAdapter(child: _TopBar(onSearch: _search)),
                if (_query.isEmpty && all.isNotEmpty) SliverToBoxAdapter(child: _Hero(all.first)),
                if (_query.isEmpty) ...[
                  _row('Ommabop', ([...all]..sort((a, b) => b.qidiruv.compareTo(a.qidiruv))).take(15).toList()),
                  _row('Ongoing', all.where((a) => a.aniType.toLowerCase() == 'ongoing').take(15).toList()),
                ],
                SliverToBoxAdapter(child: _Title(_query.isEmpty ? 'Barcha animelar' : 'Natijalar')),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 160, childAspectRatio: .58, crossAxisSpacing: 12, mainAxisSpacing: 14),
                    itemCount: all.length,
                    itemBuilder: (_, i) => PosterCard(all[i]),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }

  Widget _row(String title, List<Anime> items) => SliverToBoxAdapter(
        child: items.isEmpty
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Title(title),
                SizedBox(
                  height: 230,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => SizedBox(width: 130, child: PosterCard(items[i])),
                  ),
                ),
              ]),
      );
}

class _TopBar extends StatelessWidget {
  final ValueChanged<String> onSearch;
  const _TopBar({required this.onSearch});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(children: [
        Expanded(
          child: TextField(
            onSubmitted: onSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Anime qidirish',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Sozlamalar',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
        ),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  final Anime anime;
  const _Hero(this.anime);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openAnime(context, anime),
      child: Container(
        height: 220,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
        child: Stack(fit: StackFit.expand, children: [
          Image.network(anime.poster, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: card)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE60D0B15)]),
            ),
          ),
          Positioned(
            left: 16, right: 16, bottom: 16,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(anime.nom, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(anime.janri, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted)),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => openAnime(context, anime),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Ko\'rish'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class PosterCard extends StatelessWidget {
  final Anime anime;
  const PosterCard(this.anime, {super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => openAnime(context, anime),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(fit: StackFit.expand, children: [
              Image.network(anime.poster, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: card)),
              if (anime.epCount > 0)
                Positioned(
                  top: 6, left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
                    child: Text('${anime.epCount} qism', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Text(anime.nom, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      );
}

class _Message extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const _Message(this.text, {required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(text),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Qayta urinish')),
        ]),
      );
}

void openAnime(BuildContext context, Anime anime) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => AnimePage(anime)));
