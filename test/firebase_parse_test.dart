import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/services/firebase_service.dart';

void main() {
  test('watchedFrom acepta lista con huecos y mapa', () {
    expect(FirebaseService.watchedFrom([null, true, true, null, true]), [1, 2, 4]);
    expect(FirebaseService.watchedFrom({'3': true, '7': true}), [3, 7]);
    expect(FirebaseService.watchedFrom(null), isEmpty);
  });

  test('statusesFrom convierte true antiguo en to_watch', () {
    expect(FirebaseService.statusesFrom({'21': true, '5114': 'completed'}), {21: 'to_watch', 5114: 'completed'});
    expect(FirebaseService.statusesFrom(null), isEmpty);
  });
}
