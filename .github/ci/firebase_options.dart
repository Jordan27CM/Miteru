// Copia con valores ficticios para la integración continua: el archivo real está fuera de git.
// Basta para analizar, ejecutar los tests y compilar; la app compilada con esto no conecta con Firebase.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return defaultTargetPlatform == TargetPlatform.iOS ? ios : android;
  }

  static const _common = (sender: '000000000000', project: 'miteru-ci', db: 'https://miteru-ci.firebaseio.com');

  static final FirebaseOptions web = FirebaseOptions(
      apiKey: 'ci', appId: '1:0:web:0', messagingSenderId: _common.sender, projectId: _common.project, databaseURL: _common.db);
  static final FirebaseOptions android = FirebaseOptions(
      apiKey: 'ci', appId: '1:0:android:0', messagingSenderId: _common.sender, projectId: _common.project, databaseURL: _common.db);
  static final FirebaseOptions ios = FirebaseOptions(
      apiKey: 'ci', appId: '1:0:ios:0', messagingSenderId: _common.sender, projectId: _common.project, databaseURL: _common.db,
      iosBundleId: 'com.lifesyncapps.miteru');
}
