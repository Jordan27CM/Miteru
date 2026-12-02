import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/services/text_clean.dart';

String garble(String s) => latin1.decode(utf8.encode(s));

void main() {
  test('repara texto UTF-8 leído como Latin-1', () {
    expect(fixMojibake(garble('Pokémon: ¡Atrápalos!')), 'Pokémon: ¡Atrápalos!');
    expect(fixMojibake('PokÃ©mon'), 'Pokémon');
    expect(fixMojibake('Itâ€™s'), 'It’s'); // comilla tipográfica pasada por Windows-1252
  });

  test('no toca texto correcto', () {
    for (final ok in ['Pokémon', 'Ãngel? no', 'Shingeki no Kyojin', '進撃の巨人']) {
      expect(fixMojibake(ok), ok);
    }
  });

  test('limpia HTML y entidades de la sinopsis', () {
    expect(cleanText('Hola<br><br><br>mundo &amp; <i>amigos</i> &quot;ok&quot; &#39;x&#39; &#x2014;'),
        'Hola\n\nmundo & amigos "ok" \'x\' —');
    expect(cleanText('&unknown; se queda'), '&unknown; se queda');
  });
}
