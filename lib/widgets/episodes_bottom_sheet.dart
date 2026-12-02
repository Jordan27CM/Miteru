import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:translator/translator.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';

class EpisodesBottomSheet extends StatefulWidget {
  final int idMal;
  final Anime anime;

  const EpisodesBottomSheet({super.key, required this.idMal, required this.anime});

  @override
  State<EpisodesBottomSheet> createState() => _EpisodesBottomSheetState();
}

class _EpisodesBottomSheetState extends State<EpisodesBottomSheet> {
  final ScrollController _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _episodes = [];
  List<Map<String, dynamic>> _jikanCache = [];
  
  String? _kitsuId;
  int _kitsuOffset = 0;
  int _jikanPage = 1;
  
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      if (!_isLoading && !_isLoadingMore && _hasMore) {
        _fetchMoreEpisodes();
      }
    }
  }

  Future<void> _initData() async {
    final kitsuId = await AniListService.getKitsuId(widget.idMal);
    if (kitsuId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasMore = false;
        });
      }
      return;
    }
    _kitsuId = kitsuId;
    await _fetchMoreEpisodes(isInitial: true);
  }

  Future<void> _fetchMoreEpisodes({bool isInitial = false}) async {
    if (!mounted) return;
    setState(() {
      if (isInitial) _isLoading = true;
      else _isLoadingMore = true;
    });

    try {
      // Si necesitamos más datos de Jikan (cada página trae 100)
      if (_jikanCache.length < _kitsuOffset + 40) {
        final newJikan = await AniListService.fetchJikanEpisodes(widget.idMal, _jikanPage);
        if (newJikan.isNotEmpty) {
          _jikanCache.addAll(newJikan);
          _jikanPage++;
        }
      }

      // Fetch 40 episodios de Kitsu
      final kitsuBatch = await AniListService.fetchKitsuEpisodesBatch(_kitsuId!, _kitsuOffset);
      
      if (kitsuBatch.isEmpty) {
        _hasMore = false;
      } else {
        // Merge
        for (var kEp in kitsuBatch) {
          final match = _jikanCache.firstWhere(
            (jEp) => jEp['number'] == kEp['number'],
            orElse: () => <String, dynamic>{},
          );
          if (match.isNotEmpty) {
            kEp['score'] = match['score'];
            kEp['filler'] = match['filler'];
            kEp['recap'] = match['recap'];
            kEp['aired'] = match['aired'];
            kEp['titleJapanese'] = match['titleJapanese'];
            kEp['titleRomaji'] = match['titleRomaji'];
          }
          _episodes.add(kEp);
        }
        _kitsuOffset += 40;
      }
    } catch (e) {
      _hasMore = false;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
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

  void _showEpisodeDetails(BuildContext context, Map<String, dynamic> ep) {
    showDialog(
      context: context,
      builder: (context) {
        final thumbnailUrl = (ep['thumbnail'] != null && ep['thumbnail'].toString().isNotEmpty) 
            ? ep['thumbnail']! 
            : (widget.anime.bannerImage ?? widget.anime.coverImage);
        
        final airDate = ep['aired'] != null ? DateTime.tryParse(ep['aired']) : null;
        final airDateStr = airDate != null ? '${airDate.day}/${airDate.month}/${airDate.year}' : 'Desconocida';
        
        bool isTranslating = false;
        String currentSynopsis = (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty) 
            ? ep['synopsis'] 
            : 'No hay sinopsis disponible.';

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(20),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: MiteruColors.bg100,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Imagen
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                            child: Image.network(
                              thumbnailUrl,
                              width: double.infinity,
                              height: 200,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Image.network(
                                widget.anime.bannerImage ?? widget.anime.coverImage,
                                width: double.infinity,
                                height: 200,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) => Container(
                                  width: double.infinity,
                                  height: 200,
                                  color: MiteruColors.bg200,
                                  child: const Icon(Icons.broken_image, color: MiteruColors.inkFaint, size: 40),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: IconButton(
                              icon: const Icon(Icons.close, color: MiteruColors.ink, size: 28),
                              style: IconButton.styleFrom(backgroundColor: Colors.black54),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Badges
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (ep['score'] != null) 
                                  _buildBadge(Icons.star, '${ep['score']}', MiteruColors.score),
                                _buildBadge(Icons.access_time, '${ep['length'] ?? widget.anime.duration ?? "??"}m', MiteruColors.inkMuted),
                                _buildBadge(Icons.calendar_today, airDateStr, MiteruColors.inkMuted),
                                if (ep['filler'] == true) 
                                  _buildBadge(Icons.warning_amber_rounded, 'Relleno', MiteruColors.danger),
                                if (ep['recap'] == true) 
                                  _buildBadge(Icons.history, 'Resumen', Colors.orangeAccent),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // Títulos
                            Text(
                              ep['title'] ?? 'Episodio ${ep['number'] ?? ""}',
                              style: const TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            if (ep['titleJapanese'] != null || ep['titleRomaji'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${ep['titleJapanese'] ?? ''} ${ep['titleRomaji'] != null ? '(${ep['titleRomaji']})' : ''}',
                                style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 13, fontStyle: FontStyle.italic),
                              ),
                            ],
                            const SizedBox(height: 16),
                            
                            // Botón Traducir
                            if (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty && ep['isTranslated'] != true)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  icon: isTranslating 
                                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.brand))
                                      : const Icon(Icons.translate, color: MiteruColors.brand, size: 18),
                                  label: Text(isTranslating ? 'Traduciendo...' : 'Traducir', style: const TextStyle(color: MiteruColors.brand)),
                                  style: TextButton.styleFrom(
                                    backgroundColor: MiteruColors.brand.withOpacity(0.1),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: isTranslating ? null : () async {
                                    setStateDialog(() => isTranslating = true);
                                    try {
                                      final translator = GoogleTranslator();
                                      final trans = await translator.translate(currentSynopsis, to: 'es');
                                      setStateDialog(() {
                                        currentSynopsis = trans.text;
                                        ep['synopsis'] = trans.text; // Guardar para no re-traducir
                                        ep['isTranslated'] = true;
                                        isTranslating = false;
                                      });
                                    } catch (_) {
                                      setStateDialog(() => isTranslating = false);
                                    }
                                  },
                                ),
                              ),
                            
                            const SizedBox(height: 8),
                            // Sinopsis
                            Text(
                              currentSynopsis,
                              style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 14, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: MiteruColors.bg000,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Episodios Oficiales', style: TextStyle(color: MiteruColors.ink, fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.close, color: MiteruColors.inkFaint),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          
          // Lista
          Expanded(
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator(color: MiteruColors.brand))
                : _episodes.isEmpty
                    ? const Center(child: Text('No se encontraron episodios.', style: TextStyle(color: MiteruColors.inkFaint)))
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _episodes.length + (_hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _episodes.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)),
                            );
                          }
                          
                          final ep = _episodes[index];
                          final thumbnailUrl = (ep['thumbnail'] != null && ep['thumbnail'].toString().isNotEmpty) 
                              ? ep['thumbnail']! 
                              : (widget.anime.bannerImage ?? widget.anime.coverImage);

                          return GestureDetector(
                            onTap: () => _showEpisodeDetails(context, ep),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 24),
                              color: Colors.transparent,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Miniatura
                                  Stack(
                                    alignment: Alignment.bottomRight,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          thumbnailUrl,
                                          width: 140,
                                          height: 80,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) => Image.network(
                                            widget.anime.bannerImage ?? widget.anime.coverImage,
                                            width: 140, 
                                            height: 80, 
                                            fit: BoxFit.cover,
                                            errorBuilder: (c, e, s) => Container(
                                              width: 140,
                                              height: 80,
                                              color: MiteruColors.bg200,
                                              child: const Icon(Icons.broken_image, color: MiteruColors.inkFaint),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        margin: const EdgeInsets.all(4),
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.black87,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '${ep['length'] ?? widget.anime.duration ?? "??"}m',
                                          style: const TextStyle(color: MiteruColors.ink, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  // Detalles
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ep['title'] ?? 'Episodio ${ep['number'] ?? ""}',
                                          style: const TextStyle(color: MiteruColors.ink, fontSize: 14, fontWeight: FontWeight.bold),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            ep['synopsis'],
                                            style: TextStyle(color: MiteruColors.ink.withOpacity(0.7), fontSize: 12),
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
