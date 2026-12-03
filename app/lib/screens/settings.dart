import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../ad_banner.dart';
import '../video_cache.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _size = VideoCache.sizeBytes();
  final _privacyRequired = privacyOptionsRequired();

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
