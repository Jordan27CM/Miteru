import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import '../services/firebase_service.dart';
import '../widgets/episodes_modal.dart';
import '../widgets/episode_tracker_dialog.dart';
import '../widgets/miteru_ui.dart';
import '../widgets/age_gate.dart';
import '../services/age_rating.dart';
import '../services/text_clean.dart';

class DetailsScreen extends StatefulWidget {
  final int idMal;
  final String initialHexColor;

  const DetailsScreen({super.key, required this.idMal, required this.initialHexColor});

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  // Se piden una sola vez: build se repite al cambiar el tamaño de la ventana.
  late final Future<Anime> _animeFuture = AniListService.getAnimeDetails(widget.idMal);
  final _trailerKey = GlobalKey();
  bool _ageOk = false;

  int get idMal => widget.idMal;

  // Último valor conocido: al redimensionar el stream se vuelve a crear y así el botón no parpadea.
  bool? _lastIsFav;
  String? _lastStatus;

  // Al guardar por primera vez se crea la cuenta de invitado: se reconstruye para escuchar sus datos.
  StreamSubscription<Object?>? _authSub;

  @override
  void initState() {
    super.initState();
    _authSub = FirebaseService.authStateChanges.skip(1).listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= kBpDesktop;

    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: FutureBuilder<Anime>(
        future: _animeFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
          } else if (snapshot.hasError) {
            return Center(child: Text('Ups, algo falló: ${snapshot.error}', style: const TextStyle(color: MiteruColors.ink)));
          }

          final anime = snapshot.data!;
          final minAge = minAgeFor(isAdult: anime.isAdult ?? false, rating: anime.ageRating, genres: anime.genres);
          if (minAge != 0 && !_ageOk) return AgeGate(minAge: minAge, onAllowed: () => setState(() => _ageOk = true));
          final cleanDesc = (anime.description == null ? null : cleanText(anime.description!)) ?? 'Sin sinopsis disponible.';
          // El botón "Tráiler" baja hasta el reproductor de la página.
          final trailerKey = _trailerKey;
          void openEpisodes() => _openEpisodes(context, anime);
          final VoidCallback? openTrailer = anime.trailerId == null
              ? null
              : () => Scrollable.ensureVisible(trailerKey.currentContext!, duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);

          final synopsis = _section('Sinopsis', _ExpandableSynopsis(text: cleanDesc));
          final facts = _section('Ficha técnica', _buildFacts(anime));

          final extras = <Widget>[
            if (anime.tags != null && anime.tags!.isNotEmpty) ...[
              _sectionTitle('Etiquetas'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: anime.tags!.map((tag) => Chip(
                  label: Text(tag, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                  visualDensity: VisualDensity.compact,
                )).toList(),
              ),
              const SizedBox(height: 32),
            ],
            if (anime.trailerId != null) ...[
              _sectionTitle('Tráiler', key: trailerKey),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _TrailerPlayer(trailerId: anime.trailerId!),
              ),
              const SizedBox(height: 8),
              // Exigido por las políticas de YouTube para reproductores incrustados.
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Reproducido por YouTube:', style: TextStyle(color: MiteruColors.inkFaint, fontSize: 12)),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/t/terms')),
                    child: const Text('Términos de YouTube', style: TextStyle(fontSize: 12)),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse('https://policies.google.com/privacy')),
                    child: const Text('Privacidad de Google', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
            if (anime.characters != null && anime.characters!.isNotEmpty) ...[
              _sectionTitle('Personajes principales'),
              SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: anime.characters!.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, index) {
                    final char = anime.characters![index];
                    return SizedBox(
                      width: 88,
                      child: Column(
                        children: [
                          ClipOval(
                            child: Image.network(
                              char['image']!,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 80, height: 80, color: MiteruColors.bg200,
                                child: const Icon(Icons.person, color: MiteruColors.inkMuted),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            char['name']!,
                            style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 12, fontWeight: FontWeight.w500),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
            ],
            if (anime.relations != null && anime.relations!.isNotEmpty) ...[
              _sectionTitle('Cronología y relacionados'),
              _buildCarousel(context, anime.relations!, withRelation: true),
              const SizedBox(height: 32),
            ],
            if (anime.recommendations != null && anime.recommendations!.isNotEmpty) ...[
              _sectionTitle('Si te gustó este, te recomendamos'),
              _buildCarousel(context, anime.recommendations!),
            ],
            const SizedBox(height: 60),
          ];

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildBanner(context, anime, isDesktop ? 280 : 220),
                ContentWidth(
                  child: isDesktop
                      ? _buildDesktopBody(context, anime, openEpisodes, openTrailer, synopsis, facts, extras)
                      : _buildMobileBody(context, anime, openEpisodes, openTrailer, synopsis, facts, extras),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------- Estructura ----------

  Widget _buildMobileBody(BuildContext context, Anime anime, VoidCallback openEpisodes, VoidCallback? openTrailer,
      Widget synopsis, Widget facts, List<Widget> extras) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(width: 104, child: _poster(anime)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(anime.title, style: miteruDisplay(fontSize: anime.title.length > 50 ? 17 : 22)),
                  const SizedBox(height: 8),
                  _buildMetaRow(anime, long: false),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildAddButton(context, anime),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(onPressed: openEpisodes, icon: const Icon(Icons.video_library_rounded, size: 18), label: const Text('Episodios')),
            ),
            if (openTrailer != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(onPressed: openTrailer, icon: const Icon(Icons.play_arrow_rounded, size: 18), label: const Text('Tráiler')),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        ..._buildAiringAndGenres(anime),
        synopsis,
        facts,
        ...extras,
      ],
    );
  }

  Widget _buildDesktopBody(BuildContext context, Anime anime, VoidCallback openEpisodes, VoidCallback? openTrailer,
      Widget synopsis, Widget facts, List<Widget> extras) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _poster(anime),
              const SizedBox(height: 16),
              _buildAddButton(context, anime),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: openEpisodes, icon: const Icon(Icons.video_library_rounded, size: 18), label: const Text('Ver episodios')),
              if (openTrailer != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: openTrailer, icon: const Icon(Icons.play_arrow_rounded, size: 18), label: const Text('Ver tráiler')),
              ],
            ],
          ),
        ),
        const SizedBox(width: 40),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(anime.title, style: miteruDisplay(fontSize: anime.title.length > 50 ? 26 : 34)),
              const SizedBox(height: 12),
              _buildMetaRow(anime, long: true),
              const SizedBox(height: 20),
              ..._buildAiringAndGenres(anime),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: synopsis),
                  const SizedBox(width: 40),
                  Expanded(flex: 2, child: facts),
                ],
              ),
              ...extras,
            ],
          ),
        ),
      ],
    );
  }

  // ---------- Piezas ----------

  Widget _buildBanner(BuildContext context, Anime anime, double height) {
    final bannerUrl = anime.bannerImage ?? anime.coverImage;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: MiteruColors.bg200),
          if (bannerUrl.isNotEmpty) Image.network(bannerUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [MiteruColors.bg000, Color(0x660F0D0C), Color(0x330F0D0C)],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _circleButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Volver',
                    onPressed: () => Navigator.pop(context),
                  ),
                  StreamBuilder<bool>(
                    stream: FirebaseService.isFavoriteStream(idMal),
                    initialData: _lastIsFav,
                    builder: (context, favSnapshot) {
                      final isFav = _lastIsFav = favSnapshot.data ?? false;
                      return _circleButton(
                        icon: isFav ? Icons.favorite : Icons.favorite_border,
                        color: isFav ? MiteruColors.brand : MiteruColors.onScrim,
                        tooltip: isFav ? 'Quitar de favoritos' : 'Añadir a favoritos',
                        onPressed: () async {
                          try {
                            if (isFav) {
                              await FirebaseService.removeFavorite(idMal);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Eliminado de Favoritos')));
                              }
                            } else {
                              await FirebaseService.addFavorite(idMal);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Añadido a Favoritos', style: TextStyle(color: MiteruColors.onBrand)), backgroundColor: MiteruColors.success));
                              }
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: MiteruColors.danger));
                            }
                          }
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton({required IconData icon, required String tooltip, required VoidCallback onPressed, Color color = MiteruColors.onScrim}) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: color),
      style: IconButton.styleFrom(backgroundColor: MiteruColors.scrim, minimumSize: const Size(44, 44)),
    );
  }

  Widget _poster(Anime anime) {
    return AspectRatio(
      aspectRatio: 2 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          color: MiteruColors.bg200,
          child: anime.coverImage.isEmpty
              ? null
              : Image.network(anime.coverImage, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
        ),
      ),
    );
  }

  /// Nota + "año · episodios · estudio" (y estado en escritorio).
  Widget _buildMetaRow(Anime anime, {required bool long}) {
    final meta = [
      if (anime.seasonYear != null) '${anime.seasonYear}',
      if (anime.episodes != null) long ? '${anime.episodes} episodios' : '${anime.episodes} ep.',
      if (anime.studio != null) anime.studio!,
      if (long && anime.status != null) _capitalize(_translateStatus(anime.status)),
    ].join(' · ');
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ScoreBadge(anime.averageScore),
        if (meta.isNotEmpty) Text(meta, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14, fontWeight: FontWeight.w500)),
      ],
    );
  }

  List<Widget> _buildAiringAndGenres(Anime anime) {
    return [
      if (anime.nextEpisodeTime != null) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: MiteruColors.brandSoft, borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined, color: MiteruColors.brandText, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Próximo episodio en ${_formatTimeUntil(anime.nextEpisodeTime!)}',
                  style: const TextStyle(color: MiteruColors.brandText, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (anime.genres != null && anime.genres!.isNotEmpty) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: anime.genres!.map((genre) => Chip(
            label: Text(genre, style: const TextStyle(color: MiteruColors.ink, fontSize: 13, fontWeight: FontWeight.w600)),
          )).toList(),
        ),
        const SizedBox(height: 28),
      ],
    ];
  }

  Widget _sectionTitle(String title, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(title, style: const TextStyle(color: MiteruColors.ink, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700)),
      );

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_sectionTitle(title), child]),
      );

  /// Ficha técnica en tabla de dos columnas (etiqueta / valor).
  Widget _buildFacts(Anime anime) {
    final rows = <(String, String)>[
      ('Formato', anime.format ?? 'Desconocido'),
      if (anime.seasonYear != null) ('Temporada', '${_translateSeason(anime.season)} ${anime.seasonYear}'.trim()),
      ('Estado', _capitalize(_translateStatus(anime.status))),
      ('Episodios', anime.episodes != null ? '${anime.episodes}' : 'TBA'),
      if (anime.averageScore != null) ('Puntuación', '${anime.averageScore}%'),
      if (anime.studio != null) ('Estudio', anime.studio!),
      if (anime.director != null) ('Director', anime.director!),
      if (anime.musician != null) ('Música', anime.musician!),
      if (anime.popularityRank != null) ('Popularidad', 'Top #${anime.popularityRank}'),
      if (ratingLabel(isAdult: anime.isAdult ?? false, rating: anime.ageRating) case final label?) ('Clasificación', label),
    ];
    return Container(
      decoration: BoxDecoration(
        color: MiteruColors.bg100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MiteruColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : const Border(top: BorderSide(color: MiteruColors.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(rows[i].$1, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14, fontWeight: FontWeight.w500)),
                  ),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: TextStyle(
                        color: rows[i].$2 == '18+ Adulto' ? MiteruColors.danger : MiteruColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Carrusel de relacionados/recomendados con la tarjeta compartida.
  Widget _buildCarousel(BuildContext context, List<dynamic> items, {bool withRelation = false}) {
    return SizedBox(
      height: kCarouselHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: kCarouselCardWidth,
            child: AnimeCard(
              anime: Anime(
                idMal: item['idMal'],
                title: item['title'] ?? '',
                coverImage: item['coverImage'] ?? '',
                hexColor: item['hexColor'] ?? '',
              ),
              badge: withRelation ? _relationBadge(_translateRelationType(item['relationType'])) : null,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => DetailsScreen(idMal: item['idMal'], initialHexColor: item['hexColor'] ?? '')),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _relationBadge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: MiteruColors.scrim, borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: const TextStyle(color: MiteruColors.onScrim, fontSize: 10, fontWeight: FontWeight.w700)),
      );

  void _openEpisodes(BuildContext context, Anime anime) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 800),
          child: EpisodesModal(idMal: anime.idMal, anime: anime),
        ),
      ),
    );
  }

  String _capitalize(String s) => s.isEmpty ? s : s[0] + s.substring(1).toLowerCase();

  String _translateSeason(String? season) => switch (season?.toUpperCase()) {
        'WINTER' => 'Invierno',
        'SPRING' => 'Primavera',
        'SUMMER' => 'Verano',
        'FALL' => 'Otoño',
        _ => season ?? '',
      };

  String _formatTimeUntil(int seconds) {
    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
    if (days > 0) return '$days días y $hours hrs';
    return '$hours horas';
  }

  String _translateRelationType(String type) {
    switch (type) {
      case 'PREQUEL': return 'PRECUELA';
      case 'SEQUEL': return 'SECUELA';
      case 'SIDE_STORY': return 'HISTORIA ALTERNA';
      case 'SPIN_OFF': return 'SPIN-OFF';
      case 'ALTERNATIVE': return 'VERSIÓN ALTERNA';
      case 'PARENT': return 'HISTORIA PRINCIPAL';
      case 'SUMMARY': return 'RESUMEN';
      case 'CHARACTER': return 'PERSONAJE';
      default: return 'RELACIONADO';
    }
  }

  String _translateStatus(String? status) {
    if (status == null) return 'Desconocido';
    switch (status.toUpperCase()) {
      case 'RELEASING': return 'EN EMISIÓN';
      case 'FINISHED': return 'FINALIZADO';
      case 'NOT_YET_RELEASED': return 'PRÓXIMAMENTE';
      case 'CANCELLED': return 'CANCELADO';
      case 'HIATUS': return 'EN PAUSA';
      default: return status;
    }
  }

  Widget _buildAddButton(BuildContext context, Anime anime) {
    return StreamBuilder<String?>(
      stream: FirebaseService.favoriteStatusStream(anime.idMal),
      initialData: _lastStatus,
      builder: (context, snapshot) {
        final status = _lastStatus = snapshot.data;
        final isInList = status != null;
        
        String label = 'Añadir a Mi Lista';
        IconData icon = Icons.bookmark_add_rounded;
        Color btnColor = MiteruColors.brand;
        Color fgColor = MiteruColors.onBrand;
        
        if (isInList) {
          switch (status) {
            case 'watching':
              label = 'Viendo';
              icon = Icons.play_circle_outline_rounded;
              btnColor = MiteruColors.brandSoft;
              fgColor = MiteruColors.brandText;
              break;
            case 'completed':
              label = 'Completado';
              icon = Icons.check_circle_outline_rounded;
              btnColor = MiteruColors.success;
              fgColor = MiteruColors.onBrand;
              break;
            case 'to_watch':
            default:
              label = 'Por ver';
              icon = Icons.bookmark_added_rounded;
              btnColor = MiteruColors.bg200;
              fgColor = MiteruColors.ink;
              break;
          }
        }
        
        return Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  // Sin sesión también se puede: al guardar se crea una cuenta de invitado.
                  _showStatusBottomSheet(context, anime.idMal, status);
                },
                icon: Icon(icon, size: 22),
                label: Text(
                  label, 
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: btnColor,
                  foregroundColor: fgColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              icon: const Icon(Icons.checklist_rounded, color: MiteruColors.ink),
              tooltip: 'Rastreador de Episodios',
              style: IconButton.styleFrom(side: const BorderSide(color: MiteruColors.lineStrong), minimumSize: const Size(48, 48)),
              onPressed: () => EpisodeTrackerDialog.show(context, anime),
            ),
          ],
        );
      }
    );
  }

  void _showStatusBottomSheet(BuildContext context, int idMal, String? currentStatus) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: MiteruColors.bg100,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Estado en Mi Lista', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  _buildStatusTile(context, idMal, currentStatus, 'to_watch', 'Por ver', Icons.bookmark_outline_rounded, MiteruColors.inkMuted),
                  _buildStatusTile(context, idMal, currentStatus, 'watching', 'Viendo', Icons.play_circle_outline_rounded, MiteruColors.brand),
                  _buildStatusTile(context, idMal, currentStatus, 'completed', 'Completado', Icons.check_circle_outline_rounded, MiteruColors.success),
                  if (currentStatus != null) ...[
                    const Divider(color: Colors.white12, height: 24),
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: const Icon(Icons.delete_outline_rounded, color: MiteruColors.danger),
                      title: const Text('Eliminar de Mi Lista', style: TextStyle(color: MiteruColors.danger)),
                      onTap: () async {
                        Navigator.pop(context);
                        await FirebaseService.removeFavorite(idMal);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }
    );
  }

  Widget _buildStatusTile(BuildContext context, int idMal, String? currentStatus, String value, String title, IconData icon, Color color) {
    final isSelected = currentStatus == value;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? color.withValues(alpha: 0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? color.withValues(alpha: 0.5) : Colors.transparent),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(icon, color: isSelected ? color : MiteruColors.inkFaint),
        title: Text(title, style: TextStyle(color: isSelected ? color : MiteruColors.ink, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
        trailing: isSelected ? Icon(Icons.check_circle_rounded, color: color) : null,
        onTap: () async {
          Navigator.pop(context);
          await FirebaseService.addFavorite(idMal, status: value);
        },
      ),
    );
  }
}

// ==========================================
// WIDGET REPRODUCTOR DE YOUTUBE
// ==========================================
class _TrailerPlayer extends StatefulWidget {
  final String trailerId;
  const _TrailerPlayer({required this.trailerId});

  @override
  State<_TrailerPlayer> createState() => _TrailerPlayerState();
}

class _TrailerPlayerState extends State<_TrailerPlayer> {
  late YoutubePlayerController _controller;
  bool _isPlayerReady = false;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.trailerId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: false, // Desactivar nativo para evitar recargas
        mute: false,
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  void _openFullscreen() {
    showDialog(
      context: context,
      useSafeArea: false,
      builder: (context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: YoutubePlayer(
                  controller: _controller,
                  backgroundColor: Colors.black,
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: MiteruColors.ink, size: 24),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: !_isPlayerReady
            ? GestureDetector(
                onTap: () {
                  setState(() {
                    _isPlayerReady = true;
                  });
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      'https://img.youtube.com/vi/${widget.trailerId}/hqdefault.jpg',
                      fit: BoxFit.cover,
                    ),
                    Container(
                      color: Colors.black45,
                    ),
                    const Center(
                      child: Icon(
                        Icons.play_circle_fill_rounded,
                        color: MiteruColors.ink,
                        size: 64,
                      ),
                    ),
                  ],
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  YoutubePlayer(
                    controller: _controller,
                    backgroundColor: Colors.black,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(Icons.fullscreen, color: MiteruColors.ink),
                        onPressed: _openFullscreen,
                      ),
                    ),
                  ),
                ],
              ),
        ),
    );
  }
}

class _ExpandableSynopsis extends StatefulWidget {
  final String text;
  const _ExpandableSynopsis({required this.text});
  
  @override
  State<_ExpandableSynopsis> createState() => _ExpandableSynopsisState();
}

class _ExpandableSynopsisState extends State<_ExpandableSynopsis> {
  bool _isExpanded = false;
  
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Text(
            widget.text,
            style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 15, height: 1.6),
            textAlign: TextAlign.justify,
            maxLines: _isExpanded ? null : 4,
            overflow: _isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Text(
            _isExpanded ? 'Mostrar menos' : 'Leer más...',
            style: const TextStyle(color: MiteruColors.brand, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
      ],
    );
  }
}
