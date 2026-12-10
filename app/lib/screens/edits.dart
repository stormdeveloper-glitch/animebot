import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../push.dart';
import '../theme.dart';
import '../widgets.dart';

class EditsScreen extends StatefulWidget {
  const EditsScreen({super.key});
  @override
  State<EditsScreen> createState() => _EditsScreenState();
}

class _EditsScreenState extends State<EditsScreen> {
  String _tag = '';
  late Future<List<Edit>> _future = Api.edits();

  void _load(String tag) => setState(() {
    _tag = tag;
    _future = Api.edits(tag: tag);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anime Edits', style: TextStyle(fontWeight: FontWeight.w900)),
        bottom: _tag.isEmpty
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(44),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: InputChip(label: Text('#$_tag'), onDeleted: () => _load('')),
                  ),
                ),
              ),
      ),
      body: FutureBuilder<List<Edit>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorRetry("Yuklab bo'lmadi", onRetry: () => _load(_tag));
          final list = snap.data;
          if (list != null && list.isEmpty) {
            return const EmptyState(Icons.movie_creation_outlined, "Hozircha edit yo'q");
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              childAspectRatio: 9 / 16,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: list?.length ?? 6,
            itemBuilder: (_, i) => list == null
                ? const Skeleton(radius: 18)
                : FadeSlideIn(
                    index: i,
                    child: _EditCard(
                      list[i],
                      onOpen: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditFeed(list, initial: i, onTag: _load),
                        ),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _EditCard extends StatelessWidget {
  final Edit edit;
  final VoidCallback onOpen;
  const _EditCard(this.edit, {required this.onOpen});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onOpen,
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: card),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (edit.thumbUrl.isNotEmpty) PosterImage(edit.thumbUrl),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(0, .2),
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xE60D0B15)],
              ),
            ),
          ),
          const Center(child: Icon(Icons.play_circle_outline_rounded, size: 46, color: Colors.white70)),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  edit.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                if (edit.author.isNotEmpty) Text('@${edit.author}', style: TextStyle(color: muted, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Instagram Reels / YouTube Shorts kabi: tepaga-pastga surib keyingi editga o'tiladi.
/// Bitta Player — faqat ko'rinib turgan edit o'ynaydi, qolganlari poster bo'lib turadi.
class EditFeed extends StatefulWidget {
  final List<Edit> edits;
  final int initial;
  final ValueChanged<String> onTag;
  const EditFeed(this.edits, {super.key, this.initial = 0, required this.onTag});
  @override
  State<EditFeed> createState() => _EditFeedState();
}

class _EditFeedState extends State<EditFeed> {
  final _player = Player()..setPlaylistMode(PlaylistMode.single);
  late final _video = VideoController(_player);
  late final _pages = PageController(initialPage: widget.initial);
  late int _current = widget.initial;

  @override
  void initState() {
    super.initState();
    _video; // controller avval ulanadi, keyin ochiladi — vo qayta sozlanmaydi
    _player.open(Media(widget.edits[_current].videoUrl));
  }

  void _onPage(int i) {
    setState(() => _current = i);
    _player.open(Media(widget.edits[i].videoUrl));
  }

  @override
  void dispose() {
    _pages.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _openInApp(int animeId) async {
    await _player.pause();
    if (!await Push.openId(animeId) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Anime ilovada topilmadi')));
    }
  }

  Future<void> _openInBot(int animeId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bot = await Api.botUsername();
      if (bot.isEmpty) throw StateError('bot');
      await _player.pause();
      await launchUrl(Uri.parse(botAnimeLink(bot, animeId)), mode: LaunchMode.externalApplication);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Telegram botni ochib bo'lmadi")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: PageView.builder(
        controller: _pages,
        scrollDirection: Axis.vertical,
        itemCount: widget.edits.length,
        onPageChanged: _onPage,
        itemBuilder: (_, i) => _page(widget.edits[i], active: i == _current),
      ),
    );
  }

  Widget _page(Edit e, {required bool active}) => Stack(
    fit: StackFit.expand,
    children: [
      if (active)
        GestureDetector(
          onTap: _player.playOrPause,
          child: Video(controller: _video, fit: BoxFit.contain, controls: NoVideoControls),
        )
      else if (e.thumbUrl.isNotEmpty)
        PosterImage(e.thumbUrl),
      if (active)
        StreamBuilder<bool>(
          stream: _player.stream.playing,
          builder: (_, s) => s.data == false
              ? const IgnorePointer(
                  child: Center(child: Icon(Icons.play_arrow_rounded, size: 72, color: Colors.white70)),
                )
              : const SizedBox.shrink(),
        ),
      Positioned(
        left: 16,
        right: 16,
        bottom: 40,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            if (e.author.isNotEmpty) Text('@${e.author}', style: TextStyle(color: muted, fontSize: 12)),
            if (e.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(e.description, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in e.tags)
                  ActionChip(
                    label: Text('#$t'),
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onTag(t);
                    },
                  ),
              ],
            ),
            if (e.animeId case final id?) ...[
              const SizedBox(height: 12),
              if (e.animeNom.isNotEmpty) Text('🎬 ${e.animeNom}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openInApp(id),
                      icon: const Icon(Icons.play_circle_rounded),
                      label: const Text("Ilovada ko'rish"),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openInBot(id),
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('Telegram bot'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
