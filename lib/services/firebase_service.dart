import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'error_reporter.dart';
import 'package:google_sign_in/google_sign_in.dart';

class FirebaseService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseDatabase _db = FirebaseDatabase.instance;


  static User? get currentUser => _auth.currentUser;

  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Modo invitado: cuenta anónima de Firebase. Se crea solo cuando el invitado guarda algo
  /// (o lo pide en Perfil) para no generar una cuenta por cada visita.
  static Future<User> _ensureUser() async {
    final user = currentUser;
    if (user != null) return user;
    try {
      return (await _auth.signInAnonymously()).user!;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    }
  }

  static Future<void> signInAsGuest() => _ensureUser();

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

  /// Iniciar sesión con Google. Si hay un invitado, su cuenta se vincula a Google y conserva la lista;
  /// si esa cuenta de Google ya existía, se entra en ella y se le copia la lista del invitado.
  static Future<User?> loginWithGoogle() async {
    final guest = currentUser?.isAnonymous == true ? currentUser : null;
    try {
      if (kIsWeb) {
        // En Web usamos el Popup nativo de Firebase
        final googleProvider = GoogleAuthProvider();
        if (guest == null) return (await _auth.signInWithPopup(googleProvider)).user;
        try {
          return (await guest.linkWithPopup(googleProvider)).user;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'credential-already-in-use') rethrow;
          final existing = e.credential;
          return _moveGuestDataTo(
              () => existing != null ? _auth.signInWithCredential(existing) : _auth.signInWithPopup(googleProvider));
        }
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

        if (guest == null) return (await _auth.signInWithCredential(credential)).user;
        try {
          return (await guest.linkWithCredential(credential)).user;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'credential-already-in-use') rethrow;
          return _moveGuestDataTo(() => _auth.signInWithCredential(e.credential ?? credential));
        }
      }
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e.code));
    } catch (e, st) {
      reportError(e, st, reason: 'Inicio con Google');
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Entra en una cuenta de Google ya existente y le añade la lista del invitado sin pisar lo que ya tenía.
  // shortcut: los datos del invitado quedan huérfanos en users/{uidInvitado}; borrarlos exigiría limpieza en servidor.
  static Future<User?> _moveGuestDataTo(Future<UserCredential> Function() signIn) async {
    final (guestFavorites, guestWatched) = await libraryStream().first;
    final user = (await signIn()).user;
    if (user == null) return null;
    final existing = await getMyList();
    final updates = <String, Object>{
      for (final e in guestFavorites.entries)
        if (!existing.containsKey(e.key)) 'favorites/${e.key}': e.value,
      for (final e in guestWatched.entries)
        for (final ep in e.value) 'watched/${e.key}/$ep': true,
    };
    if (updates.isNotEmpty) await _db.ref('users/${user.uid}').update(updates);
    return user;
  }

  /// Borra todos los datos del usuario y su cuenta.
  static Future<void> deleteAccount() async {
    final user = currentUser;
    if (user == null) return;
    // Firebase solo deja borrar la cuenta con un inicio de sesión reciente (~5 min). Se comprueba antes
    // de borrar los datos para no dejar una cuenta vacía si después fallara el borrado.
    // Un invitado no puede volver a entrar, así que en su caso no se exige.
    final lastSignIn = user.metadata.lastSignInTime;
    if (!user.isAnonymous && (lastSignIn == null || DateTime.now().difference(lastSignIn) > const Duration(minutes: 5))) {
      throw Exception(_handleAuthError('requires-recent-login'));
    }
    try {
      await _db.ref('users/${user.uid}').remove();
      await user.delete();
    } on FirebaseAuthException catch (e) {
      // Invitado: sus datos ya se borraron; si Firebase no deja borrar la cuenta vacía, basta con salir.
      if (!user.isAnonymous) throw Exception(_handleAuthError(e.code));
      await _auth.signOut();
    }
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
  }

  /// Fecha de nacimiento declarada. Se guarda una sola vez: las reglas de la base de datos no dejan cambiarla.
  static Future<DateTime?> getBirthDate() async {
    final user = currentUser;
    if (user == null) return null;
    final value = (await _db.ref('users/${user.uid}/birthDate').get()).value;
    return value is String ? DateTime.tryParse(value) : null;
  }

  static Future<void> setBirthDate(DateTime date) async {
    final user = await _ensureUser();
    await _db.ref('users/${user.uid}/birthDate').set(date.toIso8601String().substring(0, 10));
  }

  static Future<void> updateDisplayName(String name) async {
    await currentUser?.updateDisplayName(name);
  }

  static String _handleAuthError(String code) {
    switch (code) {
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Inicio de sesión con Google cancelado.';
      case 'popup-blocked':
        return 'El navegador bloqueó la ventana de Google. Permite las ventanas emergentes e inténtalo de nuevo.';
      case 'network-request-failed':
        return 'No se pudo conectar con Google. Revisa tu conexión o prueba en otro navegador.';
      case 'operation-not-allowed':
        return 'Este método de inicio de sesión no está activado.';
      case 'requires-recent-login':
        return 'Por seguridad, cierra sesión, vuelve a entrar y repite la acción.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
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
    final user = await _ensureUser();
    await _db.ref('users/${user.uid}/favorites/$idMal').set(status);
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
    final user = await _ensureUser();
    await _db.ref('users/${user.uid}/watched/$idMal/$episodeNumber').set(true);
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
    final user = await _ensureUser();
    final ref = _db.ref('users/${user.uid}/watched/$idMal');
    
    // Create a map of updates
    Map<String, dynamic> updates = {};
    for (int i = 1; i <= upToEpisode; i++) {
      updates[i.toString()] = true;
    }
    
    await ref.update(updates);
  }
}
