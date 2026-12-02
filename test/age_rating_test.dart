import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/services/age_rating.dart';

void main() {
  test('edad mínima por clasificación', () {
    expect(minAgeFor(isAdult: true, rating: 'PG-13 - Teens 13 or older'), isNull);
    expect(minAgeFor(isAdult: false, rating: 'Rx - Hentai'), isNull);
    expect(minAgeFor(isAdult: false, rating: 'R+ - Mild Nudity'), 18);
    expect(minAgeFor(isAdult: false, rating: 'R - 17+ (violence & profanity)'), 17);
    expect(minAgeFor(isAdult: false, rating: 'PG-13 - Teens 13 or older'), 0);
    expect(minAgeFor(isAdult: false, rating: null), 0);
    expect(minAgeFor(isAdult: false, rating: null, genres: ['Action', 'Ecchi']), 18);
    expect(minAgeFor(isAdult: false, rating: 'PG-13 - Teens 13 or older', genres: ['Ecchi']), 0);
  });

  test('edad cumplida', () {
    final birth = DateTime(2008, 12, 3);
    expect(ageOn(birth, DateTime(2026, 12, 2)), 17);
    expect(ageOn(birth, DateTime(2026, 12, 3)), 18);
    expect(ageOn(DateTime(2008, 2, 29), DateTime(2026, 2, 28)), 17);
    expect(ageOn(DateTime(2008, 2, 29), DateTime(2026, 3, 1)), 18);
  });
}
