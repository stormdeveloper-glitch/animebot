import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'player.dart';

Set<String> genresOf(String janri) => {
  for (final g in janri.toLowerCase().split(RegExp(r'[,#|/;\n]+')))
    if (g.trim().isNotEmpty) g.trim(),
};

/// Eng ko'p umumiy janrli animelar (o'zi va umumiy janrsizlar chiqmaydi), teng bo'lsa ommaboproq oldin.
List<Anime> similarAnimes(Anime a, List<Anime> all, {int n = 10}) {
  final mine = genresOf(a.janri);
  final scored =
      [
          for (final b in all)
            if (b.id != a.id) (b, genresOf(b.janri).intersection(mine).length),
        ].where((e) => e.$2 > 0).toList()
        ..sort((x, y) => x.$2 != y.$2 ? y.$2.compareTo(x.$2) : y.$1.qidiruv.compareTo(x.$1.qidiruv));
  return [for (final e in scored.take(n)) e.$1];
}

class AnimePage extends StatefulWidget {
  final Anime anime;
  final String heroTag;
  const AnimePage(this.anime, {super.key, this.heroTag = 'grid'});
  @override
  State<AnimePage> createState() => _AnimePageState();
}

class _AnimePageState extends State<AnimePage> {
  late Future<List<Episode>> _episodes = Api.episodes(widget.anime.id);
  late final Future<List<Anime>> _similar = Api.animes()
      .then((all) => similarAnimes(widget.anime, all))
      .catchError((_) => <Anime>[]);
  bool _fav = false;
  WatchEntry? _last;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final fav = await Store.isFavorite(widget.anime.id);
    final last = await Store.lastFor(widget.anime.id);
    if (!mounted) return;
    setState(() {
      _fav = fav;
      _last = last;
    });
  }

  Future<void> _toggleFav() async {
    final v = await Store.toggleFavorite(widget.anime);
    if (!mounted) return;
    setState(() => _fav = v);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(v ? "Sevimlilarga qo'shildi" : "Sevimlilardan olib tashlandi")));
  }

  Future<void> _play(Episode e, {int startMs = 0}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(anime: widget.anime, episode: e, startMs: startMs),
      ),
    );
    _loadLocal();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.anime;
    return Scaffold(
      // keng ekranda matn va banner cho'zilib ketmasin — markazda o'qishga qulay kenglik
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 360,
                pinned: true,
                stretch: true,
                actions: [
                  IconButton(
                    tooltip: 'Sevimli',
                    onPressed: _toggleFav,
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, anim) => ScaleTransition(scale: anim, child: c),
                      child: Icon(
                        _fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        key: ValueKey(_fav),
                        color: _fav ? accent2 : Colors.white,
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(tag: posterHero(a, widget.heroTag), child: PosterImage(a.poster)),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x330D0B15), Colors.transparent, bg],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.list(
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: Text(a.nom, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(height: 10),
                    FadeSlideIn(
                      index: 1,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in [
                            a.aniType,
                            a.yili,
                            a.fandub,
                            a.yoshToifa,
                            if (a.epCount > 0) '${a.epCount} qism',
                          ])
                            if (t.trim().isNotEmpty) Tag(t, color: card2),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (a.janri.isNotEmpty) Text(a.janri, style: TextStyle(color: muted)),
                    if (a.tavsif.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 300),
                          alignment: Alignment.topCenter,
                          child: Text(
                            a.tavsif,
                            maxLines: _expanded ? null : 4,
                            overflow: _expanded ? null : TextOverflow.fade,
                            style: const TextStyle(height: 1.45),
                          ),
                        ),
                      ),
                    ],
                    if (_last != null) ...[
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: () => _play(Episode(_last!.dataId, _last!.qism), startMs: _last!.posMs),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text("Davom ettirish: ${_last!.qism}-qism"),
                      ),
                    ],
                    const SectionTitle('Qismlar'),
                    FutureBuilder<List<Episode>>(
                      future: _episodes,
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return ErrorRetry(
                            '${snap.error}',
                            onRetry: () => setState(() => _episodes = Api.episodes(a.id)),
                          );
                        }
                        if (!snap.hasData) {
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [for (var i = 0; i < 8; i++) const Skeleton(width: 64, height: 48, radius: 12)],
                          );
                        }
                        final eps = snap.data!;
                        if (eps.isEmpty) return Text("Hozircha qismlar yo'q", style: TextStyle(color: muted));
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final (i, e) in eps.indexed)
                              FadeSlideIn(
                                index: i,
                                child: SizedBox(
                                  width: 64,
                                  height: 48,
                                  child: _EpisodeButton(e, watched: _last?.qism == e.qism, onTap: () => _play(e)),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    FutureBuilder<List<Anime>>(
                      future: _similar,
                      builder: (context, snap) {
                        final items = snap.data ?? const <Anime>[];
                        if (items.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionTitle("O'xshash animelar"),
                            SizedBox(
                              height: 235,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: items.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 12),
                                itemBuilder: (_, i) => FadeSlideIn(
                                  index: i,
                                  child: SizedBox(width: 132, child: PosterCard(items[i], heroTag: 'similar${a.id}')),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeButton extends StatelessWidget {
  final Episode e;
  final bool watched;
  final VoidCallback onTap;
  const _EpisodeButton(this.e, {required this.watched, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: watched ? null : card,
    borderRadius: BorderRadius.circular(12),
    child: Ink(
      decoration: watched ? BoxDecoration(gradient: gradAccent, borderRadius: BorderRadius.circular(12)) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(
            '${e.qism}',
            style: TextStyle(fontWeight: FontWeight.w800, color: watched ? Colors.white : accent),
          ),
        ),
      ),
    ),
  );
}
