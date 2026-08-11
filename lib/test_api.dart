import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  int malId = 40748; // Jujutsu Kaisen
  
  print('Obteniendo episodios de Jikan para MAL ID: $malId');
  final res = await http.get(Uri.parse('https://api.jikan.moe/v4/anime/$malId/episodes'));
  final data = json.decode(res.body);
  
  for (var ep in data['data'].take(5)) {
    print('Episodio ${ep['mal_id']}');
    print('Titles: EN: ${ep['title']}, JA: ${ep['title_japanese']}, Romaji: ${ep['title_romanji']}');
    print('Score: ${ep['score']}');
    print('Aired: ${ep['aired']}');
    print('Filler: ${ep['filler']}');
    print('Recap: ${ep['recap']}');
    print('---');
  }
}
