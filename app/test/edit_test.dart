import 'package:app/api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("admin bog'lagan edit animega havola beradi", () {
    final e = Edit.fromJson({'id': 1, 'title': 'AMV', 'video_url': '/v.mp4', 'anime_id': 42, 'anime_nom': 'Naruto'});
    expect(e.animeId, 42);
    expect(e.animeNom, 'Naruto');
    expect(botAnimeLink('animeuzbot', e.animeId!), 'https://t.me/animeuzbot?start=42');
  });

  test("bog'lanmagan editda anime tugmalari chiqmaydi", () {
    expect(Edit.fromJson({'id': 2, 'video_url': '/v.mp4'}).animeId, null);
    expect(Edit.fromJson({'id': 3, 'video_url': '/v.mp4', 'anime_id': null, 'anime_nom': null}).animeId, null);
    expect(Edit.fromJson({'id': 4, 'video_url': '/v.mp4', 'anime_id': 0}).animeId, null);
  });
}
