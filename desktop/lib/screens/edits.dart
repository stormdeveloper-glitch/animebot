import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../api.dart';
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
          if (list != null && list.isEmpty) return const EmptyState(Icons.movie_creation_outlined, "Hozircha edit yo'q");
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200, childAspectRatio: 9 / 16, crossAxisSpacing: 12, mainAxisSpacing: 12),
            itemCount: list?.length ?? 6,
            itemBuilder: (_, i) => list == null
                ? const Skeleton(radius: 18)
                : FadeSlideIn(index: i, child: _EditCard(list[i], onTag: _load)),
          );
        },
      ),
    );
  }
}

class _EditCard extends StatelessWidget {
  final Edit edit;
  final ValueChanged<String> onTag;
  const _EditCard(this.edit, {required this.onTag});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _EditPlayer(edit, onTag: onTag))),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: card),
          child: Stack(fit: StackFit.expand, children: [
            if (edit.thumbUrl.isNotEmpty) PosterImage(edit.thumbUrl),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment(0, .2), end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xE60D0B15)]),
              ),
            ),
            const Center(child: Icon(Icons.play_circle_outline_rounded, size: 46, color: Colors.white70)),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(edit.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                if (edit.author.isNotEmpty) Text('@${edit.author}', style: TextStyle(color: muted, fontSize: 11)),
              ]),
            ),
          ]),
        ),
      );
}

class _EditPlayer extends StatefulWidget {
  final Edit edit;
  final ValueChanged<String> onTag;
  const _EditPlayer(this.edit, {required this.onTag});
  @override
  State<_EditPlayer> createState() => _EditPlayerState();
}

class _EditPlayerState extends State<_EditPlayer> {
  final _player = Player()..setPlaylistMode(PlaylistMode.single);
  // player.dart bilan bir xil: GPU chiqishi (dxva2-egl) ba'zi kompyuterlarda ~10 s kechikadi yoki osiladi
  late final _video = VideoController(_player,
      configuration: const VideoControllerConfiguration(enableHardwareAcceleration: false, hwdec: 'auto-copy'));

  @override
  void initState() {
    super.initState();
    _video; // controller avval ulanadi, keyin ochiladi — vo qayta sozlanmaydi
    _player.open(Media(widget.edit.videoUrl));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.edit;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: Stack(children: [
        Positioned.fill(child: Video(controller: _video, fit: BoxFit.contain)),
        Positioned(
          left: 16,
          right: 16,
          bottom: 90,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            if (e.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(e.description, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in e.tags)
                ActionChip(
                  label: Text('#$t'),
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onTag(t);
                  },
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
