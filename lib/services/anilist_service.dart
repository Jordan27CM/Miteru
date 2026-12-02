import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'api_client.dart';
import 'error_reporter.dart';
import 'text_clean.dart';
import 'package:translator/translator.dart';
import '../models/anime_model.dart';

class AniListService {
  static const String _url = 'https://graphql.anilist.co';

  static Future<List<Anime>> getTrendingAnime() async {
    const String query = '''
      query {
        Page(page: 1, perPage: 20) {
          media(type: ANIME, isAdult: false, sort: TRENDING_DESC) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            episodes averageScore seasonYear
          }
        }
      }
    ''';
    return _fetchAnimeList(query);
  }

  static Future<List<Anime>> getTopAiringAnime() async {
    const String query = '''
      query {
        Page(page: 1, perPage: 5) {
          media(type: ANIME, isAdult: false, status: RELEASING, sort: POPULARITY_DESC) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            episodes averageScore seasonYear
          }
        }
      }
    ''';
    return _fetchAnimeList(query);
  }

  static Future<List<Anime>> searchAnime(String search) async {
    try {
      // 1. Usar Jikan (MyAnimeList API) para la búsqueda parcial porque AniList falla con prefijos cortos (ej: "juju")
      final jikanResponse = await ApiClient.get(Uri.parse('https://api.jikan.moe/v4/anime?q=$search&limit=20&order_by=members&sort=desc&sfw=true'));
      
      if (jikanResponse.statusCode == 200) {
        final jikanData = json.decode(jikanResponse.body);
        final List results = jikanData['data'] ?? [];
        
        if (results.isNotEmpty) {
          final List<int> malIds = results.map<int>((anime) => anime['mal_id'] as int).toList();
          
          // Obtener la información visual rica desde AniList
          final animes = await getAnimesByIds(malIds);
          
          // Ordenar los resultados para mantener el orden exacto de relevancia/popularidad de Jikan
          animes.sort((a, b) {
            final indexA = malIds.indexOf(a.idMal);
            final indexB = malIds.indexOf(b.idMal);
            return indexA.compareTo(indexB);
          });
          
          return animes;
        }
      }
    } catch (e, st) {
      reportError(e, st);
      // Fallback silencioso a AniList si Jikan falla
    }

    // 2. Fallback: Búsqueda nativa de AniList
    final String query = '''
      query(\$search: String) {
        Page(page: 1, perPage: 50) {
          media(search: \$search, type: ANIME, isAdult: false, sort: [POPULARITY_DESC]) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            seasonYear
            description
            genres
            episodes
            status
            averageScore
            popularity
          }
        }
      }
    ''';

    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'query': query,
          'variables': {'search': search}
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List animeList = data['data']['Page']['media'];
        
        animeList.sort((a, b) {
          final popA = a['popularity'] ?? 0;
          final popB = b['popularity'] ?? 0;
          return popB.compareTo(popA);
        });

        return animeList.map((json) => Anime.fromJson(json)).toList();
      } else {
        throw HttpStatusException(response.statusCode);
      }
    } catch (e, st) {
      reportError(e, st);
      throw Exception('Fallo la conexión: $e');
    }
  }

  static Future<List<Anime>> advancedSearchAnime({
    String? query,
    List<String>? genres,
    String? format,
    String? status,
    String sort = 'POPULARITY_DESC',
    int page = 1,
  }) async {
    List<String> queryFilters = [];
    List<String> queryVariables = ['\$page: Int'];
    Map<String, dynamic> variables = {'page': page};

    if (query != null && query.isNotEmpty) {
      queryFilters.add('search: \$search');
      queryVariables.add('\$search: String');
      variables['search'] = query;
    }
    if (genres != null && genres.isNotEmpty) {
      queryFilters.add('genre_in: \$genres');
      queryVariables.add('\$genres: [String]');
      variables['genres'] = genres;
    }
    if (format != null && format.isNotEmpty) {
      queryFilters.add('format: \$format');
      queryVariables.add('\$format: MediaFormat');
      variables['format'] = format;
    }
    if (status != null && status.isNotEmpty) {
      queryFilters.add('status: \$status');
      queryVariables.add('\$status: MediaStatus');
      variables['status'] = status;
    }

    String filtersString = queryFilters.isNotEmpty ? ', ${queryFilters.join(', ')}' : '';
    String variablesString = queryVariables.join(', ');

    final String gqlQuery = '''
      query($variablesString) {
        Page(page: \$page, perPage: 40) {
          media(type: ANIME, isAdult: false, sort: [$sort]$filtersString) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            episodes averageScore seasonYear
          }
        }
      }
    ''';

    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'query': gqlQuery,
          'variables': variables
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> animeList = data['data']['Page']['media'];
        return animeList.where((json) => json['idMal'] != null).map((json) => Anime.fromJson(json)).toList();
      } else {
        if (kDebugMode) debugPrint('AniList advanced search failed: ${response.statusCode}');
        return [];
      }
    } catch (e, st) {
      reportError(e, st);
      if (kDebugMode) debugPrint('AniList Exception: $e');
      return [];
    }
  }

  static Future<List<Anime>> matchAnime({
    required List<String> genreIn,
    required List<String> genreNotIn,
    int? episodesLesser,
    int? startDateGreater,
    int? averageScoreGreater,
  }) async {
    List<String> queryFilters = [];
    List<String> queryVariables = [];
    Map<String, dynamic> variables = {};

    if (genreIn.isNotEmpty) {
      queryFilters.add('genre_in: \$genreIn');
      queryVariables.add('\$genreIn: [String]');
      variables['genreIn'] = genreIn;
    }
    if (genreNotIn.isNotEmpty) {
      queryFilters.add('genre_not_in: \$genreNotIn');
      queryVariables.add('\$genreNotIn: [String]');
      variables['genreNotIn'] = genreNotIn;
    }
    if (episodesLesser != null) {
      queryFilters.add('episodes_lesser: \$episodesLesser');
      queryVariables.add('\$episodesLesser: Int');
      variables['episodesLesser'] = episodesLesser;
    }
    if (startDateGreater != null) {
      queryFilters.add('startDate_greater: \$startDateGreater');
      queryVariables.add('\$startDateGreater: FuzzyDateInt');
      variables['startDateGreater'] = startDateGreater;
    }
    if (averageScoreGreater != null) {
      queryFilters.add('averageScore_greater: \$averageScoreGreater');
      queryVariables.add('\$averageScoreGreater: Int');
      variables['averageScoreGreater'] = averageScoreGreater;
    }

    String filtersString = queryFilters.isNotEmpty ? ', ${queryFilters.join(', ')}' : '';
    String variablesString = queryVariables.isNotEmpty ? '(${queryVariables.join(', ')})' : '';

    final String gqlQuery = '''
      query$variablesString {
        Page(page: 1, perPage: 50) {
          media(type: ANIME, isAdult: false, sort: [POPULARITY_DESC]$filtersString) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            episodes averageScore seasonYear
            genres
          }
        }
      }
    ''';

    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'query': gqlQuery,
          'variables': variables
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> animeList = data['data']['Page']['media'];
        return animeList.where((json) => json['idMal'] != null).map((json) => Anime.fromJson(json)).toList();
      } else {
        if (kDebugMode) debugPrint('AniList match failed: ${response.statusCode}');
        return [];
      }
    } catch (e, st) {
      reportError(e, st);
      if (kDebugMode) debugPrint('AniList Match Exception: $e');
      return [];
    }
  }

  /// AniList devuelve como máximo 50 por página, así que una lista más larga se pide en tandas de 50.
  static Future<List<Anime>> getAnimesByIds(List<int> ids) async {
    final result = <Anime>[];
    for (var i = 0; i < ids.length; i += 50) {
      result.addAll(await _getAnimesPage(ids.sublist(i, i + 50 > ids.length ? ids.length : i + 50)));
    }
    return result;
  }

  static Future<List<Anime>> _getAnimesPage(List<int> ids) async {
    if (ids.isEmpty) return [];

    final String query = '''
      query(\$ids: [Int]) {
        Page(page: 1, perPage: 50) {
          media(idMal_in: \$ids, type: ANIME) {
            idMal
            title { romaji }
            coverImage { large color }
            bannerImage
            seasonYear
            description
                          genres
              episodes
              status
              averageScore
              duration
              streamingEpisodes {
                title
              }
            }
          }
        }
      ''';

    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'query': query,
          'variables': {'ids': ids}
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List animeList = data['data']['Page']['media'];
        return animeList.map((json) => Anime.fromJson(json)).toList();
      } else {
        throw HttpStatusException(response.statusCode);
      }
    } catch (e, st) {
      reportError(e, st);
      throw Exception('Fallo la conexión: $e');
    }
  }

  static Future<String?> getKitsuId(int malId) async {
    try {
      final res = await ApiClient.get(Uri.parse('https://kitsu.io/api/edge/mappings?filter[externalSite]=myanimelist/anime&filter[externalId]=$malId'));
      if (res.statusCode != 200) return null;
      final data = json.decode(res.body);
      if (data['data'] == null || data['data'].isEmpty) return null;
      final mappingItemUrl = data['data'][0]['relationships']['item']['links']['related'];
      final animeRes = await ApiClient.get(Uri.parse(mappingItemUrl));
      return json.decode(animeRes.body)['data']['id'];
    } catch (e, st) {
      reportError(e, st);
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchJikanEpisodes(int malId, int page) async {
    try {
      final res = await ApiClient.get(Uri.parse('https://api.jikan.moe/v4/anime/$malId/episodes?page=$page'));
      if (res.statusCode != 200) return [];
      final data = json.decode(res.body);
      if (data['data'] == null) return [];
      
      List<Map<String, dynamic>> episodes = [];
      for (var ep in data['data']) {
        episodes.add({
          'number': ep['mal_id'],
          'titleJapanese': ep['title_japanese'],
          'titleRomaji': ep['title_romanji'],
          'score': ep['score'],
          'filler': ep['filler'],
          'recap': ep['recap'],
          'aired': ep['aired'],
        });
      }
      return episodes;
    } catch (e, st) {
      reportError(e, st);
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchKitsuEpisodesBatch(String kitsuId, int offset) async {
    try {
      // Pedimos de a 40 episodios (2 páginas de 20 para ser eficientes)
      final req1 = ApiClient.get(Uri.parse('https://kitsu.io/api/edge/anime/$kitsuId/episodes?page[limit]=20&page[offset]=$offset'));
      final req2 = ApiClient.get(Uri.parse('https://kitsu.io/api/edge/anime/$kitsuId/episodes?page[limit]=20&page[offset]=${offset + 20}'));
      
      final responses = await Future.wait([req1, req2]);
      List<Map<String, dynamic>> episodes = [];
      
      for (var res in responses) {
        if (res.statusCode != 200) continue;
        final data = json.decode(res.body);
        if (data['data'] == null) continue;
        for (var ep in data['data']) {
          final attr = ep['attributes'];
          if (attr == null) continue;
          episodes.add({
            'title': attr['canonicalTitle'] is String ? fixMojibake(attr['canonicalTitle']) : null,
            'thumbnail': attr['thumbnail']?['original'],
            'synopsis': attr['synopsis'] is String ? cleanText(attr['synopsis']) : null,
            'number': attr['number'],
            'length': attr['length'],
          });
        }
      }
      return episodes;
    } catch (e, st) {
      reportError(e, st);
      return [];
    }
  }

  /// Clasificación por edad de MyAnimeList (p. ej. "R+ - Mild Nudity"); AniList solo marca el hentai.
  static Future<String?> _ageRating(int idMal) async {
    try {
      // Si Jikan tarda, la ficha no espera: se usa el plan B de minAgeFor (género Ecchi).
      final res = await ApiClient.get(Uri.parse('https://api.jikan.moe/v4/anime/$idMal')).timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      return json.decode(res.body)['data']?['rating'] as String?;
    } catch (e, st) {
      reportError(e, st);
      return null;
    }
  }

  static Future<Anime> getAnimeDetails(int idMal) async {
    final String query = '''
      query {
        Media(idMal: $idMal, type: ANIME) {
          idMal
          title { romaji }
          coverImage { large color }
          bannerImage
          description
          genres
          episodes
          status
          averageScore
          format
          season
          seasonYear
          duration
          streamingEpisodes {
            title
            thumbnail
            url
            site
          }
          isAdult
          tags { name }
          rankings { rank type }
          staff(sort: [RELEVANCE]) {
            edges {
              role
              node { name { full } }
            }
          }
          recommendations(sort: [RATING_DESC], page: 1, perPage: 10) {
            edges {
              node {
                mediaRecommendation {
                  idMal
                  title { romaji }
                  coverImage { large color }
                }
              }
            }
          }
          studios(isMain: true) {
            nodes { name }
          }
          trailer { id site }
          nextAiringEpisode { timeUntilAiring }
          characters(sort: [ROLE, RELEVANCE], page: 1, perPage: 15) {
            edges {
              node {
                name { full }
                image { large }
              }
            }
          }
          relations {
            edges {
              relationType
              node {
                idMal
                title { romaji }
                coverImage { large color }
                type
              }
            }
          }
        }
      }
    ''';

    final ratingFuture = _ageRating(idMal);
    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'query': query}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final animeData = data['data']['Media'];
        if (animeData != null) animeData['ageRating'] = await ratingFuture;
        
        if (animeData == null) {
          throw Exception('Anime no encontrado en AniList.');
        }

        if (animeData['description'] != null) {
          try {
            String cleanDesc = cleanText(animeData['description']);
            final translator = GoogleTranslator();
            final translation = await translator.translate(cleanDesc, to: 'es');
            animeData['description'] = translation.text; 
          } catch (e, st) {
            reportError(e, st, reason: 'Traducción de sinopsis');
          }
        }

        // Los episodios ya no se cargan aquí para optimizar la velocidad.
        // Se cargarán bajo demanda en EpisodesModal.
        
        return Anime.fromJson(animeData);
      } else {
        throw HttpStatusException(response.statusCode);
      }
    } catch (e, st) {
      reportError(e, st);
      throw Exception('Fallo la conexión: $e');
    }
  }

  static Future<List<Anime>> _fetchAnimeList(String query) async {
    try {
      final response = await ApiClient.post(
        Uri.parse(_url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'query': query}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List list = data['data']['Page']['media'];
        return list.map((json) => Anime.fromJson(json)).toList();
      } else {
        throw HttpStatusException(response.statusCode);
      }
    } catch (e, st) {
      reportError(e, st);
      throw Exception('Fallo la conexión con el servidor: $e');
    }
  }
}
