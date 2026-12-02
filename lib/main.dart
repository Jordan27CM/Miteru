import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart' hide FirebaseService;
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'services/firebase_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'firebase_options.dart';
import 'screens/landing_screen.dart';
import 'theme/miteru_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Crashlytics (solo Android/iOS; no existe en web). En desarrollo no envía nada.
  if (!kIsWeb) {
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
    // Solo el identificador anónimo de Firebase: nunca correo ni nombre.
    FirebaseService.authStateChanges.listen((user) => crashlytics.setUserIdentifier(user?.uid ?? ''));
  }

  // App Check (web): la clave pública de reCAPTCHA v3 llega con --dart-define=RECAPTCHA_SITE_KEY=...
  const recaptchaKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');
  if (kIsWeb && recaptchaKey.isNotEmpty) {
    await FirebaseAppCheck.instance.activate(providerWeb: ReCaptchaV3Provider(recaptchaKey));
  }
  // Las fuentes van incluidas en la app; su licencia OFL aparece en Perfil › Licencias.
  LicenseRegistry.addLicense(() async* {
    for (final (font, file) in const [('Manrope', 'OFL-Manrope.txt'), ('Shippori Mincho B1', 'OFL-ShipporiMinchoB1.txt')]) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
  runApp(const MiteruApp());
}

class MiteruApp extends StatelessWidget {
  const MiteruApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Miteru',
      debugShowCheckedModeBanner: false,
      theme: miteruTheme(),
      // Textos de Flutter (calendario, licencias, botones de diálogo) en español.
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const LandingScreen(),
    );
  }
}
