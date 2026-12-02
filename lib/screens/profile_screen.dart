import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authStream = FirebaseService.authStateChanges;
  bool _isLogin = true; // Toggle between Login and Register
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      
      if (email.isEmpty || password.isEmpty) {
        throw Exception('Por favor llena todos los campos.');
      }

      if (_isLogin) {
        await FirebaseService.login(email, password);
      } else {
        await FirebaseService.register(email, password);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await FirebaseService.loginWithGoogle();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: StreamBuilder<User?>(
        stream: _authStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
          }

          final user = snapshot.data;
          
          if (user != null) {
            return _buildProfile(user);
          } else {
            return _buildAuthForm();
          }
        },
      ),
    );
  }

  Widget _buildProfile(User user) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircleAvatar(
            radius: 60,
            backgroundColor: MiteruColors.brand,
            child: Icon(Icons.person, size: 60, color: MiteruColors.onBrand),
          ),
          const SizedBox(height: 24),
          Text('¡Hola, Otaku!', style: miteruDisplay(fontSize: 30)),
          const SizedBox(height: 8),
          Text(user.email ?? 'Sin correo', style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 16)),
          const SizedBox(height: 40),
          // Acción destructiva: con borde en rojo, no como botón principal.
          OutlinedButton.icon(
            onPressed: () async {
              await FirebaseService.logout();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar Sesión'),
            style: OutlinedButton.styleFrom(
              foregroundColor: MiteruColors.danger,
              side: const BorderSide(color: MiteruColors.danger),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildAuthForm() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: MiteruColors.bg100,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: MiteruColors.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isLogin ? Icons.lock_person_rounded : Icons.person_add_rounded, 
                size: 64, 
                color: MiteruColors.brand
              ),
              const SizedBox(height: 24),
              Text(
                _isLogin ? 'Bienvenido a Miteru' : 'Crea tu cuenta',
                style: miteruDisplay(fontSize: 26),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _isLogin ? 'Inicia sesión para ver tu lista' : 'Únete para guardar tus favoritos',
                style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 14),
              ),
              const SizedBox(height: 32),
              
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: MiteruColors.danger.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8)
                  ),
                  child: Text(_errorMessage!, style: const TextStyle(color: MiteruColors.danger, fontSize: 13)),
                ),
                const SizedBox(height: 16),
              ],

              TextField(
                controller: _emailController,
                style: const TextStyle(color: MiteruColors.ink),
                decoration: InputDecoration(
                  labelText: 'Correo Electrónico',
                  labelStyle: const TextStyle(color: MiteruColors.inkFaint),
                  prefixIcon: const Icon(Icons.email_outlined, color: MiteruColors.inkFaint),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                style: const TextStyle(color: MiteruColors.ink),
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  labelStyle: const TextStyle(color: MiteruColors.inkFaint),
                  prefixIcon: const Icon(Icons.lock_outline, color: MiteruColors.inkFaint),
                ),
              ),
              const SizedBox(height: 32),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: _isLoading 
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.onBrand))
                      : Text(_isLogin ? 'Ingresar' : 'Registrarme', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isLogin = !_isLogin;
                    _errorMessage = null;
                  });
                },
                child: Text(
                  _isLogin ? '¿No tienes cuenta? Regístrate' : '¿Ya tienes cuenta? Inicia sesión',
                  style: const TextStyle(color: MiteruColors.brandText, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Divider(color: MiteruColors.line, thickness: 1)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('O', style: TextStyle(color: MiteruColors.inkFaint, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(child: Divider(color: MiteruColors.line, thickness: 1)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoading ? null : _loginWithGoogle,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Continuar con Google', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
