import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// AniList bo'yicha butun dunyo animelarini qidirish.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});
  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  Future<List<GlobalAnime>>? _future;
  String _q = '';
  Timer? _debounce;

  // Yozish to'xtagach avtomatik qidiradi: klaviaturaning "qidirish" tugmasiga bog'liq emas
  void _search(String q, {bool now = false}) {
    _debounce?.cancel();
    q = q.trim();
    if (q.length < 2 || q == _q) return;
    void run() {
      if (!mounted) return;
      setState(() {
        _q = q;
        _future = Api.anilistSearch(q);
      });
    }

    now ? run() : _debounce = Timer(const Duration(milliseconds: 600), run);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Global qidiruv')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _search,
            onSubmitted: (q) => _search(q, now: true),
            decoration: const InputDecoration(hintText: 'Masalan: Naruto, Jujutsu...', prefixIcon: Icon(Icons.public_rounded)),
          ),
        ),
        Expanded(
          child: _future == null
              ? const EmptyState(Icons.travel_explore_rounded, "AniList bazasidan istalgan animeni qidiring")
              : FutureBuilder<List<GlobalAnime>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.hasError) return ErrorRetry('${snap.error}', onRetry: () => setState(() => _future = Api.anilistSearch(_q)));
                    final list = snap.data;
                    if (list != null && list.isEmpty) return const EmptyState(Icons.search_off_rounded, 'Topilmadi');
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      gridDelegate: posterGridDelegate,
                      itemCount: list?.length ?? 9,
                      itemBuilder: (_, i) {
                        if (list == null) return const Skeleton();
                        final a = list[i];
                        return FadeSlideIn(
                          index: i,
                          child: GestureDetector(
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _Detail(a))),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Expanded(
                                child: Hero(
                                  tag: 'al-${a.id}',
                                  child: ClipRRect(borderRadius: BorderRadius.circular(16), child: PosterImage(a.cover)),
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class _Detail extends StatefulWidget {
  final GlobalAnime base;
  const _Detail(this.base);
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late final Future<GlobalAnime> _full = Api.anilistDetail(widget.base.id).catchError((_) => widget.base);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<GlobalAnime>(
        future: _full,
        builder: (context, snap) {
          final a = snap.data ?? widget.base;
          return CustomScrollView(slivers: [
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(fit: StackFit.expand, children: [
                  Hero(tag: 'al-${a.id}', child: PosterImage(a.banner.isNotEmpty ? a.banner : a.cover)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, bg])),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(children: [
                Text(a.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                if (a.native.isNotEmpty) Text(a.native, style: const TextStyle(color: muted)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (a.score != null) Tag('★ ${a.score}', gradient: gradAccent),
                  for (final t in [a.format, a.status, if (a.year != null) '${a.year}', if (a.episodes != null) '${a.episodes} qism'])
                    if (t.isNotEmpty) Tag(t, color: card2),
                ]),
                const SizedBox(height: 10),
                Text(a.genres.join(' · '), style: const TextStyle(color: muted)),
                const SizedBox(height: 14),
                if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator(),
                Text(a.description.replaceAll(RegExp(r'<[^>]*>'), ''), style: const TextStyle(height: 1.45)),
                const SizedBox(height: 18),
                if (a.siteUrl.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(a.siteUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text("AniList'da ochish"),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
