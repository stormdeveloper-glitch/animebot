import 'package:material_ui/material_ui.dart';

import '../ad_banner.dart';
import '../api.dart';
import '../main.dart' show accent, card, muted;
import 'player.dart';

class AnimePage extends StatefulWidget {
  final Anime anime;
  const AnimePage(this.anime, {super.key});
  @override
  State<AnimePage> createState() => _AnimePageState();
}

class _AnimePageState extends State<AnimePage> {
  late Future<List<Episode>> _episodes = Api.episodes(widget.anime.id);

  @override
  Widget build(BuildContext context) {
    final a = widget.anime;
    return Scaffold(
      bottomNavigationBar: const AdBanner(),
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 320,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(fit: StackFit.expand, children: [
              Image.network(a.poster, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: card)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xFF0D0B15)]),
                ),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList.list(children: [
            Text(a.nom, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in [a.aniType, a.yili, a.fandub, '${a.epCount} qism'])
                if (t.trim().isNotEmpty) Chip(label: Text(t), backgroundColor: card, side: BorderSide.none),
            ]),
            const SizedBox(height: 10),
            Text(a.janri, style: const TextStyle(color: muted)),
            if (a.tavsif.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(a.tavsif, style: const TextStyle(height: 1.45)),
            ],
            const SizedBox(height: 20),
            const Text('Qismlar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            FutureBuilder<List<Episode>>(
              future: _episodes,
              builder: (context, snap) {
                if (snap.hasError) {
                  return TextButton(
                    onPressed: () => setState(() => _episodes = Api.episodes(a.id)),
                    child: Text('${snap.error}. Qayta urinish'),
                  );
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final eps = snap.data!;
                if (eps.isEmpty) return const Text('Hozircha qismlar yo\'q', style: TextStyle(color: muted));
                return Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final e in eps)
                    SizedBox(
                      width: 64,
                      height: 48,
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: card,
                          foregroundColor: accent,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => PlayerScreen(title: '${a.nom} — ${e.qism}-qism', episode: e))),
                        child: Text('${e.qism}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                ]);
              },
            ),
          ]),
        ),
      ]),
    );
  }
}
