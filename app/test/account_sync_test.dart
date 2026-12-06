import 'package:app/api.dart';
import 'package:app/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Akkaunt sinxroni: lokal holat → server formati (syncPayload) → server javobi (applySync).
void main() {
  Anime a(int id) => Anime.fromJson({'id': id, 'nom': 'A$id'});

  // Store prefs nusxasini keshlaydi, shuning uchun har testdan oldin tozalanadi
  setUpAll(() => SharedPreferences.setMockInitialValues({}));
  setUp(() async => (await SharedPreferences.getInstance()).clear());

  test("o'chirilgan sevimli ham vaqti bilan yuboriladi, o'zgarish onChanged'ni chaqiradi", () async {
    var changes = 0;
    Store.onChanged = () => changes++;
    await Store.toggleFavorite(a(1));
    await Store.toggleFavorite(a(2));
    await Store.toggleFavorite(a(2)); // olib tashlandi
    await Store.saveProgress(a(1), 10, 3, 5000);
    expect(changes, 4);

    final p = await Store.syncPayload();
    final fav = {for (final f in p['fav'] as List) f['id']: f};
    expect(fav[1]['on'], true);
    expect(fav[1]['a']['nom'], 'A1');
    expect(fav[2]['on'], false);
    expect(fav[2]['t'], greaterThan(1));
    expect((p['hist'] as List).single['qism'], 3);
    Store.onChanged = null;
  });

  test('eski (vaqtsiz) sevimlilar t=1 bilan yuboriladi', () async {
    await (await SharedPreferences.getInstance()).setString('favorites', '[{"id":7,"nom":"A7"}]');
    final p = await Store.syncPayload();
    expect((p['fav'] as List).single, containsPair('t', 1));
  });

  test('server javobi lokal sevimlilar va tarixga yoziladi (yangisi birinchi)', () async {
    await Store.applySync({
      'fav': {
        '1': {'t': 100, 'on': true, 'a': {'id': 1, 'nom': 'A1'}},
        '2': {'t': 300, 'on': true, 'a': {'id': 2, 'nom': 'A2'}},
        '3': {'t': 200, 'on': false, 'a': null},
      },
      'hist': {
        '1': {'anime': {'id': 1, 'nom': 'A1'}, 'dataId': 10, 'qism': 3, 'posMs': 5000, 'ts': 100},
        '5': {'anime': {'id': 5, 'nom': 'A5'}, 'dataId': 50, 'qism': 1, 'posMs': 0, 'ts': 900},
      },
    });
    expect([for (final x in await Store.favorites()) x.id], [2, 1]);
    expect([for (final e in await Store.history()) e.anime.id], [5, 1]);
    // o'chirilgan (3) tombstone sifatida qoladi: keyingi sinxronda boshqa qurilmaga ham yetadi
    final p = await Store.syncPayload();
    expect((p['fav'] as List).firstWhere((f) => f['id'] == 3)['on'], false);
  });
}
