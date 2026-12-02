import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'main_layout.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: Stack(
        children: [
          // Fondo con gradiente y formas sutiles
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    MiteruColors.bg000,
                    MiteruColors.bg100, // Tonos morados muy oscuros
                    MiteruColors.bg000,
                  ],
                ),
              ),
            ),
          ),
          
          // Efecto de resplandor morado en el fondo
          Positioned(
            top: -150,
            right: -150,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: MiteruColors.brand.withValues(alpha: 0.15),
                boxShadow: [
                  BoxShadow(color: MiteruColors.brand.withValues(alpha: 0.2), blurRadius: 100, spreadRadius: 50),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -150,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: MiteruColors.brand.withValues(alpha: 0.1),
                boxShadow: [
                  BoxShadow(color: MiteruColors.brand.withValues(alpha: 0.1), blurRadius: 100, spreadRadius: 50),
                ],
              ),
            ),
          ),

          // Contenido central
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo / Título
                    Text(
                      'Miteru',
                      style: miteruDisplay(fontSize: 64),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    
                    // Eslogan
                    const Text(
                      'Tu puerta de entrada al inmenso mundo del anime.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: MiteruColors.inkMuted,
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Pequeña descripción
                    const Text(
                      'Explora el catálogo, lee sinopsis en español y navega libremente sin necesidad de registrarte. Cuando estés listo, crea una cuenta para guardar tus favoritos para siempre en la nube.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: MiteruColors.inkFaint,
                        fontSize: 16,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 64),
                    
                    // Botón CTA (Call to action) con transición suave
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          // Navegamos al layout principal, reemplazando la ruta inicial
                          Navigator.pushReplacement(
                            context,
                            PageRouteBuilder(
                              pageBuilder: (context, animation, secondaryAnimation) => const MainLayout(),
                              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                return FadeTransition(opacity: animation, child: child);
                              },
                              transitionDuration: const Duration(milliseconds: 1000),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [MiteruColors.brand, MiteruColors.brand],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(40),
                            boxShadow: [
                              BoxShadow(color: MiteruColors.brand.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 8)),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Empezar a Explorar',
                                style: TextStyle(color: MiteruColors.onBrand, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              SizedBox(width: 12),
                              Icon(Icons.arrow_forward_rounded, color: MiteruColors.onBrand),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
