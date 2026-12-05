import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'api.dart';
import 'video_cache.dart';

/// Telegram videosi server orqali keladi (bot tokeni serverda).
/// Kompyuterda lokal proxy: videoni ketma-ket videos/ papkasiga yozadi va shu paytning o'zida playerga beradi.
/// To'liq yuklangach `<dataId>.mp4` bo'lib qoladi va keyingi safar internetsiz ochiladi.
class Telegram {
  static HttpServer? _server;
  static final _active = <int, _Download>{};
  static const _ahead = 4 * 1024 * 1024; // shu masofadan uzoq seek keshsiz to'g'ridan-to'g'ri olinadi

  static Future<File> doneFile(int dataId) async => File('${(await VideoCache.dir()).path}/$dataId.mp4');

  /// Player uchun manba: tayyor fayl yo'li yoki lokal proxy URL.
  static Future<String> open(int dataId) async {
    final done = await doneFile(dataId);
    if (await done.exists()) return done.path;
    if (_server == null) {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _server!.listen(_handle);
    }
    final d = _active[dataId];
    if (d == null || d._ended) _active[dataId] = _Download(dataId, done)..start(); // xato bo'lsa qayta urinadi
    return 'http://127.0.0.1:${_server!.port}/$dataId';
  }

  /// Player yopilganda: yuklash to'xtaydi, .part qoladi va keyingi safar davom etadi.
  static void close(int dataId) => _active.remove(dataId)?.stop();

  static Future<http.StreamedResponse> _fetch(http.Client c, int dataId, String range) async {
    final url = Api.publicStreams[dataId];
    if (url == null) throw const HttpException("Qism manzili topilmadi, sahifani qayta oching");
    final req = http.Request('GET', Uri.parse(url))..headers['Range'] = range;
    return c.send(req);
  }

  static Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      final d = _active[int.tryParse(req.uri.pathSegments.firstOrNull ?? '')];
      if (d == null) {
        res.statusCode = HttpStatus.notFound;
        return;
      }
      await d.ready.future;
      final total = d.total;
      final range = req.headers.value(HttpHeaders.rangeHeader);
      var start = 0, end = total - 1;
      if (range != null && range.startsWith('bytes=')) {
        final p = range.substring(6).split(',').first.split('-');
        start = int.tryParse(p[0]) ?? 0;
        if (p.length > 1 && p[1].isNotEmpty) end = min(int.tryParse(p[1]) ?? end, total - 1);
      }
      if (start > end) {
        res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        res.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$total');
        return;
      }
      res.statusCode = range != null ? HttpStatus.partialContent : HttpStatus.ok;
      res.headers
        ..contentType = ContentType('video', 'mp4')
        ..contentLength = end - start + 1
        ..set(HttpHeaders.acceptRangesHeader, 'bytes');
      if (range != null) res.headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$total');

      if (start <= d.have + _ahead) {
        await d.serve(res, start, end);
      } else {
        final c = http.Client();
        try {
          await res.addStream((await _fetch(c, d.dataId, 'bytes=$start-$end')).stream);
        } finally {
          c.close();
        }
      }
    } catch (_) {
      // player seek qilib ulanishni uzdi yoki tarmoq xatosi — so'rov shunchaki yopiladi
    } finally {
      await res.close().catchError((_) => null);
    }
  }
}

class _Download {
  final int dataId;
  final File done;
  late final File part = File('${done.path}.part');
  final ready = Completer<void>();
  final _progress = StreamController<void>.broadcast();
  final _http = http.Client();
  int total = -1, have = 0;
  bool _ended = false;

  _Download(this.dataId, this.done);

  Future<void> start() async {
    try {
      have = await part.exists() ? await part.length() : 0;
      final res = await Telegram._fetch(_http, dataId, 'bytes=$have-');
      if (res.statusCode == HttpStatus.forbidden || res.statusCode == HttpStatus.unauthorized ||
          res.statusCode == HttpStatus.upgradeRequired || res.statusCode >= 500) {
        throw HttpException('Server: ${res.statusCode}');
      }
      final contentRange = res.headers['content-range'];
      if (contentRange == null) throw const HttpException('Content-Range yo\'q');
      total = int.parse(contentRange.split('/').last);
      ready.complete();
      if (res.statusCode == HttpStatus.partialContent) {
        final raf = await part.open(mode: FileMode.append);
        try {
          await for (final chunk in res.stream) {
            await raf.writeFrom(chunk);
            have += chunk.length;
            _progress.add(null);
          }
        } finally {
          await raf.close();
        }
      }
      if (have == total) await _finish();
    } catch (e) {
      if (!ready.isCompleted) ready.completeError(e);
    } finally {
      _ended = true;
      _progress.add(null);
      _http.close();
    }
  }

  // Windows'da serve() .part'ni o'qiyotgan bo'lsa rename rad etiladi — biroz kutib qayta urinamiz
  Future<void> _finish() async {
    for (var i = 0;; i++) {
      try {
        await part.rename(done.path);
        return;
      } on FileSystemException {
        if (i >= 20) rethrow;
        await Future.delayed(const Duration(milliseconds: 250));
      }
    }
  }

  void stop() => _http.close(); // oqim uziladi, start() finally'ga tushadi

  Future<void> serve(HttpResponse res, int start, int end) async {
    final raf = await (await done.exists() ? done : part).open();
    try {
      var pos = start;
      while (pos <= end) {
        if (pos >= have) {
          if (_ended) {
            // yuklash uzildi (disk to'la, tarmoq) — qolganini keshsiz to'g'ridan-to'g'ri serverdan beramiz
            final c = http.Client();
            try {
              await res.addStream((await Telegram._fetch(c, dataId, 'bytes=$pos-$end')).stream);
            } finally {
              c.close();
            }
            return;
          }
          await _progress.stream.first;
          continue;
        }
        await raf.setPosition(pos);
        final n = min(min(end + 1, have) - pos, 256 * 1024);
        res.add(await raf.read(n));
        await res.flush();
        pos += n;
      }
    } finally {
      await raf.close();
    }
  }
}
