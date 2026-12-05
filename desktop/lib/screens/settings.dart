import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../theme.dart';
import '../video_cache.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _size = VideoCache.sizeBytes();

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keshni tozalash'),
        content: const Text("Yuklangan barcha videolar o'chiriladi. Videolar/AnimeUZ papkasiga saqlanganlari qoladi."),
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
                  ButtonSegment(value: ThemeMode.system, label: Text('Tizim'), icon: Icon(Icons.computer_outlined)),
                ],
                selected: {mode},
                onSelectionChanged: (s) => setThemeMode(s.first),
              ),
            ),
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
