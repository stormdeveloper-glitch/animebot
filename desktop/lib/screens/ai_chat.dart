import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _Msg {
  final String text;
  final bool me;
  final String? question; // AI javobiga sabab bo'lgan savol: shikoyatda yuboriladi
  _Msg(this.text, this.me, [this.question]);
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[_Msg("Salom! Men AnimeUZ AI yordamchisiman. Qanday anime ko'rmoqchisiz? Janr yoki kayfiyatni yozing.", false)];
  bool _busy = false;
  (int, int)? _quota;

  @override
  void initState() {
    super.initState();
    _refreshQuota();
  }

  Future<void> _refreshQuota() async {
    try {
      final q = await Api.aiQuota(await Store.deviceId());
      if (mounted) setState(() => _quota = q);
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    setState(() {
      _msgs.add(_Msg(text, true));
      _busy = true;
    });
    _toEnd();
    String reply;
    try {
      reply = await Api.aiChat(text, await Store.deviceId());
    } on ApiError catch (e) {
      reply = '$e'; // server xatoni o'zbekcha matn bilan qaytaradi
    } catch (_) {
      reply = "Server bilan bog'lanib bo'lmadi.";
    }
    if (!mounted) return;
    setState(() {
      _msgs.add(_Msg(reply, false, text));
      _busy = false;
    });
    _toEnd();
    _refreshQuota();
  }

  // Google Play Generativ AI siyosati: haqoratli/zararli javobni ilova ichidan shikoyat qilish
  Future<void> _reportReply(_Msg m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Javobni shikoyat qilish'),
        content: const Text("Bu AI javobi haqoratli, zararli yoki noto'g'rimi? Savol va javob adminlarga yuboriladi."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yuborish')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Api.report('complaint', 'AI javob (ilova)', '', 'Savol: ${m.question}\n---\nAI javobi: ${m.text}');
      messenger.showSnackBar(const SnackBar(content: Text('Shikoyat yuborildi. Rahmat!')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiError ? '$e' : "Yuborib bo'lmadi")));
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
      });

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.auto_awesome_rounded, color: violet),
          SizedBox(width: 8),
          Text('AI yordamchi', style: TextStyle(fontWeight: FontWeight.w900)),
        ]),
        actions: [
          if (_quota != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: Tag('${_quota!.$1}/${_quota!.$2}', gradient: gradViolet)),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: _msgs.length + (_busy ? 1 : 0),
            itemBuilder: (_, i) => i == _msgs.length ? const _Typing() : FadeSlideIn(index: 0, child: _messageView(_msgs[i])),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Savol yozing...'),
                ),
              ),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: gradAccent),
                child: IconButton(onPressed: _busy ? null : _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _bubble(_Msg m) => Align(
        alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: m.me ? gradAccent : null,
            color: m.me ? null : card,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(m.me ? 18 : 4),
              bottomRight: Radius.circular(m.me ? 4 : 18),
            ),
          ),
          child: SelectableText(m.text, style: const TextStyle(height: 1.4)),
        ),
      );

  Widget _messageView(_Msg m) => m.question == null
      ? _bubble(m)
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _bubble(m),
          TextButton.icon(
            onPressed: () => _reportReply(m),
            style: TextButton.styleFrom(foregroundColor: muted, visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.flag_outlined, size: 16),
            label: const Text('Shikoyat', style: TextStyle(fontSize: 12)),
          ),
        ]);
}

class _Typing extends StatelessWidget {
  const _Typing();
  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Skeleton(width: 70, height: 34, radius: 18),
        ),
      );
}
