import 'dart:io';

import 'package:app/video_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("xotira to'lsa keyingi xotira tanlanadi, oxirgisidan keyin yo'q", () {
    final dirs = [Directory('/int/videos'), Directory('/sd/videos')];
    expect(VideoCache.nextAfter(dirs, '/int/videos')?.path, '/sd/videos');
    expect(VideoCache.nextAfter(dirs, '/sd/videos'), null);
    expect(VideoCache.nextAfter(dirs, '/boshqa'), null);
    expect(VideoCache.nextAfter([Directory('/int/videos')], '/int/videos'), null); // SD-karta yo'q
  });

  test("faqat 'xotira to'ldi' xatosi ko'chishga sabab bo'ladi", () {
    expect(VideoCache.isNoSpace(const FileSystemException('w', 'f', OSError('No space left on device', 28))), true);
    expect(VideoCache.isNoSpace(const FileSystemException('w', 'f', OSError('disk full', 112))), true);
    expect(VideoCache.isNoSpace(const FileSystemException('w', 'f', OSError('Permission denied', 13))), false);
    expect(VideoCache.isNoSpace(const FileSystemException('w', 'f')), false);
    expect(VideoCache.isNoSpace(Exception('x')), false);
  });

  test("faqat to'liq yuklangan fayl nomidan dataId olinadi", () {
    expect(VideoCache.dataIdOf('123.mp4'), 123);
    expect(VideoCache.dataIdOf('123.mp4.part'), null);
    expect(VideoCache.dataIdOf('abc.mp4'), null);
    expect(VideoCache.dataIdOf('td_123.mp4'), null);
  });
}
