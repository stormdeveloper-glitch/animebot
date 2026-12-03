import 'package:app/video_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("faqat to'liq yuklangan fayl nomidan dataId olinadi", () {
    expect(VideoCache.dataIdOf('123.mp4'), 123);
    expect(VideoCache.dataIdOf('123.mp4.part'), null);
    expect(VideoCache.dataIdOf('abc.mp4'), null);
    expect(VideoCache.dataIdOf('td_123.mp4'), null);
  });
}
