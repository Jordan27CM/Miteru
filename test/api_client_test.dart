import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:web_anime/services/anilist_service.dart';
import 'package:web_anime/services/api_client.dart';
import 'package:web_anime/services/error_reporter.dart';

void main() {
  setUp(ApiClient.clearCache);

  test('lista de más de 50 animes se pide en tandas de 50', () async {
    final pages = <int>[];
    ApiClient.client = MockClient((req) async {
      final ids = (json.decode(req.body)['variables']['ids'] as List).cast<int>();
      pages.add(ids.length);
      final media = [for (final id in ids) {'idMal': id, 'title': {'romaji': 'A$id'}, 'coverImage': {'large': '', 'color': null}}];
      return http.Response(json.encode({'data': {'Page': {'media': media}}}), 200);
    });
    final animes = await AniListService.getAnimesByIds(List.generate(120, (i) => i + 1));
    expect(pages, [50, 50, 20]);
    expect(animes.map((a) => a.idMal), List.generate(120, (i) => i + 1));
  });

  test('reintenta un 429 y guarda la respuesta en caché', () async {
    var calls = 0;
    ApiClient.client = MockClient((req) async {
      calls++;
      return calls == 1 ? http.Response('', 429, headers: {'retry-after': '1'}) : http.Response('ok', 200);
    });
    final url = Uri.parse('https://example.com/a');
    expect((await ApiClient.get(url)).body, 'ok');
    expect((await ApiClient.get(url)).body, 'ok');
    expect(calls, 2); // la segunda vez sale de la caché
  });

  test('lee como UTF-8 las respuestas que no declaran codificación (Kitsu)', () {
    final raw = http.Response.bytes(utf8.encode('{"t":"Pokémon 進撃"}'), 200,
        headers: {'content-type': 'application/vnd.api+json'});
    expect(raw.body, isNot(contains('Pokémon'))); // así llegaba antes
    expect(ApiClient.utf8Response(raw).body, '{"t":"Pokémon 進撃"}');
  });

  test('espera entre reintentos', () {
    expect(ApiClient.retryDelay('5', 0), const Duration(seconds: 5));
    expect(ApiClient.retryDelay('999', 0), const Duration(seconds: 30));
    expect(ApiClient.retryDelay(null, 2), const Duration(seconds: 4));
  });

  test('los fallos de red no se envían a Crashlytics', () {
    expect(isExpectedNetworkError(TimeoutException('x')), isTrue);
    expect(isExpectedNetworkError(http.ClientException('x')), isTrue);
    expect(isExpectedNetworkError(const HttpStatusException(503)), isTrue);
    expect(isExpectedNetworkError(TypeError()), isFalse);
  });

  test('si falla una página de Kitsu no se saltan sus episodios', () async {
    ApiClient.client = MockClient((req) async {
      final offset = int.parse(req.url.queryParameters['page[offset]']!);
      if (offset == 40) return http.Response('', 404);
      return http.Response(json.encode({'data': [for (var i = 1; i <= 20; i++) {'attributes': {'number': offset + i}}]}), 200);
    });
    // Falla la primera página (41-60): no debe devolver la segunda (61-80) como si fuera la siguiente.
    expect(await AniListService.fetchKitsuEpisodesBatch('1', 40), isEmpty);
    // Falla la segunda: devuelve solo la primera, y el modal avanza 20, no 40.
    expect((await AniListService.fetchKitsuEpisodesBatch('1', 20)).map((e) => e['number']), List.generate(20, (i) => i + 21));
  });
}
