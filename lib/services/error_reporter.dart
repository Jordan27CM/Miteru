import 'dart:async';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_client.dart';

/// Envía a Crashlytics un error que la app ya maneja (no cierra la app) para que no pase desapercibido.
/// No se envían los fallos de red ni las respuestas de error de las APIs: son esperables (sin conexión,
/// Jikan caído) y agotarían la atención sin aportar nada. Crashlytics no existe en web.
void reportError(Object error, StackTrace stack, {String? reason}) {
  if (kIsWeb || isExpectedNetworkError(error)) return;
  FirebaseCrashlytics.instance.recordError(error, stack, reason: reason);
}

@visibleForTesting
bool isExpectedNetworkError(Object error) =>
    error is TimeoutException || error is http.ClientException || error is HttpStatusException;
