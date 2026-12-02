import 'dart:async';
import 'package:http/http.dart' as http;

/// Respuesta de una API con un código distinto de 200. Se distingue de un error de la app
/// para no enviarla a Crashlytics: una API caída o saturada no es un fallo de Miteru.
class HttpStatusException implements Exception {
  final int statusCode;
  const HttpStatusException(this.statusCode);
  @override
  String toString() => 'Error HTTP $statusCode';
}

/// Cliente HTTP compartido para AniList, Jikan y Kitsu:
/// - respeta sus límites espaciando las peticiones a cada servidor,
/// - reintenta los 429 (demasiadas peticiones) y 5xx esperando lo que pida el servidor,
/// - guarda las respuestas unos minutos para no repetir la misma petición,
/// - corta las peticiones que tardan demasiado.
// shortcut: los límites de las APIs son por IP, así que esto protege a cada usuario; si un día
// todo el tráfico sale de un servidor propio (proxy), el límite habrá que aplicarlo allí.
class ApiClient {
  /// Separación mínima entre peticiones al mismo servidor.
  /// AniList: 90/min (30/min cuando está degradado). Jikan: 3/s y 60/min. Kitsu no publica límite.
  static const _gaps = {
    'graphql.anilist.co': Duration(milliseconds: 700),
    'api.jikan.moe': Duration(milliseconds: 400),
    'kitsu.io': Duration(milliseconds: 200),
    'kitsu.app': Duration(milliseconds: 200),
  };
  static const _timeout = Duration(seconds: 12);
  static const _cacheTtl = Duration(minutes: 10);
  static const _cacheMax = 300;
  static const _maxRetries = 2;

  static http.Client client = http.Client();
  static final _nextSlot = <String, DateTime>{};
  static final _cache = <String, (DateTime, http.Response)>{};
  static final _inFlight = <String, Future<http.Response>>{};

  static Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
      _send('GET $url', url, () => client.get(url, headers: headers));

  static Future<http.Response> post(Uri url, {Map<String, String>? headers, Object? body}) =>
      _send('POST $url $body', url, () => client.post(url, headers: headers, body: body));

  static Future<http.Response> _send(String key, Uri url, Future<http.Response> Function() request) {
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.$1) < _cacheTtl) return Future.value(cached.$2);
    // Dos pantallas que piden lo mismo a la vez comparten una sola petición.
    return _inFlight[key] ??= _fetch(key, url, request).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  static Future<http.Response> _fetch(String key, Uri url, Future<http.Response> Function() request) async {
    for (var attempt = 0;; attempt++) {
      await _waitTurn(url.host);
      var res = await request().timeout(_timeout);
      final retryable = res.statusCode == 429 || res.statusCode >= 500;
      if (retryable && attempt < _maxRetries) {
        await Future.delayed(retryDelay(res.headers['retry-after'], attempt));
        continue;
      }
      res = utf8Response(res);
      if (res.statusCode == 200) {
        if (_cache.length >= _cacheMax) _cache.remove(_cache.keys.first);
        _cache[key] = (DateTime.now(), res);
      }
      return res;
    }
  }

  /// Reserva el siguiente hueco libre del servidor y espera hasta él.
  static Future<void> _waitTurn(String host) async {
    final gap = _gaps[host] ?? Duration.zero;
    final now = DateTime.now();
    final previous = _nextSlot[host];
    final slot = previous == null || previous.isBefore(now) ? now : previous;
    _nextSlot[host] = slot.add(gap);
    final wait = slot.difference(now);
    if (wait > Duration.zero) await Future.delayed(wait);
  }

  /// Espera antes de reintentar: la que indique Retry-After (máx. 30 s) o 1 s, 2 s, 4 s...
  static Duration retryDelay(String? retryAfter, int attempt) {
    final seconds = int.tryParse(retryAfter ?? '');
    if (seconds != null) return Duration(seconds: seconds.clamp(1, 30));
    return Duration(seconds: 1 << attempt);
  }

  /// Las tres APIs envían UTF-8, pero Kitsu no lo declara y `http` lo lee entonces como Latin-1
  /// ("PokÃ©mon"). Se marca la respuesta como UTF-8 para que `body` salga bien.
  static http.Response utf8Response(http.Response res) {
    final type = res.headers['content-type'] ?? 'application/json';
    if (type.toLowerCase().contains('charset')) return res;
    return http.Response.bytes(res.bodyBytes, res.statusCode,
        headers: {...res.headers, 'content-type': '$type; charset=utf-8'}, request: res.request);
  }

  static void clearCache() => _cache.clear();
}
