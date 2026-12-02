import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'screens/anime_page.dart';
import 'theme.dart';

void openAnime(BuildContext context, Anime anime, {String heroTag = 'grid'}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => AnimePage(anime, heroTag: heroTag)));

String posterHero(Anime a, String tag) => 'poster-$tag-${a.id}';

/// Ro'yxat elementi: kechikish bilan pastdan yuqoriga ochilib chiqadi.
class FadeSlideIn extends StatelessWidget {
  final int index;
  final Widget child;
  const FadeSlideIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + min(index, 12) * 45),
      curve: Curves.easeOutCubic,
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 24), child: c),
      ),
      child: child,
    );
  }
}

/// Yuklanish paytidagi yaltiroq kulrang blok.
class Skeleton extends StatefulWidget {
  final double? width, height;
  final double radius;
  const Skeleton({super.key, this.width, this.height, this.radius = 16});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1.5 + _c.value * 3, 0),
            end: Alignment(-0.5 + _c.value * 3, 0),
            colors: const [card, card2, card],
          ),
        ),
      ),
    );
  }
}

class PosterImage extends StatelessWidget {
  final String url;
  const PosterImage(this.url, {super.key});
  @override
  Widget build(BuildContext context) => Image.network(
        url,
        fit: BoxFit.cover,
        frameBuilder: (_, child, frame, sync) => sync
            ? child
            : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 350), child: child),
        errorBuilder: (_, _, _) => Container(color: card, child: const Icon(Icons.movie_outlined, color: muted)),
      );
}

class PosterCard extends StatelessWidget {
  final Anime anime;
  final String heroTag;
  const PosterCard(this.anime, {super.key, this.heroTag = 'grid'});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openAnime(context, anime, heroTag: heroTag),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Hero(
            tag: posterHero(anime, heroTag),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
              ),
              child: Stack(fit: StackFit.expand, children: [
                PosterImage(anime.poster),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment(0, .3), end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xB30D0B15)]),
                  ),
                ),
                if (anime.epCount > 0)
                  Positioned(top: 7, left: 7, child: Tag('${anime.epCount} qism', gradient: gradAccent)),
                if (anime.ongoing) const Positioned(top: 7, right: 7, child: Tag('ON', color: Color(0xCCE8476B))),
                if (anime.yoshToifa.isNotEmpty && anime.yoshToifa != 'Barcha yoshlar')
                  Positioned(bottom: 7, right: 7, child: Tag(anime.yoshToifa, color: const Color(0x99000000))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(anime.nom, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2)),
      ]),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color? color;
  final Gradient? gradient;
  const Tag(this.text, {super.key, this.color, this.gradient});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: color, gradient: gradient, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 8, 10),
        child: Row(children: [
          Container(width: 4, height: 18, decoration: BoxDecoration(gradient: gradAccent, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          ?trailing,
        ]),
      );
}

class ErrorRetry extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const ErrorRetry(this.text, {super.key, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, size: 42, color: muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Qayta urinish')),
          ]),
        ),
      );
}

/// Bo'sh holat (sevimlilar yo'q, natija yo'q va h.k.).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 46, color: muted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
        ]),
      );
}

/// Poster to'ri uchun skeleton.
SliverGrid posterGridSkeleton({int count = 9}) => SliverGrid.builder(
      gridDelegate: posterGridDelegate,
      itemCount: count,
      itemBuilder: (_, _) => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Skeleton()),
        SizedBox(height: 7),
        Skeleton(height: 12, width: 90, radius: 6),
      ]),
    );

const posterGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 150, childAspectRatio: .56, crossAxisSpacing: 12, mainAxisSpacing: 16);

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: accent2.withValues(alpha: .55), blurRadius: size * .45)],
          image: const DecorationImage(image: AssetImage('assets/icon.jpg'), fit: BoxFit.cover),
        ),
      );
}
