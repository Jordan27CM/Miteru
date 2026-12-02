import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/landing_screen.dart';
import 'theme/miteru_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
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
