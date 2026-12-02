import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import '../services/firebase_service.dart';
import '../widgets/episodes_modal.dart';
import '../widgets/episode_tracker_dialog.dart';

class DetailsScreen extends StatelessWidget {
  final int idMal;
  final String initialHexColor;

  const DetailsScreen({super.key, required this.idMal, required this.initialHexColor});

  Color _hexToColor(String code) {
    if (code.isEmpty || !code.startsWith('#')) return MiteruColors.brand;
    try {
      return Color(int.parse(code.substring(1, 7), radix: 16) + 0xFF000000);
    } catch (e) {
      return MiteruColors.brand;
    }
  }

  Widget _buildBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    final defaultColor = _hexToColor(initialHexColor);
    final isDesktop = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: FutureBuilder<Anime>(
        future: AniListService.getAnimeDetails(idMal),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: defaultColor));
          } else if (snapshot.hasError) {
            return Center(child: Text('Ups, algo falló: ${snapshot.error}', style: const TextStyle(color: MiteruColors.ink)));
          }

          final anime = snapshot.data!;
          final dominantColor = _hexToColor(anime.hexColor);
          final bannerUrl = anime.bannerImage ?? anime.coverImage;
          final cleanDesc = anime.description?.replaceAll(RegExp(r'<[^>]*>|&[^;]+;'), '') ?? 'Sin sinopsis disponible.';

          return SingleChildScrollView(
            child: Stack(
              children: [
                Positioned(
                  top: 0, left: 0, right: 0,
                  height: 320,
                  child: Image.network(bannerUrl, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 0, left: 0, right: 0,
                  height: 322,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          MiteruColors.bg000, 
                          MiteruColors.bg000.withOpacity(0.8), 
                          Colors.transparent
                        ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
                    ),
                  ),
                ),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.black45,
                              child: IconButton(
                                icon: const Icon(Icons.arrow_back, color: MiteruColors.ink),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ),
                            StreamBuilder<bool>(
                              stream: FirebaseService.isFavoriteStream(idMal),
                              builder: (context, favSnapshot) {
                                final isFav = favSnapshot.data ?? false;
                                return CircleAvatar(
                                  backgroundColor: Colors.black45,
                                  child: IconButton(
                                    icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? MiteruColors.brand : MiteruColors.ink),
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
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Añadido a Favoritos', style: TextStyle(color: MiteruColors.ink)), backgroundColor: MiteruColors.success));
                                          }
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: MiteruColors.danger));
                                        }
                                      }
                                    },
                                  ),
                                );
                              }
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: isDesktop ? 100 : 180),
                    
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: isDesktop 
                          ? _buildDesktopHeader(context, anime, dominantColor) 
                          : _buildMobileHeader(context, anime, dominantColor),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ESTADÍSTICAS PRINCIPALES LIMPIAS
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Expanded(child: _buildStatColumn(Icons.star_rounded, MiteruColors.score, anime.averageScore != null ? '${anime.averageScore}%' : 'N/A', 'Puntuación')),
                              Expanded(child: _buildStatColumn(Icons.tv_rounded, MiteruColors.brand, anime.episodes != null ? '${anime.episodes}' : 'TBA', 'Episodios')),
                              Expanded(child: _buildStatColumn(Icons.info_outline_rounded, MiteruColors.success, _translateStatus(anime.status), 'Estado')),
                            ],
                          ),
                          const SizedBox(height: 32),

                          // TEMPORIZADOR
                          if (anime.nextEpisodeTime != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 24),
                              decoration: BoxDecoration(
                                color: dominantColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: dominantColor.withOpacity(0.5)),
                              ),
                              child: Column(
                                children: [
                                  const Icon(Icons.timer, color: MiteruColors.inkMuted),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Próximo episodio en ${_formatTimeUntil(anime.nextEpisodeTime!)}',
                                    style: const TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),

                          // GÉNEROS
                          if (anime.genres != null && anime.genres!.isNotEmpty) ...[
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: anime.genres!.map((genre) => Chip(
                                label: Text(genre, style: const TextStyle(color: MiteruColors.ink, fontSize: 12, fontWeight: FontWeight.w600)),
                                backgroundColor: dominantColor.withOpacity(0.2),
                                side: BorderSide(color: dominantColor.withOpacity(0.5), width: 1),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              )).toList(),
                            ),
                            const SizedBox(height: 24),
                          ],

                          // REPRODUCTOR DE TRÁILER INTEGRADO
                          if (anime.trailerId != null) ...[
                            const Text('Tráiler', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            _TrailerPlayer(trailerId: anime.trailerId!),
                            const SizedBox(height: 32),
                          ],

                          // SINOPSIS
                          const Text('Sinopsis', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          _ExpandableSynopsis(text: cleanDesc),
                          const SizedBox(height: 32),

                          // FICHA TÉCNICA
                          const Text('Ficha Técnica', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              if (anime.popularityRank != null)
                                _buildInfoChip(Icons.emoji_events_rounded, 'Top #${anime.popularityRank} Popular', color: MiteruColors.score),
                              _buildInfoChip(Icons.video_library_rounded, anime.format ?? 'Desconocido'),
                              if (anime.seasonYear != null)
                                _buildInfoChip(Icons.calendar_month_rounded, '${anime.season ?? ""} ${anime.seasonYear}'),
                              if (anime.studio != null) 
                                _buildInfoChip(Icons.business_rounded, anime.studio!),
                              if (anime.isAdult == true)
                                _buildInfoChip(Icons.warning_rounded, '18+ Adulto', color: MiteruColors.danger),
                              if (anime.isAdult == false)
                                _buildInfoChip(Icons.child_care_rounded, '13+ Adolescentes'),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (anime.director != null) ...[
                            Text('Director: ${anime.director}', style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14)),
                            const SizedBox(height: 4),
                          ],
                          if (anime.musician != null) ...[
                            Text('Música: ${anime.musician}', style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14)),
                            const SizedBox(height: 4),
                          ],
                          const SizedBox(height: 32),

                          // TAGS (Etiquetas)
                          if (anime.tags != null && anime.tags!.isNotEmpty) ...[
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: anime.tags!.map((tag) => Chip(
                                label: Text(tag, style: TextStyle(color: dominantColor, fontSize: 11, fontWeight: FontWeight.w600)),
                                backgroundColor: dominantColor.withOpacity(0.1),
                                side: BorderSide(color: dominantColor.withOpacity(0.3), width: 1),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                padding: EdgeInsets.zero,
                              )).toList(),
                            ),
                            const SizedBox(height: 32),
                          ],

                          // BOTÓN DE EPISODIOS OFICIALES
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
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
                              },
                              icon: const Icon(Icons.video_library_rounded, color: MiteruColors.ink),
                              label: const Text('Ver Lista de Episodios', style: TextStyle(color: MiteruColors.ink, fontSize: 16, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: dominantColor,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                elevation: 8,
                                shadowColor: dominantColor.withOpacity(0.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),

                          // PERSONAJES
                          if (anime.characters != null && anime.characters!.isNotEmpty) ...[
                            const Text('Personajes Principales', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 160,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: anime.characters!.length,
                                itemBuilder: (context, index) {
                                  final char = anime.characters![index];
                                  return Container(
                                    width: 100,
                                    margin: const EdgeInsets.only(right: 16),
                                    child: Column(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(50),
                                          child: Image.network(
                                            char['image']!,
                                            width: 80,
                                            height: 80,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) => Container(
                                              width: 80, height: 80, color: MiteruColors.bg200,
                                              child: const Icon(Icons.person, color: MiteruColors.ink),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          char['name']!,
                                          style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 12),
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

                          // CRONOLOGÍA / RELACIONES
                          if (anime.relations != null && anime.relations!.isNotEmpty) ...[
                            const Text('Animes Relacionados', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 250,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: anime.relations!.length,
                                itemBuilder: (context, index) {
                                  final rel = anime.relations![index];
                                  final type = rel['relationType'];
                                  final label = _translateRelationType(type);
                                  
                                  return GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => DetailsScreen(
                                            idMal: rel['idMal'],
                                            initialHexColor: rel['hexColor'],
                                          ),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      width: 120,
                                      margin: const EdgeInsets.only(right: 16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.network(
                                              rel['coverImage']!,
                                              width: 120,
                                              height: 160,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => Container(
                                                width: 120, height: 160, color: MiteruColors.bg200,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: dominantColor,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(label, style: const TextStyle(color: MiteruColors.ink, fontSize: 10, fontWeight: FontWeight.bold)),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            rel['title']!,
                                            style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 12),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 32),
                          ],

                          // RECOMENDACIONES
                          if (anime.recommendations != null && anime.recommendations!.isNotEmpty) ...[
                            const Text('Si te gustó este, te recomendamos:', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 220, // Aumentado para evitar overflow con títulos de 2 líneas
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: anime.recommendations!.length,
                                itemBuilder: (context, index) {
                                  final rec = anime.recommendations![index];
                                  return GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => DetailsScreen(
                                            idMal: rec['idMal'],
                                            initialHexColor: rec['hexColor'],
                                          ),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      width: 120,
                                      margin: const EdgeInsets.only(right: 16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.network(
                                              rec['coverImage']!,
                                              width: 120,
                                              height: 160,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => Container(
                                                width: 120, height: 160, color: MiteruColors.bg200,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            rec['title']!,
                                            style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 12),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 60), 
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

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

  Widget _buildInfoChip(IconData icon, String text, {Color color = MiteruColors.inkMuted}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: MiteruColors.ink.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context, Anime anime, Color dominantColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          margin: const EdgeInsets.only(left: 70),
          width: 160,
          height: 240,
          decoration: _posterDecoration(dominantColor),
          child: _posterImage(anime.coverImage),
        ),
        const SizedBox(width: 32),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                anime.title,
                style: miteruDisplay(fontSize: 32),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: _buildAddButton(context, anime, dominantColor),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileHeader(BuildContext context, Anime anime, Color dominantColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Center(
          child: Container(
            width: 160,
            height: 240,
            decoration: _posterDecoration(dominantColor),
            child: _posterImage(anime.coverImage),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          anime.title,
          textAlign: TextAlign.center,
          style: miteruDisplay(fontSize: 26),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: _buildAddButton(context, anime, dominantColor),
        ),
      ],
    );
  }

  BoxDecoration _posterDecoration(Color color) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: [BoxShadow(color: color.withOpacity(0.6), blurRadius: 15, offset: const Offset(0, 8))],
    );
  }

  Widget _posterImage(String url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(url, fit: BoxFit.cover),
    );
  }

  Widget _buildAddButton(BuildContext context, Anime anime, Color color) {
    return StreamBuilder<String?>(
      stream: FirebaseService.favoriteStatusStream(anime.idMal),
      builder: (context, snapshot) {
        final status = snapshot.data;
        final isInList = status != null;
        
        String label = 'Añadir a Mi Lista';
        IconData icon = Icons.bookmark_add_rounded;
        Color btnColor = color;
        
        if (isInList) {
          switch (status) {
            case 'watching':
              label = 'Viendo';
              icon = Icons.play_circle_outline_rounded;
              btnColor = MiteruColors.brand;
              break;
            case 'completed':
              label = 'Completado';
              icon = Icons.check_circle_outline_rounded;
              btnColor = MiteruColors.success;
              break;
            case 'to_watch':
            default:
              label = 'Por ver';
              icon = Icons.bookmark_added_rounded;
              btnColor = MiteruColors.lineStrong;
              break;
          }
        }
        
        return Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  if (FirebaseService.currentUser == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Ve a la pestaña Perfil para iniciar sesión.'),
                        backgroundColor: MiteruColors.danger,
                      )
                    );
                    return;
                  }
                  _showStatusBottomSheet(context, anime.idMal, status);
                },
                icon: Icon(icon, size: 22),
                label: Text(
                  label, 
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: btnColor,
                  foregroundColor: MiteruColors.ink,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: MiteruColors.ink.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: IconButton(
                icon: const Icon(Icons.checklist_rounded, color: MiteruColors.ink),
                tooltip: 'Rastreador de Episodios',
                onPressed: () => EpisodeTrackerDialog.show(context, anime),
              ),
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
        color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? color.withOpacity(0.5) : Colors.transparent),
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

  Widget _buildStatColumn(IconData icon, Color iconColor, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 28),
        const SizedBox(height: 8),
        Text(
          value, 
          style: const TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.bold, fontSize: 16),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          label, 
          style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 13, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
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
