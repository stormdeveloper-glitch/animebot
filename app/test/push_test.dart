import 'package:app/push.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseAnimeId: matn va son', () {
    expect(parseAnimeId({'anime_id': '42'}), 42);
    expect(parseAnimeId({'anime_id': ' 7 '}), 7);
    expect(parseAnimeId({'anime_id': 15}), 15);
  });

  test("parseAnimeId: noto'g'ri qiymatlar null", () {
    expect(parseAnimeId({}), isNull);
    expect(parseAnimeId({'anime_id': ''}), isNull);
    expect(parseAnimeId({'anime_id': 'abc'}), isNull);
    expect(parseAnimeId({'anime_id': '0'}), isNull);
    expect(parseAnimeId({'anime_id': -3}), isNull);
  });

  test("parseAnimeLink: sayt havolasi va yo'l", () {
    expect(parseAnimeLink('https://animes.uz/poster/12'), 12);
    expect(parseAnimeLink('/poster/7'), 7);
    expect(parseAnimeLink('/'), isNull);
    expect(parseAnimeLink('/poster/abc'), isNull);
    expect(parseAnimeLink('/poster/5/extra'), isNull);
    expect(parseAnimeLink('/admin'), isNull);
  });
}
