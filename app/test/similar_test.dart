import 'package:app/api.dart';
import 'package:app/screens/anime_page.dart';
import 'package:flutter_test/flutter_test.dart';

Anime _a(int id, String janri, [int q = 0]) => Anime.fromJson({'id': id, 'nom': 'A$id', 'janri': janri, 'qidiruv': q});

void main() {
  test('janrlarni ajratish', () {
    expect(genresOf('Ekshn, Drama #Fantastika|  '), {'ekshn', 'drama', 'fantastika'});
    expect(genresOf(''), <String>{});
  });
  test("o'xshashlar: umumiy janr soni, keyin ommaboplik; o'zi chiqmaydi", () {
    final me = _a(1, 'Ekshn, Drama, Fantastika');
    final all = [me, _a(2, 'Drama', 9), _a(3, 'ekshn, drama'), _a(4, 'Komediya'), _a(5, 'Fantastika', 20)];
    expect(similarAnimes(me, all).map((a) => a.id), [3, 5, 2]);
    expect(similarAnimes(me, all, n: 1).map((a) => a.id), [3]);
  });
}
