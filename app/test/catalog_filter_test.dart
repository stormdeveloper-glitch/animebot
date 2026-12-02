import 'package:app/api.dart';
import 'package:app/screens/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

Anime _a(int id, String type, String age, int q) =>
    Anime.fromJson({'id': id, 'nom': 'A$id', 'aniType': type, 'yosh_toifa': age, 'qidiruv': q});

void main() {
  final all = [_a(1, 'OnGoing', '0+', 5), _a(2, 'Tugallangan', '13+', 9), _a(3, 'OnGoing', '18+', 1), _a(4, '', '16+', 3)];
  List<int> ids(String f) => applyFilter(all, f).map((a) => a.id).toList();

  test('holat filtrlari', () {
    expect(ids('ongoing'), [1, 3]);
    expect(ids('done'), [2, 4]);
    expect(ids('all'), [1, 2, 3, 4]);
  });
  test('saralash', () {
    expect(ids('top'), [2, 1, 4, 3]);
    expect(ids('new'), [4, 3, 2, 1]);
  });
  test('yosh: shu yoshgacha, 18+ faqat 18+', () {
    expect(ids('age0'), [1]);
    expect(ids('age13'), [1, 2]);
    expect(ids('age16'), [1, 2, 4]);
    expect(ids('age18'), [3]);
  });
}
