/// Clasificación por edad. MyAnimeList (vía Jikan) da: G, PG, PG-13, "R - 17+", "R+ - Mild Nudity" y "Rx - Hentai".
library;

/// Edad mínima para ver un anime: 0 = todo público; null = no se muestra a nadie (contenido sexual explícito).
/// Sin clasificación (Jikan caído) se usa el género Ecchi de AniList para no dejar pasar ese contenido.
int? minAgeFor({required bool isAdult, String? rating, List<String>? genres}) {
  final r = rating ?? '';
  if (isAdult || r.startsWith('Rx')) return null;
  if (rating == null && (genres?.contains('Ecchi') ?? false)) return 18;
  if (r.startsWith('R+')) return 18;
  if (r.startsWith('R ')) return 17;
  return 0;
}

/// Edad cumplida en [today].
int ageOn(DateTime birth, DateTime today) {
  final hadBirthday = today.month > birth.month || (today.month == birth.month && today.day >= birth.day);
  return today.year - birth.year - (hadBirthday ? 0 : 1);
}

/// Texto de la ficha técnica.
String? ratingLabel({required bool isAdult, String? rating}) {
  final r = rating ?? '';
  if (isAdult || r.startsWith('Rx')) return '18+ Adulto';
  if (r.startsWith('R+')) return '18+ (desnudos parciales)';
  if (r.startsWith('R ')) return '17+ (violencia y lenguaje)';
  if (r.startsWith('PG-13')) return '13+';
  if (r.startsWith('PG')) return 'Infantil';
  if (r.startsWith('G')) return 'Todo público';
  return null;
}
