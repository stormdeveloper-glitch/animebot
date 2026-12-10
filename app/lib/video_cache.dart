import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// Videolar ilovaning o'z papkalarida saqlanadi (ruxsat kerak emas, ilova o'chirilsa o'chadi):
/// 1) telefon xotirasi `Android/data/uz.animeofficial.app/files/videos`,
/// 2) SD-karta bo'lsa undagi xuddi shunday papka, 3) oxirgi zaxira — ichki (yashirin) papka.
/// Biri to'lsa yuklash keyingisiga ko'chadi (telegram.dart). Eski joydagi fayllar ham topiladi.
class VideoCache {
  /// Testlar uchun: xotiralar ro'yxatini almashtirish.
  @visibleForTesting
  static Future<List<Directory>> Function()? debugDirs;

  static Future<List<Directory>> dirs() async {
    if (debugDirs != null) return debugDirs!();
    final roots = <Directory>[];
    try {
      roots.addAll(await getExternalStorageDirectories() ?? const []); // Android/data/<paket>/files
    } catch (_) {} // faqat Android'da bor
    roots.add(await getApplicationSupportDirectory());
    final out = <Directory>[];
    for (final r in roots) {
      try {
        out.add(await Directory('${r.path}/videos').create(recursive: true));
      } on FileSystemException {
        if (r == roots.last && out.isEmpty) rethrow; // SD-karta chiqarilgan bo'lsa tashlab ketiladi
      }
    }
    return out;
  }

  static Future<Directory> dir() async => (await dirs()).first;

  /// Fayl qaysi xotirada bo'lsa o'sha; hech qayerda yo'q bo'lsa null.
  static Future<File?> find(String name) async {
    for (final d in await dirs()) {
      final f = File('${d.path}/$name');
      if (await f.exists()) return f;
    }
    return null;
  }

  /// Xotira to'lganda ko'chiladigan keyingi papka; oxirgisi bo'lsa null.
  static Directory? nextAfter(List<Directory> dirs, String currentPath) {
    final i = dirs.indexWhere((d) => d.path == currentPath);
    return i >= 0 && i + 1 < dirs.length ? dirs[i + 1] : null;
  }

  /// "Xotira to'ldi": ENOSPC (Android/Linux 28), ERROR_DISK_FULL (Windows 112).
  static bool isNoSpace(Object e) => e is FileSystemException && const {28, 112}.contains(e.osError?.errorCode);

  static Future<int> sizeBytes() async {
    var total = 0;
    for (final d in await dirs()) {
      await for (final f in d.list(recursive: true)) {
        if (f is File) total += await f.length();
      }
    }
    return total;
  }

  /// To'liq yuklangan fayl nomidan dataId (`123.mp4` → 123); .part va boshqalar → null.
  static int? dataIdOf(String name) => int.tryParse(RegExp(r'^(\d+)\.mp4$').firstMatch(name)?.group(1) ?? '');

  /// Internetsiz o'ynaydigan qismlar: (dataId, fayl, hajmi).
  static Future<List<(int, File, int)>> downloads() async {
    final out = <(int, File, int)>[];
    for (final d in await dirs()) {
      await for (final f in d.list()) {
        final id = f is File ? dataIdOf(f.uri.pathSegments.last) : null;
        if (id != null) out.add((id, f as File, await f.length()));
      }
    }
    return out;
  }

  static Future<void> clear() async {
    for (final d in await dirs()) {
      await d.delete(recursive: true);
      await d.create();
    }
  }

  /// Galereyaga nusxa ko'chiradi; asl fayl keshda qoladi.
  static Future<void> saveToGallery(String path) async {
    if (!await Gal.hasPermission(toAlbum: true)) await Gal.requestPermission(toAlbum: true);
    await Gal.putVideo(path, album: 'AnimeBot');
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
