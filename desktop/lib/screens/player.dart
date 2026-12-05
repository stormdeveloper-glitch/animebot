import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../api.dart';
import '../store.dart';
import '../telegram.dart';
import '../video_cache.dart';

/// Kompyuter pleyeri (saytdagidek): ±10 / ±90 soniya, oldingi/keyingi qism, tezlik, to'liq ekran,
/// klaviatura (Space/K, J/L, ←/→, Shift+←/→, ↑/↓, M, F, Shift+N/P, Esc) va qism tugasa keyingisi.
class PlayerScreen extends StatefulWidget {
  final Anime anime;
  final Episode episode;
  final int startMs; // tarixdan davom ettirish
  const PlayerScreen({super.key, required this.anime, required this.episode, this.startMs = 0});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  late final _player = Player();
  // GPU chiqishi (dxva2-egl) ba'zi kompyuterlarda yaratilmaydi va video abadiy aylanadi —
  // dasturiy chizish har qanday kompyuterda ishlaydi; dekodlash baribir GPU'da (auto-copy).
  late final _video = VideoController(_player,
      configuration: const VideoControllerConfiguration(enableHardwareAcceleration: false, hwdec: 'auto-copy'));
  final _videoKey = GlobalKey<VideoState>();
  late Episode _ep = widget.episode;
  List<Episode> _episodes = const [];
  String? _path, _error;
  double _speed = 1.0;
  bool _direct = false; // shu qism uchun keshsiz oqimga o'tildimi
  Timer? _saver;
  StreamSubscription<Duration>? _seekOnce;
  StreamSubscription<bool>? _completed;

  int get _index => _episodes.indexWhere((e) => e.dataId == _ep.dataId);
  bool get _hasPrev => _index > 0;
  bool get _hasNext => _index >= 0 && _index < _episodes.length - 1;

  @override
  void initState() {
    super.initState();
    _player.stream.error.listen((e) {
      // Lokal proxy yiqilsa (disk to'la, yozib bo'lmadi va h.k.) — keshsiz to'g'ridan-to'g'ri serverdan ochamiz
      final direct = Api.publicStreams[_ep.dataId];
      if (!_direct && direct != null && _path != null && _path!.startsWith('http://127.0.0.1')) {
        _direct = true;
        final at = _player.state.position;
        _player.open(Media(direct)).then((_) {
          if (at > Duration.zero) _player.seek(at);
          _player.setRate(_speed);
        });
        return;
      }
      if (mounted) setState(() => _error = 'Videoni ochib bo\'lmadi: $e');
    });
    _completed = _player.stream.completed.where((c) => c).listen((_) {
      if (_hasNext) _go(1); // qism tugadi — keyingisi o'zi boshlanadi
    });
    // Qismlar ro'yxati /media/ manzillarini ham to'ldiradi (tarixdan ochilganda kerak). Manzil allaqachon
    // ma'lum bo'lsa (anime sahifasidan kelindi) video darhol ochiladi, ro'yxat (oldingi/keyingi) fonda keladi.
    final known = Api.publicStreams.containsKey(_ep.dataId);
    if (known) _open(_ep, startMs: widget.startMs);
    Api.episodes(widget.anime.id)
        .then((list) {
          if (mounted) setState(() => _episodes = list);
        })
        .catchError((_) {})
        .whenComplete(() {
          if (!known && mounted) _open(_ep, startMs: widget.startMs);
        });
  }

  Future<void> _open(Episode e, {int startMs = 0}) async {
    if (_path != null) {
      _save();
      Telegram.close(_ep.dataId);
    }
    _saver?.cancel();
    _seekOnce?.cancel();
    setState(() {
      _ep = e;
      _path = null;
      _error = null;
      _direct = false;
    });
    Store.rememberEpisode(widget.anime, e.dataId, e.qism); // Yuklanganlar ro'yxati uchun
    try {
      final path = await Telegram.open(e.dataId);
      if (!mounted || _ep.dataId != e.dataId) return;
      setState(() => _path = path);
      if (startMs > 5000) {
        // davomiylik ma'lum bo'lgach bir marta joyiga o'tkazamiz
        _seekOnce = _player.stream.duration.where((d) => d > Duration.zero).listen((_) {
          _player.seek(Duration(milliseconds: startMs));
          _seekOnce?.cancel();
        });
      }
      await _player.open(Media(path));
      await _player.setRate(_speed);
      _saver = Timer.periodic(const Duration(seconds: 10), (_) => _save());
    } catch (err) {
      if (mounted) setState(() => _error = '$err');
    }
  }

  void _go(int delta) {
    final i = _index + delta;
    if (i >= 0 && i < _episodes.length) _open(_episodes[i]);
  }

  void _seek(int seconds) {
    final s = _player.state;
    var to = s.position + Duration(seconds: seconds);
    if (to < Duration.zero) to = Duration.zero;
    if (s.duration > Duration.zero && to > s.duration) to = s.duration;
    _player.seek(to);
  }

  void _volume(double delta) => _player.setVolume((_player.state.volume + delta).clamp(0.0, 100.0));

  void _setSpeed(double v) {
    setState(() => _speed = v);
    _player.setRate(v);
  }

  void _save() {
    final pos = _player.state.position.inMilliseconds;
    if (pos > 0) Store.saveProgress(widget.anime, _ep.dataId, _ep.qism, pos);
  }

  @override
  void dispose() {
    _saver?.cancel();
    _seekOnce?.cancel();
    _completed?.cancel();
    if (_path != null) _save();
    _player.dispose();
    Telegram.close(_ep.dataId);
    super.dispose();
  }

  Future<void> _saveToVideos() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await Telegram.doneFile(_ep.dataId);
      if (!await file.exists()) {
        messenger.showSnackBar(const SnackBar(content: Text("Video hali to'liq yuklanmagan, biroz kuting")));
        return;
      }
      final saved = await VideoCache.saveToVideos(file.path, '${widget.anime.nom} - ${_ep.qism}-qism');
      messenger.showSnackBar(SnackBar(content: Text('Saqlandi: $saved')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text("Saqlab bo'lmadi: $e")));
    }
  }

  Map<ShortcutActivator, VoidCallback> get _keys => {
        const SingleActivator(LogicalKeyboardKey.space): _player.playOrPause,
        const SingleActivator(LogicalKeyboardKey.keyK): _player.playOrPause,
        const SingleActivator(LogicalKeyboardKey.mediaPlayPause): _player.playOrPause,
        const SingleActivator(LogicalKeyboardKey.keyJ): () => _seek(-10),
        const SingleActivator(LogicalKeyboardKey.keyL): () => _seek(10),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _seek(-10),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _seek(10),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): () => _seek(-90),
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): () => _seek(90),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _volume(5),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _volume(-5),
        const SingleActivator(LogicalKeyboardKey.keyM): () => _player.setVolume(_player.state.volume > 0 ? 0 : 100),
        const SingleActivator(LogicalKeyboardKey.keyF): () => _videoKey.currentState?.toggleFullscreen(),
        const SingleActivator(LogicalKeyboardKey.keyN, shift: true): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.keyP, shift: true): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.mediaTrackNext): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): () => _go(-1),
        // Esc: to'liq ekrandan chiqish, aks holda pleyerni yopish
        const SingleActivator(LogicalKeyboardKey.escape): () {
          final v = _videoKey.currentState;
          if (v != null && v.isFullscreen()) {
            v.exitFullscreen();
          } else {
            Navigator.maybePop(context);
          }
        },
      };

  Widget _button(String tip, IconData icon, VoidCallback? onPressed) => Tooltip(
        message: tip,
        child: MaterialDesktopCustomButton(
          onPressed: onPressed ?? () {},
          icon: Icon(icon, color: onPressed == null ? Colors.white38 : Colors.white),
        ),
      );

  MaterialDesktopVideoControlsThemeData _controls({required bool fullscreen}) => MaterialDesktopVideoControlsThemeData(
        keyboardShortcuts: _keys,
        toggleFullscreenOnDoublePress: true,
        modifyVolumeOnScroll: true,
        seekBarPositionColor: const Color(0xFFFF2D55),
        seekBarThumbColor: const Color(0xFFFF2D55),
        buttonBarButtonSize: 26,
        topButtonBar: fullscreen
            ? [
                Text('${widget.anime.nom} — ${_ep.qism}-qism',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
              ]
            : const [],
        bottomButtonBar: [
          if (_episodes.length > 1) _button('Oldingi qism (Shift+P)', Icons.skip_previous_rounded, _hasPrev ? () => _go(-1) : null),
          _button('90 soniya orqaga (Shift+←)', Icons.fast_rewind_rounded, () => _seek(-90)),
          _button('10 soniya orqaga (J, ←)', Icons.replay_10_rounded, () => _seek(-10)),
          const MaterialDesktopPlayOrPauseButton(),
          _button('10 soniya oldinga (L, →)', Icons.forward_10_rounded, () => _seek(10)),
          _button('90 soniya oldinga (Shift+→)', Icons.fast_forward_rounded, () => _seek(90)),
          if (_episodes.length > 1) _button('Keyingi qism (Shift+N)', Icons.skip_next_rounded, _hasNext ? () => _go(1) : null),
          const MaterialDesktopVolumeButton(),
          const MaterialDesktopPositionIndicator(),
          const Spacer(),
          PopupMenuButton<double>(
            tooltip: 'Ijro tezligi',
            initialValue: _speed,
            onSelected: _setSpeed,
            itemBuilder: (_) => [
              for (final s in _speeds) PopupMenuItem(value: s, child: Text(s == 1.0 ? 'Normal' : '${s}x')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(_speed == 1.0 ? '1x' : '${_speed}x',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
          const MaterialDesktopFullscreenButton(),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${widget.anime.nom} — ${_ep.qism}-qism', style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Videolar papkasiga saqlash',
            icon: const Icon(Icons.download_rounded),
            onPressed: _path == null ? null : _saveToVideos,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
          : _path == null
              ? const Center(child: CircularProgressIndicator())
              : MaterialDesktopVideoControlsTheme(
                  normal: _controls(fullscreen: false),
                  fullscreen: _controls(fullscreen: true),
                  child: Video(key: _videoKey, controller: _video),
                ),
    );
  }
}
