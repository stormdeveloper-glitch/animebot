// Lokal proxy testi: soxta server videoni Range bilan beradi.
import 'dart:io';
import 'dart:math';

import 'package:app/api.dart';
import 'package:app/telegram.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

final data = List<int>.generate(3 * 1024 * 1024 + 777, (i) => i % 251);

Future<HttpServer> fakeApi() async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 18765);
  s.listen((req) async {
    final res = req.response;
    final total = data.length;
    final p = req.headers.value('range')!.substring(6).split('-');
    final start = int.parse(p[0]);
    final end = p[1].isEmpty ? total - 1 : min(int.parse(p[1]), total - 1);
    if (start >= total) {
      res.statusCode = 416;
      res.headers.set('content-range', 'bytes */$total');
    } else {
      res.statusCode = 206;
      res.headers.set('content-range', 'bytes $start-$end/$total');
      for (var i = start; i <= end; i += 64 * 1024) {
        res.add(data.sublist(i, min(i + 64 * 1024, end + 1)));
        await res.flush();
      }
    }
    await res.close();
  });
  return s;
}

Future<List<int>> get(String url, String range) async {
  final r = await http.get(Uri.parse(url), headers: {'Range': range});
  expect(r.statusCode, 206);
  return r.bodyBytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // binding HTTP'ni soxtalashtiradi, bizga haqiqiy lokal ulanish kerak
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('vc');
    PackageInfo.setMockInitialValues(
        appName: 'a', packageName: 'uz.animeofficial.app', version: '1.0.0', buildNumber: '1', buildSignature: '');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tmp.path);
  });

  test('stream, kesh va qayta ochish', () async {
    final api = await fakeApi();
    addTearDown(() => api.close(force: true));

    Api.publicStreams[7] = 'http://127.0.0.1:18765/media/7'; // kompyuter versiyasi saytning ochiq /media/ manzilidan oqadi
    final url = await Telegram.open(7);
    expect(url, startsWith('http://127.0.0.1:'));

    expect(await get(url, 'bytes=0-99'), data.sublist(0, 100));
    expect(await get(url, 'bytes=1048570-1048590'), data.sublist(1048570, 1048591));
    // uzoq seek: keshsiz to'g'ridan-to'g'ri
    expect(await get(url, 'bytes=${data.length - 50}-'), data.sublist(data.length - 50));

    final done = await Telegram.doneFile(7);
    for (var i = 0; i < 100 && !await done.exists(); i++) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    expect(await done.readAsBytes(), data);

    Telegram.close(7);
    expect(await Telegram.open(7), done.path); // keyingi safar internetsiz
  });
}
