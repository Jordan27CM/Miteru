import 'services/anilist_service.dart';

void main() async {
  try {
    final matches = await AniListService.matchAnime(
      genreIn: ['Action'],
      genreNotIn: [],
    );
    print('Matches found: \${matches.length}');
  } catch (e) {
    print('Error: \$e');
  }
}
