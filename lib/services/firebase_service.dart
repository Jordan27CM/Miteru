import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class FirebaseService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseDatabase _db = FirebaseDatabase.instance;


  static User? get currentUser => _auth.currentUser;

  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  static Future<User?> login(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
      return credential.user;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
  }

  static Future<User?> register(String email, String password) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      await credential.user?.sendEmailVerification();
      return credential.user;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
  }

  // Cerrar Sesión
  static Future<void> logout() async {
    await _auth.signOut();
    // Cerramos sesión también en Google para que no recuerde la cuenta obligatoriamente
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (e) {
      // Ignorar errores al cerrar sesión en Google si no estaba usando Google
    }
  }

  // Iniciar Sesión con Google
  static Future<User?> loginWithGoogle() async {
    try {
      if (kIsWeb) {
        // En Web usamos el Popup nativo de Firebase
        final googleProvider = GoogleAuthProvider();
        final credential = await _auth.signInWithPopup(googleProvider);
        return credential.user;
      } else {
        // En móviles usamos el SDK nativo de Google
        final GoogleSignIn googleSignIn = GoogleSignIn();
        final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
        
        if (googleUser == null) {
          throw Exception('Inicio de sesión con Google cancelado.');
        }

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final userCredential = await _auth.signInWithCredential(credential);
        return userCredential.user;
      }
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  // Firebase no dice si el correo existe (protección contra enumeración), así que la UI muestra un mensaje genérico.
  static Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
  }

  static Future<void> sendEmailVerification() async {
    try {
      await currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
  }

  /// Recarga el usuario (p. ej. tras verificar el correo en otra pestaña) y devuelve si ya está verificado.
  static Future<bool> reloadEmailVerified() async {
    await currentUser?.reload();
    return currentUser?.emailVerified ?? false;
  }

  /// Borra todos los datos del usuario y su cuenta.
  static Future<void> deleteAccount() async {
    final user = currentUser;
    if (user == null) return;
    // Firebase solo deja borrar la cuenta con un inicio de sesión reciente (~5 min). Se comprueba antes
    // de borrar los datos para no dejar una cuenta vacía si después fallara el borrado.
    final lastSignIn = user.metadata.lastSignInTime;
    if (lastSignIn == null || DateTime.now().difference(lastSignIn) > const Duration(minutes: 5)) {
      throw Exception(_handleAuthError('requires-recent-login'));
    }
    try {
      await _db.ref('users/${user.uid}').remove();
      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
  }

  static Future<void> updateDisplayName(String name) async {
    await currentUser?.updateDisplayName(name);
  }

  static String _handleAuthError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No existe un usuario con este correo.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Credenciales incorrectas. Verifica tu correo y contraseña.';
      case 'email-already-in-use':
        return 'Este correo ya está registrado en otra cuenta.';
      case 'invalid-email':
        return 'El formato del correo es inválido.';
      case 'requires-recent-login':
        return 'Por seguridad, cierra sesión, vuelve a entrar y repite la acción.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
      case 'weak-password':
        return 'La contraseña es demasiado débil (mínimo 6 caracteres).';
      default:
        return 'Ocurrió un error inesperado ($code). Inténtalo de nuevo.';
    }
  }


  static DatabaseReference? _userFavoritesRef() {
    final user = currentUser;
    if (user == null) return null;
    return _db.ref('users/${user.uid}/favorites');
  }

  static Future<void> addFavorite(int idMal, {String status = 'to_watch'}) async {
    final ref = _userFavoritesRef();
    if (ref == null) throw Exception('Debes iniciar sesión para guardar animes.');
    await ref.child(idMal.toString()).set(status);
  }

  static Future<void> removeFavorite(int idMal) async {
    final ref = _userFavoritesRef();
    if (ref == null) throw Exception('Debes iniciar sesión para quitar animes.');
    await ref.child(idMal.toString()).remove();
  }

  static Stream<String?> favoriteStatusStream(int idMal) {
    final ref = _userFavoritesRef();
    if (ref == null) return Stream.value(null);
    
    return ref.child(idMal.toString()).onValue.map((event) {
      if (event.snapshot.value == null) return null;
      if (event.snapshot.value == true) return 'to_watch';
      return event.snapshot.value.toString();
    });
  }

  static Stream<bool> isFavoriteStream(int idMal) {
    final ref = _userFavoritesRef();
    if (ref == null) return Stream.value(false);
    
    return ref.child(idMal.toString()).onValue.map((event) {
      return event.snapshot.value != null;
    });
  }

  static Future<List<int>> getFavoriteIds() async {
    final ref = _userFavoritesRef();
    if (ref == null) return [];
    
    final snapshot = await ref.get();
    if (snapshot.exists) {
      final data = snapshot.value as Map<dynamic, dynamic>;
      return data.keys.map((k) => int.parse(k.toString())).toList();
    }
    return [];
  }

  static Future<Map<int, String>> getMyList() async {
    final ref = _userFavoritesRef();
    if (ref == null) return {};
    
    final snapshot = await ref.get();
    if (snapshot.exists) {
      return statusesFrom(snapshot.value);
    }
    return {};
  }

  @visibleForTesting
  static Map<int, String> statusesFrom(Object? value) {
    if (value is! Map) return {};
    return {for (final e in value.entries) int.parse(e.key.toString()): e.value is String ? e.value as String : 'to_watch'};
  }

  /// Episodios vistos: la base de datos los devuelve como lista (claves numéricas seguidas) o como mapa.
  @visibleForTesting
  static List<int> watchedFrom(Object? val) {
    if (val is List) return [for (int i = 0; i < val.length; i++) if (val[i] != null) i];
    if (val is Map) return val.keys.map((k) => int.parse(k.toString())).toList();
    return [];
  }

  /// Lista y episodios vistos del usuario en vivo: (estado por anime, episodios vistos por anime).
  static Stream<(Map<int, String>, Map<int, List<int>>)> libraryStream() {
    final user = currentUser;
    if (user == null) return Stream.value((<int, String>{}, <int, List<int>>{}));
    return _db.ref('users/${user.uid}').onValue.map((event) {
      final data = event.snapshot.value;
      if (data is! Map) return (<int, String>{}, <int, List<int>>{});
      final watched = data['watched'];
      final entries = watched is Map
          ? watched.entries.map((e) => MapEntry(int.parse(e.key.toString()), watchedFrom(e.value)))
          : watched is List
              ? [for (int i = 0; i < watched.length; i++) if (watched[i] != null) MapEntry(i, watchedFrom(watched[i]))]
              : <MapEntry<int, List<int>>>[];
      return (statusesFrom(data['favorites']), Map.fromEntries(entries));
    });
  }

  // --- SEGUIMIENTO DE EPISODIOS ---
  static DatabaseReference? _userWatchedRef(int idMal) {
    final user = currentUser;
    if (user == null) return null;
    return _db.ref('users/${user.uid}/watched/$idMal');
  }

  static Future<void> addWatchedEpisode(int idMal, int episodeNumber) async {
    final ref = _userWatchedRef(idMal);
    if (ref == null) throw Exception('Debes iniciar sesión para guardar tu progreso.');
    await ref.child(episodeNumber.toString()).set(true);
  }

  static Future<void> removeWatchedEpisode(int idMal, int episodeNumber) async {
    final ref = _userWatchedRef(idMal);
    if (ref == null) throw Exception('Debes iniciar sesión para borrar tu progreso.');
    await ref.child(episodeNumber.toString()).remove();
  }

  static Future<List<int>> getWatchedEpisodes(int idMal) async {
    final ref = _userWatchedRef(idMal);
    if (ref == null) return [];
    
    final snapshot = await ref.get();
    if (snapshot.exists) {
      return watchedFrom(snapshot.value);
    }
    return [];
  }

  static Stream<List<int>> getWatchedEpisodesStream(int idMal) {
    final ref = _userWatchedRef(idMal);
    if (ref == null) return Stream.value([]);
    
    return ref.onValue.map((event) => watchedFrom(event.snapshot.value));
  }

  static Future<void> markEpisodesUpTo(int idMal, int upToEpisode) async {
    final ref = _userWatchedRef(idMal);
    if (ref == null) throw Exception('Debes iniciar sesión para guardar tu progreso.');
    
    // Create a map of updates
    Map<String, dynamic> updates = {};
    for (int i = 1; i <= upToEpisode; i++) {
      updates[i.toString()] = true;
    }
    
    await ref.update(updates);
  }
}
