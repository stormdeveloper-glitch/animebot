import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../api.dart';
import '../store.dart';
import '../telegram.dart';
import '../video_cache.dart';

class PlayerScreen extends StatefulWidget {
  final Anime anime;
  final Episode episode;
  final int startMs; // tarixdan davom ettirish
  const PlayerScreen({super.key, required this.anime, required this.episode, this.startMs = 0});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final _player = Player();
  late final _video = VideoController(_player);
  String? _path, _error;
  Timer? _saver;
  StreamSubscription<Duration>? _seekOnce;

  @override
  void initState() {
    super.initState();
    Store.rememberEpisode(widget.anime, widget.episode.dataId, widget.episode.qism); // Yuklanganlar ro'yxati uchun
    Telegram.open(widget.episode.dataId).then((path) {
      if (!mounted) return;
      setState(() => _path = path);
      if (widget.startMs > 5000) {
        // davomiylik ma'lum bo'lgach bir marta joyiga o'tkazamiz
        _seekOnce = _player.stream.duration.where((d) => d > Duration.zero).listen((_) {
          _player.seek(Duration(milliseconds: widget.startMs));
          _seekOnce?.cancel();
        });
      }
      _player.open(Media(path));
      _saver = Timer.periodic(const Duration(seconds: 10), (_) => _save());
    }).catchError((Object e) {
      if (mounted) setState(() => _error = '$e');
    });
  }

  void _save() {
    final pos = _player.state.position.inMilliseconds;
    if (pos > 0) Store.saveProgress(widget.anime, widget.episode.dataId, widget.episode.qism, pos);
  }

  @override
  void dispose() {
    _saver?.cancel();
    _seekOnce?.cancel();
    if (_path != null) _save();
    _player.dispose();
    Telegram.close(widget.episode.dataId);
    super.dispose();
  }

  Future<void> _saveToGallery() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await Telegram.doneFile(widget.episode.dataId);
      if (!await file.exists()) {
        messenger.showSnackBar(const SnackBar(content: Text("Video hali to'liq yuklanmagan, biroz kuting")));
        return;
      }
      await VideoCache.saveToGallery(file.path);
      messenger.showSnackBar(const SnackBar(content: Text('Galereyaga saqlandi')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text("Saqlab bo'lmadi: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text('${widget.anime.nom} — ${widget.episode.qism}-qism', style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Galereyaga saqlash',
            icon: const Icon(Icons.download_rounded),
            onPressed: _path == null ? null : _saveToGallery,
          ),
        ],
      ),
      body: Center(
        child: _error != null
            ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
            : _path == null
                ? const CircularProgressIndicator()
                : AspectRatio(aspectRatio: 16 / 9, child: Video(controller: _video)),
      ),
    );
  }
}
