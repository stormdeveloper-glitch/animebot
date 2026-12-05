import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Videolar ilovaning shaxsiy data papkasida saqlanadi (boshqa ilovalar ko'rmaydi).
/// TDLib ham fayllarini shu papka ichiga yozadi, shuning uchun tozalash hammasini qamraydi.
class VideoCache {
  static Future<Directory> dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/videos');
    return d.create(recursive: true);
  }

  static Future<int> sizeBytes() async {
    var total = 0;
    await for (final f in (await dir()).list(recursive: true)) {
      if (f is File) total += await f.length();
    }
    return total;
  }

  /// To'liq yuklangan fayl nomidan dataId (`123.mp4` → 123); .part va boshqalar → null.
  static int? dataIdOf(String name) => int.tryParse(RegExp(r'^(\d+)\.mp4$').firstMatch(name)?.group(1) ?? '');

  /// Internetsiz o'ynaydigan qismlar: (dataId, fayl, hajmi).
  static Future<List<(int, File, int)>> downloads() async {
    final out = <(int, File, int)>[];
    await for (final f in (await dir()).list()) {
      final id = f is File ? dataIdOf(f.uri.pathSegments.last) : null;
      if (id != null) out.add((id, f as File, await f.length()));
    }
    return out;
  }

  static Future<void> clear() async {
    final d = await dir();
    await d.delete(recursive: true);
    await d.create();
  }

  /// "Videolar\AnimeUZ" papkasiga nusxa ko'chiradi; asl fayl keshda qoladi. Saqlangan fayl yo'lini qaytaradi.
  static Future<String> saveToVideos(String path, String name) async {
    final home = Platform.environment['USERPROFILE'] ?? (await getApplicationDocumentsDirectory()).path;
    final dir = await Directory('$home/Videos/AnimeUZ').create(recursive: true);
    final safe = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_'); // Windows fayl nomida taqiqlangan belgilar
    return (await File(path).copy('${dir.path}/$safe.mp4')).path;
  }

  static String formatSize(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB'];
    var v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
  }
}
