import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'screens/landing_screen.dart';
import 'theme/miteru_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // App Check (web): la clave pública de reCAPTCHA v3 llega con --dart-define=RECAPTCHA_SITE_KEY=...
  const recaptchaKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');
  if (kIsWeb && recaptchaKey.isNotEmpty) {
    await FirebaseAppCheck.instance.activate(providerWeb: ReCaptchaV3Provider(recaptchaKey));
  }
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
      home: const LandingScreen(),
    );
  }
}
