import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import '../services/firebase_service.dart';
import '../widgets/episode_tracker_dialog.dart';
import '../widgets/miteru_ui.dart';

class ProfileScreen extends StatefulWidget {
  /// Abre Mi Lista con el filtro de estado dado ('watching', 'completed', 'to_watch').
  final ValueChanged<String>? onOpenList;
  const ProfileScreen({super.key, this.onOpenList});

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
  String? _infoMessage;

  // Biblioteca en vivo (por usuario) y detalles de sus animes (solo se piden si cambian los ids).
  Stream<(Map<int, String>, Map<int, List<int>>)>? _libraryStream;
  String? _libraryUid;
  Future<List<Anime>>? _animesFuture;
  String? _animesKey;

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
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
      _infoMessage = null;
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

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _errorMessage = 'Escribe tu correo arriba y vuelve a tocar "¿Olvidaste tu contraseña?".';
        _infoMessage = null;
      });
      return;
    }
    try {
      await FirebaseService.sendPasswordReset(email);
      setState(() {
        _errorMessage = null;
        _infoMessage = 'Si $email tiene cuenta, te enviamos un enlace para cambiar la contraseña.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _infoMessage = null;
      });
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
            if (_libraryUid != user.uid) {
              _libraryUid = user.uid;
              _libraryStream = FirebaseService.libraryStream();
              _animesFuture = null;
              _animesKey = null;
            }
            // currentUser refleja el nombre recién editado; el evento de auth no se repite al editarlo.
            return _buildProfile(FirebaseService.currentUser ?? user);
          } else {
            return _buildAuthForm();
          }
        },
      ),
    );
  }

  // ---------------------------------------------------------------- Con sesión

  String _nameOf(User user) {
    final name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return (user.email ?? 'Otaku').split('@').first;
  }

  Widget _buildProfile(User user) {
    final wide = MediaQuery.sizeOf(context).width >= kBpDesktop;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 24, bottom: 48),
      child: ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(user),
            if (!user.emailVerified && user.providerData.any((p) => p.providerId == 'password')) _buildVerifyBanner(),
            const SizedBox(height: 32),
            StreamBuilder<(Map<int, String>, Map<int, List<int>>)>(
              stream: _libraryStream,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)),
                  );
                }
                final (statuses, watched) = snapshot.data!;
                final ids = statuses.keys.toList()..sort();
                final key = ids.join(',');
                if (_animesKey != key) {
                  _animesKey = key;
                  // shortcut: getAnimesByIds trae como mucho 50 animes, igual que Mi Lista; paginar si las listas crecen.
                  _animesFuture = AniListService.getAnimesByIds(ids);
                }
                return FutureBuilder<List<Anime>>(
                  future: _animesFuture,
                  builder: (context, animesSnap) => _buildLibrary(statuses, watched, animesSnap.data, wide),
                );
              },
            ),
            const SizedBox(height: 32),
            if (!wide) _buildAccount(user),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(User user) {
    final name = _nameOf(user);
    return Row(
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: MiteruColors.brand,
          foregroundImage: user.photoURL != null ? NetworkImage(user.photoURL!) : null,
          child: Text(name.characters.first.toUpperCase(), style: miteruDisplay(fontSize: 32, color: MiteruColors.onBrand)),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: miteruDisplay(fontSize: 30), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(user.email ?? 'Sin correo', style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLibrary(Map<int, String> statuses, Map<int, List<int>> watched, List<Anime>? animes, bool wide) {
    int count(String s) => statuses.values.where((v) => v == s).length;
    final totalEpisodes = watched.values.fold<int>(0, (sum, eps) => sum + eps.length);
    final byId = {for (final a in animes ?? <Anime>[]) a.idMal: a};
    final minutes = watched.entries.fold<int>(0, (sum, e) => sum + e.value.length * (byId[e.key]?.duration ?? 0));

    final watching = [for (final id in statuses.keys) if (statuses[id] == 'watching' && byId[id] != null) byId[id]!];

    // Géneros de lo que ves o completaste; si aún no hay, de toda la lista.
    final seen = byId.values.where((a) => statuses[a.idMal] == 'watching' || statuses[a.idMal] == 'completed');
    final genreCounts = <String, int>{};
    for (final a in seen.isEmpty ? byId.values : seen) {
      for (final g in a.genres ?? const <String>[]) {
        genreCounts[g] = (genreCounts[g] ?? 0) + 1;
      }
    }
    final topGenres = genreCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final stats = [
      _stat('Viendo', '${count('watching')}', Icons.play_circle_outline_rounded, onTap: () => widget.onOpenList?.call('watching')),
      _stat('Completados', '${count('completed')}', Icons.check_circle_outline_rounded, onTap: () => widget.onOpenList?.call('completed')),
      _stat('Por ver', '${count('to_watch')}', Icons.bookmark_outline_rounded, onTap: () => widget.onOpenList?.call('to_watch')),
      _stat('Episodios vistos', '$totalEpisodes', Icons.movie_outlined),
      if (minutes > 0) _stat('Horas vistas', '≈ ${(minutes / 60).round()}', Icons.schedule_rounded),
    ];

    if (statuses.isEmpty) {
      return _card(
        child: const Row(
          children: [
            Icon(Icons.inbox_rounded, color: MiteruColors.inkFaint, size: 32),
            SizedBox(width: 16),
            Expanded(
              child: Text(
                'Aún no tienes animes en tu lista. Explora en Inicio o Buscar y añádelos para ver aquí tu resumen.',
                style: TextStyle(color: MiteruColors.inkMuted, fontSize: 14, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    final genres = _buildGenres(topGenres.take(5).toList(), loading: animes == null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Tu resumen'),
        const SizedBox(height: 12),
        // Ancho: una fila. Estrecho: estados (3) arriba y episodios/horas abajo, sin huecos.
        LayoutBuilder(builder: (context, c) {
          final rows = c.maxWidth >= 900 ? [stats] : [stats.sublist(0, 3), stats.sublist(3)];
          return Column(
            children: [
              for (final row in rows)
                Padding(
                  padding: EdgeInsets.only(bottom: row == rows.last ? 0 : 12),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final s in row) ...[Expanded(child: s), if (s != row.last) const SizedBox(width: 12)],
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
        if (watching.isNotEmpty || animes == null) ...[
          const SizedBox(height: 32),
          const SectionHeader('Continuar viendo'),
          const SizedBox(height: 12),
          if (animes == null)
            const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)))
          else
            SizedBox(
              height: kCarouselHeight + 12, // + barra de progreso
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: watching.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, i) => _continueCard(watching[i], watched[watching[i].idMal]?.length ?? 0),
              ),
            ),
        ],
        const SizedBox(height: 32),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: genres),
              const SizedBox(width: 32),
              SizedBox(width: 400, child: _buildAccount(FirebaseService.currentUser!)),
            ],
          )
        else
          genres,
      ],
    );
  }

  // Material (no Container con color) para que los ListTile de Cuenta muestren su efecto al tocar.
  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(20)}) => SizedBox(
        width: double.infinity,
        child: Material(
          color: MiteruColors.bg100,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: MiteruColors.line)),
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: padding, child: child),
        ),
      );

  Widget _stat(String label, String value, IconData icon, {VoidCallback? onTap}) {
    final compact = MediaQuery.sizeOf(context).width < kBpTablet;
    return Material(
      color: MiteruColors.bg100,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: MiteruColors.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: MiteruColors.brandText),
                  const Spacer(),
                  if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 18, color: MiteruColors.inkFaint),
                ],
              ),
              SizedBox(height: compact ? 6 : 12),
              Text(value, style: miteruDisplay(fontSize: compact ? 22 : 28)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _continueCard(Anime anime, int seen) {
    final total = anime.episodes;
    return SizedBox(
      width: kCarouselCardWidth,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => EpisodeTrackerDialog.show(context, anime),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  anime.coverImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: MiteruColors.bg200),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              anime.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: MiteruColors.ink, fontSize: 14, height: 19 / 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            if (total != null && total > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (seen / total).clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: MiteruColors.bg200,
                  color: MiteruColors.brand,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              total != null ? '$seen de $total episodios' : '$seen episodios vistos',
              style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenres(List<MapEntry<String, int>> top, {required bool loading}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Tus géneros favoritos'),
        const SizedBox(height: 12),
        if (loading)
          const Text('Cargando…', style: TextStyle(color: MiteruColors.inkFaint))
        else if (top.isEmpty)
          const Text('Sin datos de géneros todavía.', style: TextStyle(color: MiteruColors.inkFaint))
        else
          _card(
            child: Column(
              children: [
                for (final g in top) ...[
                  Row(
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(g.key, style: const TextStyle(color: MiteruColors.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: g.value / top.first.value,
                            minHeight: 8,
                            backgroundColor: MiteruColors.bg200,
                            color: MiteruColors.brandText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${g.value}',
                          textAlign: TextAlign.end,
                          style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  if (g != top.last) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAccount(User user) {
    final hasPassword = user.providerData.any((p) => p.providerId == 'password');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Cuenta'),
        const SizedBox(height: 12),
        _card(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.badge_outlined, color: MiteruColors.inkMuted),
                title: const Text('Nombre visible', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.w600)),
                subtitle: Text(_nameOf(user), style: const TextStyle(color: MiteruColors.inkFaint)),
                trailing: const Icon(Icons.edit_outlined, size: 20, color: MiteruColors.inkFaint),
                onTap: () => _editName(user),
              ),
              if (hasPassword && user.email != null)
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded, color: MiteruColors.inkMuted),
                  title: const Text('Cambiar contraseña', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Te enviamos un enlace por correo', style: TextStyle(color: MiteruColors.inkFaint)),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await FirebaseService.sendPasswordReset(user.email!);
                      messenger.showSnackBar(SnackBar(content: Text('Enlace enviado a ${user.email}')));
                    } catch (e) {
                      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
                    }
                  },
                ),
              const Divider(color: MiteruColors.line, height: 16),
              // Acción destructiva: en rojo y separada del resto.
              ListTile(
                leading: const Icon(Icons.logout, color: MiteruColors.danger),
                title: const Text('Cerrar Sesión', style: TextStyle(color: MiteruColors.danger, fontWeight: FontWeight.w700)),
                onTap: () async {
                  await FirebaseService.logout();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined, color: MiteruColors.danger),
                title: const Text('Eliminar cuenta', style: TextStyle(color: MiteruColors.danger, fontWeight: FontWeight.w600)),
                subtitle: const Text('Borra tu cuenta, tu lista y tu progreso', style: TextStyle(color: MiteruColors.inkFaint)),
                onTap: _confirmDeleteAccount,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: MiteruColors.bg100,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: MiteruColors.line)),
        title: const Text('¿Eliminar tu cuenta?', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.w700)),
        content: const Text(
          'Se borrarán tu cuenta, tu lista y todo tu progreso de episodios. No se puede deshacer.',
          style: TextStyle(color: MiteruColors.inkMuted, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: MiteruColors.danger, foregroundColor: MiteruColors.onBrand),
            child: const Text('Eliminar para siempre'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseService.deleteAccount();
      messenger.showSnackBar(const SnackBar(content: Text('Tu cuenta se eliminó.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
    }
  }

  /// Aviso para cuentas de correo sin verificar: no bloquea, solo recuerda y permite reenviar.
  Widget _buildVerifyBanner() {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _card(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.mark_email_unread_outlined, color: MiteruColors.score),
            const Text('Verifica tu correo con el enlace que te enviamos.',
                style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.w600)),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await FirebaseService.sendEmailVerification();
                  messenger.showSnackBar(const SnackBar(content: Text('Te reenviamos el correo de verificación.')));
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
                }
              },
              child: const Text('Reenviar'),
            ),
            TextButton(
              onPressed: () async {
                await FirebaseService.reloadEmailVerified();
                if (mounted) setState(() {});
              },
              child: const Text('Ya lo verifiqué'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editName(User user) async {
    final controller = TextEditingController(text: user.displayName ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: MiteruColors.bg100,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: MiteruColors.line)),
        title: const Text('Nombre visible', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          style: const TextStyle(color: MiteruColors.ink),
          decoration: const InputDecoration(hintText: 'Tu nombre'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Guardar')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    await FirebaseService.updateDisplayName(name.trim());
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------- Sin sesión

  Widget _buildAuthForm() {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: _buildFormCard());
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: ContentWidth(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: _buildPitch(large: true)),
                    const SizedBox(width: 64),
                    form,
                  ],
                )
              : Column(
                  children: [
                    _buildPitch(large: false),
                    const SizedBox(height: 28),
                    Center(child: form),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildPitch({required bool large}) {
    const benefits = [
      (Icons.bookmark_rounded, 'Tu lista, siempre contigo', 'Guarda lo que ves, lo que terminaste y lo que tienes pendiente.'),
      (Icons.check_circle_rounded, 'Sigue tu progreso', 'Marca episodios vistos y retoma donde lo dejaste.'),
      (Icons.auto_awesome_rounded, 'Descubre con Match', 'Recomendaciones según lo que te gusta.'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tu anime,\nen un solo lugar.', style: miteruDisplay(fontSize: large ? 44 : 30)),
        const SizedBox(height: 12),
        const Text(
          'Crea una cuenta gratis o inicia sesión para guardar tu lista.',
          style: TextStyle(color: MiteruColors.inkMuted, fontSize: 15, height: 1.4),
        ),
        SizedBox(height: large ? 32 : 20),
        for (final b in benefits)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(color: MiteruColors.brandSoft, shape: BoxShape.circle),
                  child: Icon(b.$1, size: 18, color: MiteruColors.brandText),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.$2, style: const TextStyle(color: MiteruColors.ink, fontSize: 15, fontWeight: FontWeight.w700)),
                      if (large) ...[
                        const SizedBox(height: 2),
                        Text(b.$3, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14, height: 1.4)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _modeTab(String label, bool login) {
    final selected = _isLogin == login;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? MiteruColors.bg100 : Colors.transparent,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => setState(() {
              _isLogin = login;
              _errorMessage = null;
              _infoMessage = null;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? MiteruColors.ink : MiteruColors.inkMuted,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(String text, Color color) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: color, fontSize: 13)),
      );

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: MiteruColors.bg100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MiteruColors.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: MiteruColors.bg200, borderRadius: BorderRadius.circular(999)),
            child: Row(children: [_modeTab('Ingresar', true), _modeTab('Crear cuenta', false)]),
          ),
          const SizedBox(height: 24),
          Text(
            _isLogin ? 'Bienvenido a Miteru' : 'Crea tu cuenta',
            style: miteruDisplay(fontSize: 24),
          ),
          const SizedBox(height: 4),
          Text(
            _isLogin ? 'Inicia sesión para ver tu lista' : 'Únete para guardar tus favoritos',
            style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 14),
          ),
          const SizedBox(height: 24),

          if (_errorMessage != null) _message(_errorMessage!, MiteruColors.danger),
          if (_infoMessage != null) _message(_infoMessage!, MiteruColors.success),

          TextField(
            controller: _emailController,
            style: const TextStyle(color: MiteruColors.ink),
            decoration: const InputDecoration(
              labelText: 'Correo Electrónico',
              labelStyle: TextStyle(color: MiteruColors.inkFaint),
              prefixIcon: Icon(Icons.email_outlined, color: MiteruColors.inkFaint),
            ),
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordController,
            style: const TextStyle(color: MiteruColors.ink),
            obscureText: true,
            onSubmitted: (_) => _isLoading ? null : _submit(),
            decoration: const InputDecoration(
              labelText: 'Contraseña',
              labelStyle: TextStyle(color: MiteruColors.inkFaint),
              prefixIcon: Icon(Icons.lock_outline, color: MiteruColors.inkFaint),
            ),
          ),
          if (_isLogin)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _resetPassword,
                child: const Text('¿Olvidaste tu contraseña?', style: TextStyle(color: MiteruColors.brandText, fontWeight: FontWeight.w600)),
              ),
            )
          else
            const SizedBox(height: 16),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _isLoading ? null : _submit,
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: _isLoading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.onBrand))
                : Text(_isLogin ? 'Ingresar' : 'Registrarme', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 20),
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
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _isLoading ? null : _loginWithGoogle,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Continuar con Google', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
          ),
        ],
      ),
    );
  }
}
