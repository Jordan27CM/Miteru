import '../services/text_clean.dart';

class Anime {
  final int idMal;
  final String title;
  final String coverImage;
  final String? bannerImage;
  final String hexColor;
  
  final String? description;
  final List<String>? genres;
  final int? episodes;
  final String? status;
  final int? averageScore;
  
  // Nuevos campos
  final String? format;
  final String? season;
  final int? seasonYear;
  final String? studio;
  final String? trailerId;
  final int? nextEpisodeTime;
  final List<Map<String, String>>? characters;
  final List<Map<String, dynamic>>? relations;
  final bool? isAdult;
  final String? ageRating;
  final int? popularityRank;
  final String? director;
  final String? musician;
  final List<String>? tags;
  final List<Map<String, dynamic>>? recommendations;
  final int? duration;
  final List<Map<String, dynamic>>? streamingEpisodes;

  Anime({
    required this.idMal,
    required this.title,
    required this.coverImage,
    this.bannerImage,
    required this.hexColor,
    this.description,
    this.genres,
    this.episodes,
    this.status,
    this.averageScore,
    this.format,
    this.season,
    this.seasonYear,
    this.studio,
    this.trailerId,
    this.nextEpisodeTime,
    this.characters,
    this.relations,
    this.isAdult,
    this.ageRating,
    this.popularityRank,
    this.director,
    this.musician,
    this.tags,
    this.recommendations,
    this.duration,
    this.streamingEpisodes,
  });

  factory Anime.fromJson(Map<String, dynamic> json) {
    List<String>? parsedGenres;
    if (json['genres'] != null) {
      parsedGenres = List<String>.from(json['genres']);
    }

    // Extraer estudio principal si existe
    String? mainStudio;
    if (json['studios'] != null && json['studios']['nodes'] != null && (json['studios']['nodes'] as List).isNotEmpty) {
      final studioNode = (json['studios']['nodes'] as List).first;
      mainStudio = studioNode['name'];
    }

    // Extraer personajes
    List<Map<String, String>>? parsedCharacters;
    if (json['characters'] != null && json['characters']['edges'] != null) {
      parsedCharacters = [];
      for (var edge in json['characters']['edges']) {
        final node = edge['node'];
        if (node != null) {
          parsedCharacters.add({
            'name': node['name']['full'] ?? 'Desconocido',
            'image': node['image']['large'] ?? '',
          });
        }
      }
    }

    // Extraer relaciones
    List<Map<String, dynamic>>? parsedRelations;
    if (json['relations'] != null && json['relations']['edges'] != null) {
      parsedRelations = [];
      for (var edge in json['relations']['edges']) {
        final node = edge['node'];
        if (node != null && node['type'] == 'ANIME' && node['idMal'] != null) {
          parsedRelations.add({
            'idMal': node['idMal'],
            'title': node['title']?['romaji'] ?? 'Desconocido',
            'coverImage': node['coverImage']?['large'] ?? '',
            'hexColor': node['coverImage']?['color'] ?? '#311b92',
            'relationType': edge['relationType'] ?? 'RELATED',
          });
        }
      }
    }

    // Nuevos campos
    int? popRank;
    if (json['rankings'] != null) {
      for (var rank in json['rankings']) {
        if (rank['type'] == 'POPULAR' && rank['rank'] != null) {
          popRank = rank['rank'];
          break;
        }
      }
    }

    List<String>? parsedTags;
    if (json['tags'] != null) {
      parsedTags = [];
      int count = 0;
      for (var tag in json['tags']) {
        if (count >= 5) break; // Solo top 5 tags
        if (tag['name'] != null) {
          parsedTags.add(tag['name']);
          count++;
        }
      }
    }

    String? foundDirector;
    String? foundMusician;
    if (json['staff'] != null && json['staff']['edges'] != null) {
      for (var edge in json['staff']['edges']) {
        final role = edge['role'] as String?;
        final name = edge['node']?['name']?['full'];
        if (role != null && name != null) {
          if (role.toLowerCase().contains('director') && foundDirector == null) {
            foundDirector = name;
          }
          if (role.toLowerCase().contains('music') && foundMusician == null) {
            foundMusician = name;
          }
        }
      }
    }

    List<Map<String, dynamic>>? parsedRecommendations;
    if (json['recommendations'] != null && json['recommendations']['edges'] != null) {
      parsedRecommendations = [];
      for (var edge in json['recommendations']['edges']) {
        final recNode = edge['node']?['mediaRecommendation'];
        if (recNode != null && recNode['idMal'] != null) {
          parsedRecommendations.add({
            'idMal': recNode['idMal'],
            'title': recNode['title']?['romaji'] ?? 'Desconocido',
            'coverImage': recNode['coverImage']?['large'] ?? '',
            'hexColor': recNode['coverImage']?['color'] ?? '#311b92',
          });
        }
      }
    }

    List<Map<String, dynamic>>? parsedStreaming;
    if (json['streamingEpisodes'] != null) {
      parsedStreaming = [];
      for (var ep in json['streamingEpisodes']) {
        // En este punto los episodios de Kitsu ya vendrán procesados desde el servicio
        parsedStreaming.add({
          'title': ep['title'],
          'thumbnail': ep['thumbnail'] ?? '',
          'url': ep['url'] ?? '',
          'site': ep['site'] ?? 'Desconocido',
          'synopsis': ep['synopsis'],
          'number': ep['number'],
          'length': ep['length'],
          'score': ep['score'],
          'filler': ep['filler'],
          'recap': ep['recap'],
          'aired': ep['aired'],
          'titleJapanese': ep['titleJapanese'],
          'titleRomaji': ep['titleRomaji'],
        });
      }
    }

    return Anime(
      idMal: json['idMal'] ?? 0,
      title: fixMojibake(json['title']['romaji'] ?? 'Título desconocido'),
      coverImage: json['coverImage']['large'] ?? '',
      bannerImage: json['bannerImage'],
      hexColor: json['coverImage']['color'] ?? '#311b92',
      description: json['description'],
      genres: parsedGenres,
      episodes: json['episodes'],
      status: json['status'],
      averageScore: json['averageScore'],
      format: json['format'],
      season: json['season'],
      seasonYear: json['seasonYear'],
      studio: mainStudio,
      trailerId: (json['trailer'] != null && json['trailer']['site'] == 'youtube') ? json['trailer']['id'] : null,
      nextEpisodeTime: json['nextAiringEpisode']?['timeUntilAiring'],
      characters: parsedCharacters,
      relations: parsedRelations,
      isAdult: json['isAdult'] ?? false,
      ageRating: json['ageRating'],
      popularityRank: popRank,
      director: foundDirector,
      musician: foundMusician,
      tags: parsedTags,
      recommendations: parsedRecommendations,
      duration: json['duration'],
      streamingEpisodes: parsedStreaming,
    );
  }
}
