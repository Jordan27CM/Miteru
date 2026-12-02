import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/models/anime_model.dart';

Map<String, dynamic> details() => {
      'idMal': 16498,
      'title': {'romaji': 'Shingeki no Kyojin'},
      'coverImage': {'large': 'https://img/cover.jpg', 'color': '#e4a15d'},
      'genres': ['Action', 'Drama'],
      'episodes': 25,
      'isAdult': false,
      'ageRating': 'R - 17+ (violence & profanity)',
      'studios': {'nodes': [{'name': 'Wit Studio'}]},
      'trailer': {'id': 'abc123', 'site': 'youtube'},
      'rankings': [{'type': 'RATED', 'rank': 50}, {'type': 'POPULAR', 'rank': 1}],
      'tags': [for (var i = 0; i < 8; i++) {'name': 'Tag $i'}],
      'staff': {
        'edges': [
          {'role': 'Original Creator', 'node': {'name': {'full': 'Hajime Isayama'}}},
          {'role': 'Director', 'node': {'name': {'full': 'Tetsurou Araki'}}},
          {'role': 'Music', 'node': {'name': {'full': 'Hiroyuki Sawano'}}},
        ]
      },
      'characters': {
        'edges': [
          {'node': {'name': {'full': 'Eren Yeager'}, 'image': {'large': 'https://img/eren.jpg'}}},
        ]
      },
      'relations': {
        'edges': [
          {'relationType': 'SEQUEL', 'node': {'idMal': 25777, 'title': {'romaji': 'Season 2'}, 'type': 'ANIME', 'coverImage': {'large': 'x', 'color': null}}},
          {'relationType': 'SOURCE', 'node': {'idMal': 23390, 'title': {'romaji': 'Manga'}, 'type': 'MANGA'}},
          {'relationType': 'SIDE_STORY', 'node': {'idMal': null, 'title': {'romaji': 'Sin id'}, 'type': 'ANIME'}},
        ]
      },
      'recommendations': {
        'edges': [
          {'node': {'mediaRecommendation': {'idMal': 1535, 'title': {'romaji': 'Death Note'}, 'coverImage': {'large': 'y'}}}},
          {'node': {'mediaRecommendation': null}},
        ]
      },
    };

void main() {
  test('lee la ficha completa de AniList', () {
    final a = Anime.fromJson(details());
    expect(a.idMal, 16498);
    expect(a.title, 'Shingeki no Kyojin');
    expect(a.studio, 'Wit Studio');
    expect(a.trailerId, 'abc123');
    expect(a.popularityRank, 1);
    expect(a.tags, hasLength(5)); // solo las 5 primeras
    expect(a.director, 'Tetsurou Araki');
    expect(a.musician, 'Hiroyuki Sawano');
    expect(a.characters!.single['name'], 'Eren Yeager');
    expect(a.relations!.map((r) => r['idMal']), [25777]); // fuera manga y relaciones sin id
    expect(a.recommendations!.single['title'], 'Death Note');
    expect(a.ageRating, startsWith('R - 17+'));
  });

  test('datos mínimos: valores por defecto y sin campos opcionales', () {
    final a = Anime.fromJson({'idMal': 1, 'title': {'romaji': null}, 'coverImage': {'large': null, 'color': null}});
    expect(a.title, 'Título desconocido');
    expect(a.coverImage, '');
    expect(a.hexColor, '#311b92');
    expect(a.characters, isNull);
    expect(a.trailerId, isNull);
  });

  test('tráiler que no es de YouTube no se usa', () {
    final json = details()..['trailer'] = {'id': 'x', 'site': 'dailymotion'};
    expect(Anime.fromJson(json).trailerId, isNull);
  });

  test('repara títulos mal codificados', () {
    final json = details()..['title'] = {'romaji': 'PokÃ©mon'};
    expect(Anime.fromJson(json).title, 'Pokémon');
  });
}
