import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../ad_banner.dart';
import '../push.dart';
import '../store.dart';
import '../theme.dart';
import '../video_cache.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _size = VideoCache.sizeBytes();
  final _privacyRequired = privacyOptionsRequired();
  late Future<bool> _push = Store.pushEnabled();

  Future<void> _setPush(bool on) async {
    var ok = false;
    try {
      ok = await Push.setEnabled(on);
    } catch (_) {}
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(on ? 'Bildirishnoma ruxsati berilmadi' : "O'chirib bo'lmadi, internetni tekshiring")));
    }
    setState(() => _push = Store.pushEnabled());
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keshni tozalash'),
        content: const Text('Yuklangan barcha videolar o\'chiriladi. Galereyaga saqlanganlari qoladi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Tozalash')),
        ],
      ),
    );
    if (ok != true) return;
    await VideoCache.clear();
    setState(() => _size = VideoCache.sizeBytes());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sozlamalar')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Mavzu'),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ValueListenableBuilder(
              valueListenable: themeMode,
              builder: (_, mode, _) => SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ThemeMode.dark, label: Text("Qorong'i"), icon: Icon(Icons.dark_mode_outlined)),
                  ButtonSegment(value: ThemeMode.light, label: Text("Yorug'"), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.system, label: Text('Tizim'), icon: Icon(Icons.phone_android_outlined)),
                ],
                selected: {mode},
                onSelectionChanged: (s) => setThemeMode(s.first),
              ),
            ),
          ),
        ),
        FutureBuilder<bool>(
          future: _push,
          builder: (_, snap) => SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: const Text('Bildirishnomalar'),
            subtitle: const Text('Yangi qismlar chiqqanda xabar berish'),
            value: snap.data ?? false,
            onChanged: snap.hasData ? _setPush : null,
          ),
        ),
        FutureBuilder<int>(
          future: _size,
          builder: (_, snap) => ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Video kesh'),
            subtitle: Text(snap.hasData ? VideoCache.formatSize(snap.data!) : 'Hisoblanmoqda...'),
            trailing: FilledButton.tonal(onPressed: snap.data == 0 ? null : _clear, child: const Text('Tozalash')),
          ),
        ),
        FutureBuilder<bool>(
          future: _privacyRequired,
          builder: (_, snap) => snap.data != true
              ? const SizedBox.shrink()
              : ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Reklama maxfiyligi'),
                  subtitle: const Text("Reklama rozilik sozlamalarini o'zgartirish"),
                  onTap: () => ConsentForm.showPrivacyOptionsForm((_) {}),
                ),
        ),
        FutureBuilder<PackageInfo>(
          future: PackageInfo.fromPlatform(),
          builder: (_, snap) => ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Versiya'),
            subtitle: Text(snap.data?.version ?? ''),
          ),
        ),
      ]),
    );
  }
}
