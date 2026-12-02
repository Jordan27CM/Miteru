import 'package:web_anime/services/anilist_service.dart';

void main() async {
  try {
    final trending = await AniListService.advancedSearchAnime(sort: 'TRENDING_DESC');
    print('Trending count: ${trending.length}');
  } catch (e) {
    print('Error: $e');
  }
}
