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
}
