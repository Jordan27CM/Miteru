import 'dart:convert';

/// Repara texto UTF-8 que alguien leyó como Latin-1 ("Pokémon" → "PokÃ©mon").
/// Solo actúa si aparecen esas secuencias típicas y la reparación da UTF-8 válido.
String fixMojibake(String text) {
  if (!RegExp('[ÃÂâ][\u0080-¿ŒœŠšŸŽžƒˆ˜–-™]').hasMatch(text)) {
    return text;
  }
  try {
    // Los bytes 0x80–0x9F llegan como caracteres de Windows-1252 (€, ‘, “...): se devuelven a su byte.
    final bytes = [for (final r in text.runes) _cp1252[r] ?? r];
    if (bytes.any((b) => b > 0xFF)) return text;
    return utf8.decode(bytes);
  } on FormatException {
    return text;
  }
}

/// Texto de sinopsis listo para mostrar: sin etiquetas HTML, con entidades decodificadas,
/// saltos de línea de <br> y sin líneas vacías de más.
String cleanText(String text) {
  final s = fixMojibake(text)
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (m) {
    final e = m[1]!;
    if (e.startsWith('#')) {
      final code = e[1] == 'x' || e[1] == 'X' ? int.tryParse(e.substring(2), radix: 16) : int.tryParse(e.substring(1));
      return code == null ? m[0]! : String.fromCharCode(code);
    }
    return _entities[e] ?? m[0]!;
  });
  return s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

const _entities = {
  'amp': '&', 'quot': '"', 'apos': "'", 'lt': '<', 'gt': '>', 'nbsp': ' ',
  'mdash': '—', 'ndash': '–', 'hellip': '…', 'rsquo': '’', 'lsquo': '‘', 'rdquo': '”', 'ldquo': '“',
};

const _cp1252 = {
  0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85, 0x2020: 0x86, 0x2021: 0x87,
  0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A, 0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91,
  0x2019: 0x92, 0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97, 0x02DC: 0x98,
  0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C, 0x017E: 0x9E, 0x0178: 0x9F,
};
