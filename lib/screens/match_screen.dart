import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import 'details_screen.dart';
import '../widgets/miteru_ui.dart';

class MatchPreferences {
  List<String> likedGenres = [];
  List<String> dislikedGenres = [];
  bool onlyShort = false;
  bool onlyModern = false;
  bool highQuality = false;
}

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> with SingleTickerProviderStateMixin {
  int _step = 0;
  
  final MatchPreferences _p1 = MatchPreferences();
  final MatchPreferences _p2 = MatchPreferences();
  
  List<Anime> _results = [];
  bool _isLoading = false;
  
  final List<Map<String, dynamic>> _genreData = [
    {'name': 'Action', 'icon': Icons.flash_on_rounded, 'color': Color(0xFFEF4444)},
    {'name': 'Adventure', 'icon': Icons.explore_rounded, 'color': Color(0xFF22C55E)},
    {'name': 'Comedy', 'icon': Icons.sentiment_very_satisfied_rounded, 'color': Color(0xFFFBBF24)},
    {'name': 'Drama', 'icon': Icons.theater_comedy_rounded, 'color': Color(0xFF8B5CF6)},
    {'name': 'Fantasy', 'icon': Icons.auto_awesome_rounded, 'color': Color(0xFFA855F7)},
    {'name': 'Horror', 'icon': Icons.visibility_rounded, 'color': Color(0xFF6B7280)},
    {'name': 'Mecha', 'icon': Icons.precision_manufacturing_rounded, 'color': Color(0xFF6366F1)},
    {'name': 'Mystery', 'icon': Icons.search_rounded, 'color': Color(0xFF14B8A6)},
    {'name': 'Psychological', 'icon': Icons.psychology_rounded, 'color': Color(0xFFEC4899)},
    {'name': 'Romance', 'icon': Icons.favorite_rounded, 'color': Color(0xFFF43F5E)},
    {'name': 'Sci-Fi', 'icon': Icons.rocket_launch_rounded, 'color': Color(0xFF3B82F6)},
    {'name': 'Slice of Life', 'icon': Icons.coffee_rounded, 'color': Color(0xFFF97316)},
    {'name': 'Sports', 'icon': Icons.sports_soccer_rounded, 'color': Color(0xFF10B981)},
    {'name': 'Supernatural', 'icon': Icons.whatshot_rounded, 'color': Color(0xFFD946EF)},
    {'name': 'Thriller', 'icon': Icons.warning_amber_rounded, 'color': Color(0xFFDC2626)},
  ];

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _nextStep() {
    setState(() => _step++);
    _animController.reset();
    _animController.forward();
    if (_step == 3) _calculateMatch();
  }

  Future<void> _calculateMatch() async {
    setState(() => _isLoading = true);
    
    final Set<String> p1Liked = _p1.likedGenres.toSet();
    final Set<String> p2Liked = _p2.likedGenres.toSet();
    final Set<String> p1Disliked = _p1.dislikedGenres.toSet();
    final Set<String> p2Disliked = _p2.dislikedGenres.toSet();

    final Set<String> vetoList = {...p1Disliked, ...p2Disliked};
    final Set<String> tier1 = p1Liked.intersection(p2Liked).difference(vetoList);
    final Set<String> tier2 = p1Liked.union(p2Liked).difference(tier1).difference(vetoList);

    bool wantsShort = _p1.onlyShort || _p2.onlyShort;
    bool wantsModern = _p1.onlyModern || _p2.onlyModern;
    bool wantsQuality = _p1.highQuality || _p2.highQuality;

    try {
      final matches = await AniListService.matchAnime(
        genreIn: [...tier1, ...tier2],
        genreNotIn: vetoList.toList(),
        episodesLesser: wantsShort ? 26 : null,
        startDateGreater: wantsModern ? 20150000 : null,
        averageScoreGreater: wantsQuality ? 75 : null,
      );
      
      List<Anime> scoredMatches = List.from(matches);
      Map<int, int> scores = {};
      
      for (var anime in scoredMatches) {
        int score = 0;
        if (anime.genres != null) {
          for (var genre in anime.genres!) {
            if (tier1.contains(genre)) {
              score += 100;
            } else if (tier2.contains(genre)) {
              score += 50;
            } else if (!vetoList.contains(genre)) {
              score += 10;
            }
          }
        }
        scores[anime.idMal] = score;
      }
      
      scoredMatches.sort((a, b) => scores[b.idMal]!.compareTo(scores[a.idMal]!));
      if (scoredMatches.length > 20) scoredMatches = scoredMatches.take(20).toList();

      if (mounted) setState(() { _results = scoredMatches; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: MiteruColors.inkMuted),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: _buildCurrentStep(),
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case 0: return _buildIntro();
      case 1: return _buildPlayerTurn(1, _p1);
      case 2: return _buildPlayerTurn(2, _p2);
      case 3: return _buildResults();
      default: return const SizedBox();
    }
  }

  // ─── INTRO ───────────────────────────────────────────────────────
  Widget _buildIntro() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [MiteruColors.bg000, MiteruColors.bg100, MiteruColors.bg000],
            ),
          ),
        ),
        Positioned(
          top: -80, right: -60,
          child: Container(
            width: 300, height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [MiteruColors.brand.withValues(alpha: 0.12), Colors.transparent]),
            ),
          ),
        ),
        Positioned(
          bottom: -50, left: -40,
          child: Container(
            width: 250, height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [MiteruColors.brand.withValues(alpha: 0.10), Colors.transparent]),
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        width: 90, height: 90,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft, end: Alignment.bottomRight,
                            colors: [MiteruColors.ink.withValues(alpha: 0.12), MiteruColors.ink.withValues(alpha: 0.04)],
                          ),
                          border: Border.all(color: MiteruColors.ink.withValues(alpha: 0.1)),
                        ),
                        child: const Icon(Icons.people_alt_rounded, size: 42, color: MiteruColors.ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [MiteruColors.brandText, MiteruColors.brandText],
                    ).createShader(bounds),
                    child: const Text(
                      'Ver Juntos',
                      style: TextStyle(color: MiteruColors.ink, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Mezcla los gustos de dos personas y descubre el anime perfecto para disfrutar en grupo.',
                    style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.55), fontSize: 15, height: 1.6),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 44),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(colors: [MiteruColors.brand, MiteruColors.brand]),
                        boxShadow: [BoxShadow(color: MiteruColors.brand.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _nextStep,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Comenzar', style: TextStyle(color: MiteruColors.ink, fontSize: 17, fontWeight: FontWeight.bold)),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, color: MiteruColors.ink, size: 20),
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
    );
  }

  // ─── PLAYER TURN ─────────────────────────────────────────────────
  Widget _buildPlayerTurn(int playerNum, MatchPreferences prefs) {
    final bool isP1 = playerNum == 1;
    final Color accentColor = isP1 ? MiteruColors.brand : MiteruColors.score;
    final Color accentGlow = isP1 ? MiteruColors.brandText : MiteruColors.score;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth > 750;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(top: 90, left: 24, right: 24, bottom: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Player badge
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            color: accentColor.withValues(alpha: 0.12),
                            border: Border.all(color: accentColor.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isP1 ? Icons.person_rounded : Icons.person_outline_rounded, color: accentGlow, size: 18),
                              const SizedBox(width: 6),
                              Text('Persona $playerNum', style: TextStyle(color: accentGlow, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // GENRES: Two columns on wide screens
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildGenreSection(
                          icon: Icons.thumb_up_alt_rounded,
                          title: 'Quiero ver',
                          subtitle: 'Elige los que te gustan',
                          color: MiteruColors.success,
                          prefs: prefs,
                          isLikeSection: true,
                        )),
                        const SizedBox(width: 24),
                        Expanded(child: _buildGenreSection(
                          icon: Icons.block_rounded,
                          title: 'Prefiero evitar',
                          subtitle: 'Selecciona hasta 2',
                          color: MiteruColors.danger,
                          prefs: prefs,
                          isLikeSection: false,
                        )),
                      ],
                    )
                  else ...[
                    _buildGenreSection(
                      icon: Icons.thumb_up_alt_rounded,
                      title: 'Quiero ver',
                      subtitle: 'Elige los que te gustan',
                      color: MiteruColors.success,
                      prefs: prefs,
                      isLikeSection: true,
                    ),
                    const SizedBox(height: 28),
                    _buildGenreSection(
                      icon: Icons.block_rounded,
                      title: 'Prefiero evitar',
                      subtitle: 'Selecciona hasta 2',
                      color: MiteruColors.danger,
                      prefs: prefs,
                      isLikeSection: false,
                    ),
                  ],

                  const SizedBox(height: 28),

                  // Filters section
                  _buildSectionHeader(Icons.tune_rounded, 'Filtros', MiteruColors.inkMuted),
                  const SizedBox(height: 12),
                  if (isWide)
                    Row(
                      children: [
                        Expanded(child: _buildFilterCard(icon: Icons.timer_rounded, title: 'Series cortas', subtitle: 'Menos de 26 eps', value: prefs.onlyShort, onChanged: (v) => setState(() => prefs.onlyShort = v), color: MiteruColors.brand)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildFilterCard(icon: Icons.auto_awesome_rounded, title: 'Solo modernas', subtitle: '2015 en adelante', value: prefs.onlyModern, onChanged: (v) => setState(() => prefs.onlyModern = v), color: MiteruColors.brand)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildFilterCard(icon: Icons.star_rounded, title: 'Obras maestras', subtitle: 'Mejor calificadas', value: prefs.highQuality, onChanged: (v) => setState(() => prefs.highQuality = v), color: MiteruColors.score)),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildFilterCard(icon: Icons.timer_rounded, title: 'Series cortas', subtitle: 'Menos de 26 episodios', value: prefs.onlyShort, onChanged: (v) => setState(() => prefs.onlyShort = v), color: MiteruColors.brand),
                        const SizedBox(height: 8),
                        _buildFilterCard(icon: Icons.auto_awesome_rounded, title: 'Solo modernas', subtitle: 'Del 2015 en adelante', value: prefs.onlyModern, onChanged: (v) => setState(() => prefs.onlyModern = v), color: MiteruColors.brand),
                        const SizedBox(height: 8),
                        _buildFilterCard(icon: Icons.star_rounded, title: 'Obras maestras', subtitle: 'Solo las mejor calificadas', value: prefs.highQuality, onChanged: (v) => setState(() => prefs.highQuality = v), color: MiteruColors.score),
                      ],
                    ),

                  const SizedBox(height: 36),

                  // CTA
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: LinearGradient(colors: [accentColor, accentGlow]),
                            boxShadow: [BoxShadow(color: accentColor.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () {
                              if (prefs.likedGenres.isEmpty && prefs.dislikedGenres.isEmpty && !prefs.onlyShort && !prefs.onlyModern && !prefs.highQuality) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: const Text('Selecciona al menos una preferencia.'), backgroundColor: MiteruColors.ink.withValues(alpha: 0.1), behavior: SnackBarBehavior.floating),
                                );
                                return;
                              }
                              _nextStep();
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(isP1 ? 'Siguiente: Persona 2' : 'Descubrir resultados', style: const TextStyle(color: MiteruColors.ink, fontSize: 16, fontWeight: FontWeight.bold)),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward_rounded, color: MiteruColors.ink, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGenreSection({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required MatchPreferences prefs,
    required bool isLikeSection,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: MiteruColors.ink.withValues(alpha: 0.03),
        border: Border.all(color: MiteruColors.ink.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(icon, title, color),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.3), fontSize: 12)),
          const SizedBox(height: 14),
          _buildGenreChips(prefs, isLikeSection: isLikeSection),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildGenreChips(MatchPreferences prefs, {required bool isLikeSection}) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _genreData.map((genre) {
        final String name = genre['name'];
        final IconData icon = genre['icon'];
        final Color chipColor = genre['color'];

        final bool isLiked = prefs.likedGenres.contains(name);
        final bool isDisliked = prefs.dislikedGenres.contains(name);

        if (isLikeSection) {
          final bool isSelected = isLiked;
          final bool isDisabled = isDisliked;
          return GestureDetector(
            onTap: isDisabled ? null : () {
              setState(() {
                if (isSelected) {
                  prefs.likedGenres.remove(name);
                } else {
                  prefs.likedGenres.add(name);
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: isSelected ? MiteruColors.success.withValues(alpha: 0.15) : isDisabled ? MiteruColors.ink.withValues(alpha: 0.01) : MiteruColors.ink.withValues(alpha: 0.04),
                border: Border.all(color: isSelected ? MiteruColors.success.withValues(alpha: 0.4) : MiteruColors.ink.withValues(alpha: 0.05)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: isSelected ? MiteruColors.success : (isDisabled ? Colors.white12 : chipColor.withValues(alpha: 0.6))),
                  const SizedBox(width: 5),
                  Text(name, style: TextStyle(color: isSelected ? MiteruColors.success : (isDisabled ? Colors.white12 : MiteruColors.inkMuted), fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                ],
              ),
            ),
          );
        } else {
          final bool isSelected = isDisliked;
          final bool isDisabled = isLiked;
          return GestureDetector(
            onTap: isDisabled ? null : () {
              if (!isSelected && prefs.dislikedGenres.length >= 2) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Solo puedes vetar 2 géneros como máximo.', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.bold)),
                    backgroundColor: MiteruColors.danger, // Rojo para alerta
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );
                return;
              }
              setState(() {
                if (isSelected) {
                  prefs.dislikedGenres.remove(name);
                } else {
                  prefs.dislikedGenres.add(name);
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: isSelected ? MiteruColors.danger.withValues(alpha: 0.15) : isDisabled ? MiteruColors.ink.withValues(alpha: 0.01) : MiteruColors.ink.withValues(alpha: 0.04),
                border: Border.all(color: isSelected ? MiteruColors.danger.withValues(alpha: 0.4) : MiteruColors.ink.withValues(alpha: 0.05)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: isSelected ? MiteruColors.danger : (isDisabled ? Colors.white12 : chipColor.withValues(alpha: 0.6))),
                  const SizedBox(width: 5),
                  Text(name, style: TextStyle(color: isSelected ? MiteruColors.danger : (isDisabled ? Colors.white12 : MiteruColors.inkMuted), fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                ],
              ),
            ),
          );
        }
      }).toList(),
    );
  }

  Widget _buildFilterCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color color,
  }) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: value ? color.withValues(alpha: 0.08) : MiteruColors.ink.withValues(alpha: 0.03),
          border: Border.all(color: value ? color.withValues(alpha: 0.25) : MiteruColors.ink.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: color.withValues(alpha: value ? 0.18 : 0.06)),
              child: Icon(icon, color: color.withValues(alpha: value ? 1 : 0.4), size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: MiteruColors.ink.withValues(alpha: value ? 0.95 : 0.6), fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(subtitle, style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.3), fontSize: 11)),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 40, height: 22,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: value ? color : MiteruColors.ink.withValues(alpha: 0.07)),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 17, height: 17,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: MiteruColors.ink, boxShadow: value ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4)] : []),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── RESULTS ─────────────────────────────────────────────────────
  Widget _buildResults() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: MiteruColors.brandText, strokeWidth: 3),
            const SizedBox(height: 20),
            Text('Mezclando gustos...', style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.4), fontSize: 15)),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: MiteruColors.ink.withValues(alpha: 0.04)),
                  child: Icon(Icons.sentiment_neutral_rounded, size: 36, color: MiteruColors.ink.withValues(alpha: 0.25)),
                ),
                const SizedBox(height: 20),
                const Text('Sin coincidencias', style: TextStyle(color: MiteruColors.ink, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text('No encontramos animes con estas restricciones.\nIntenten ser menos estrictos.', style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.45), fontSize: 14, height: 1.5), textAlign: TextAlign.center),
                const SizedBox(height: 28),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(side: BorderSide(color: MiteruColors.ink.withValues(alpha: 0.12)), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  icon: const Icon(Icons.refresh_rounded, color: MiteruColors.inkMuted, size: 16),
                  label: const Text('Intentar de nuevo', style: TextStyle(color: MiteruColors.inkMuted, fontSize: 13)),
                  onPressed: () {
                    setState(() { _p1.likedGenres.clear(); _p1.dislikedGenres.clear(); _p2.likedGenres.clear(); _p2.dislikedGenres.clear(); _p1.onlyShort = false; _p1.onlyModern = false; _p1.highQuality = false; _p2.onlyShort = false; _p2.onlyModern = false; _p2.highQuality = false; _step = 0; });
                    _animController.reset(); _animController.forward();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth;
    final inset = sideInset(width, screenWidth: MediaQuery.sizeOf(context).width);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 90, left: 24, right: 24, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(colors: [MiteruColors.brandText, MiteruColors.brandText]).createShader(bounds),
                            child: const Text('Zona Segura', style: TextStyle(color: MiteruColors.ink, fontSize: 26, fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(height: 4),
                          Text('Estos animes respetan los gustos de todos.', style: TextStyle(color: MiteruColors.ink.withValues(alpha: 0.45), fontSize: 14)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MiteruColors.brand,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 8,
                      ),
                      icon: const Icon(Icons.casino_rounded, color: MiteruColors.onBrand, size: 20),
                      label: const Text('¡Elegir por nosotros!', style: TextStyle(color: MiteruColors.onBrand, fontWeight: FontWeight.bold)),
                      onPressed: _spinRoulette,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.only(left: inset, right: inset, top: 12, bottom: 40),
          sliver: SliverGrid(
            gridDelegate: animeGridDelegate(width - 2 * inset, screenWidth: MediaQuery.sizeOf(context).width),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final anime = _results[index];
                return AnimeCard(
                  anime: anime,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => DetailsScreen(idMal: anime.idMal, initialHexColor: anime.hexColor))),
                );
              },
              childCount: _results.length,
            ),
          ),
        ),
      ],
    );
    });
  }

  Future<void> _spinRoulette() async {
    if (_results.isEmpty) return;
    
    Anime? selectedAnime;
    bool dialogIsOpen = true;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            bool isSpinning = true;
            int currentIndex = 0;
            
            Future.delayed(Duration.zero, () async {
              int spins = 20;
              for (int i = 0; i < spins; i++) {
                await Future.delayed(Duration(milliseconds: 50 + (i * 10)));
                if (dialogIsOpen && isSpinning) {
                  setDialogState(() {
                    currentIndex = (currentIndex + 3) % _results.length;
                  });
                }
              }
              
              if (dialogIsOpen) {
                setDialogState(() {
                  isSpinning = false;
                  currentIndex = (DateTime.now().millisecondsSinceEpoch % _results.length).toInt();
                  selectedAnime = _results[currentIndex];
                });
                
                await Future.delayed(const Duration(seconds: 2));
                if (context.mounted && dialogIsOpen && Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              }
            });

            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                width: 300,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: MiteruColors.bg100,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 24, spreadRadius: 5),
                    BoxShadow(color: MiteruColors.brand.withValues(alpha: 0.3), blurRadius: 20, spreadRadius: -5),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isSpinning ? '🎲 Eligiendo al azar...' : '🎉 ¡El ganador es!',
                      style: const TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 150),
                      child: ClipRRect(
                        key: ValueKey<int>(currentIndex),
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          _results[currentIndex].coverImage,
                          height: 250,
                          width: 180,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(height: 250, width: 180, color: MiteruColors.bg100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _results[currentIndex].title,
                      style: const TextStyle(color: MiteruColors.ink, fontSize: 16, fontWeight: FontWeight.w600),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      dialogIsOpen = false;
      if (selectedAnime != null && mounted) {
        Navigator.push(context, MaterialPageRoute(
          builder: (context) => DetailsScreen(idMal: selectedAnime!.idMal, initialHexColor: selectedAnime!.hexColor),
        ));
      }
    });
  }
}
