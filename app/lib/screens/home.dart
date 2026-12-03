import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'more.dart' show DownloadsScreen;
import 'player.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<String>? onSeeAll; // katalogga filtr bilan o'tish
  const HomeScreen({super.key, this.onSeeAll});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Anime>> _animes = Api.animes();
  late Future<Stats> _stats = Api.stats();
  late Future<List<WatchEntry>> _history = Store.history();

  Future<void> _reload() async {
    setState(() {
      _animes = Api.animes();
      _stats = Api.stats();
      _history = Store.history();
    });
    await _animes.catchError((_) => <Anime>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Anime>>(
          future: _animes,
          builder: (context, snap) {
            if (snap.hasError) {
              return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                ErrorRetry("Ma'lumot yuklab bo'lmadi", onRetry: _reload),
                TextButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                  icon: const Icon(Icons.download_done_rounded),
                  label: const Text("Yuklanganlarni internetsiz ko'rish"),
                ),
              ]);
            }
            final all = snap.data;
            return RefreshIndicator(
              onRefresh: _reload,
              child: CustomScrollView(slivers: [
                const SliverToBoxAdapter(child: _Header()),
                if (all == null) ...[
                  const SliverToBoxAdapter(
                      child: Padding(padding: EdgeInsets.all(16), child: Skeleton(height: 210, radius: 24))),
                  SliverPadding(padding: const EdgeInsets.all(16), sliver: posterGridSkeleton(count: 6)),
                ] else ...[
                  SliverToBoxAdapter(child: _Banner(all.where((a) => a.tavsif.isNotEmpty).take(6).toList())),
                  SliverToBoxAdapter(child: _StatsRow(_stats)),
                  SliverToBoxAdapter(
                      child: _ContinueRow(_history, onChanged: () => setState(() => _history = Store.history()))),
                  _row('Ommabop', 'top', ([...all]..sort((a, b) => b.qidiruv.compareTo(a.qidiruv))).take(15).toList()),
                  _row('Ongoing', 'ongoing', all.where((a) => a.ongoing).take(15).toList()),
                  _row("Yangi qo'shilganlar", 'new', ([...all]..sort((a, b) => b.id.compareTo(a.id))).take(15).toList()),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ]),
            );
          },
        ),
      ),
    );
  }

  Widget _row(String title, String filter, List<Anime> items) => SliverToBoxAdapter(
        child: items.isEmpty
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionTitle(title,
                    trailing: widget.onSeeAll == null
                        ? null
                        : TextButton(onPressed: () => widget.onSeeAll!(filter), child: const Text('Barchasi'))),
                SizedBox(
                  height: 235,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => FadeSlideIn(
                        index: i, child: SizedBox(width: 132, child: PosterCard(items[i], heroTag: filter))),
                  ),
                ),
              ]),
      );
}

class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          AppLogo(size: 38),
          SizedBox(width: 10),
          Text('AnimeUZ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: .3)),
        ]),
      );
}

/// Avtomatik aylanadigan katta banner.
class _Banner extends StatefulWidget {
  final List<Anime> items;
  const _Banner(this.items);
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  final _ctrl = PageController(viewportFraction: .9);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_ctrl.hasClients || widget.items.length < 2) return;
      _ctrl.animateToPage((_page + 1) % widget.items.length,
          duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      const SizedBox(height: 10),
      SizedBox(
        height: 215,
        child: PageView.builder(
          controller: _ctrl,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: _ctrl,
            builder: (_, child) {
              final p = _ctrl.position.haveDimensions ? (_ctrl.page ?? 0) - i : (_page - i).toDouble();
              return Transform.scale(scale: 1 - (p.abs() * .07).clamp(0, .07), child: child);
            },
            child: _BannerCard(widget.items[i]),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.items.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _page ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
                gradient: i == _page ? gradAccent : null,
                color: i == _page ? null : const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(4)),
          ),
      ]),
    ]);
  }
}

class _BannerCard extends StatelessWidget {
  final Anime anime;
  const _BannerCard(this.anime);
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => openAnime(context, anime, heroTag: 'banner'),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: accent2.withValues(alpha: .25), blurRadius: 22, offset: const Offset(0, 8))],
          ),
          child: Stack(fit: StackFit.expand, children: [
            Hero(tag: posterHero(anime, 'banner'), child: PosterImage(anime.poster)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x220D0B15), Color(0xF00D0B15)]),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(anime.nom, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(anime.janri, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted)),
                const SizedBox(height: 10),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(gradient: gradAccent, borderRadius: BorderRadius.circular(20)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded, size: 20),
                      SizedBox(width: 4),
                      Text("Ko'rish", style: TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  if (anime.epCount > 0) Tag('${anime.epCount} qism', color: const Color(0x55FFFFFF)),
                ]),
              ]),
            ),
          ]),
        ),
      );
}

class _StatsRow extends StatelessWidget {
  final Future<Stats> stats;
  const _StatsRow(this.stats);
  @override
  Widget build(BuildContext context) => FutureBuilder<Stats>(
        future: stats,
        builder: (_, snap) {
          final s = snap.data;
          if (s == null) return const SizedBox(height: 8);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Row(children: [
              _stat(Icons.people_alt_rounded, s.users, 'Foydalanuvchi', violet),
              const SizedBox(width: 10),
              _stat(Icons.movie_filter_rounded, s.animes, 'Anime', accent),
              const SizedBox(width: 10),
              _stat(Icons.video_library_rounded, s.eps, 'Qism', green),
            ]),
          );
        },
      );

  Widget _stat(IconData icon, int value, String label, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: border)),
          child: Column(children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Text('${v.round()}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
            Text(label, style: const TextStyle(fontSize: 11, color: muted)),
          ]),
        ),
      );
}

class _ContinueRow extends StatelessWidget {
  final Future<List<WatchEntry>> history;
  final VoidCallback onChanged;
  const _ContinueRow(this.history, {required this.onChanged});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<WatchEntry>>(
        future: history,
        builder: (context, snap) {
          final list = snap.data ?? const [];
          if (list.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Davom ettirish'),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => FadeSlideIn(index: i, child: _tile(context, list[i])),
              ),
            ),
          ]);
        },
      );

  Widget _tile(BuildContext context, WatchEntry e) => GestureDetector(
        onTap: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => PlayerScreen(anime: e.anime, episode: Episode(e.dataId, e.qism), startMs: e.posMs)));
          onChanged();
        },
        child: Container(
          width: 250,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: border)),
          child: Row(children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 54, height: 76, child: PosterImage(e.anime.poster))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.anime.nom, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 4),
                Text('${e.qism}-qism · ${fmtMs(e.posMs)}', style: const TextStyle(color: muted, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.play_circle_fill_rounded, color: accent, size: 32),
          ]),
        ),
      );
}

String fmtMs(int ms) {
  final d = Duration(milliseconds: ms);
  return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
