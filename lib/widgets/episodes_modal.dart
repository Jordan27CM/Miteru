import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'dart:async';
import 'package:translator/translator.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import '../services/firebase_service.dart';

class EpisodesModal extends StatefulWidget {
  final int idMal;
  final Anime anime;
  final int? initialEpisode;

  const EpisodesModal({super.key, required this.idMal, required this.anime, this.initialEpisode});

  @override
  State<EpisodesModal> createState() => _EpisodesModalState();
}

class _EpisodesModalState extends State<EpisodesModal> {
  final ScrollController _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _episodes = [];
  Map<int, Map<String, dynamic>> _jikanCache = {};
  Set<int> _fetchedJikanPages = {};
  Set<int> _watchedEpisodes = {};
  StreamSubscription<List<int>>? _watchedSub;
  
  String? _kitsuId;
  int _kitsuOffset = 0;
  int _currentArcOffset = 0;
  
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  int? _selectedEpIndex;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _watchedSub = FirebaseService.getWatchedEpisodesStream(widget.idMal).listen((watched) {
      if (mounted) setState(() => _watchedEpisodes = watched.toSet());
    });
    
    if (widget.initialEpisode != null) {
      _currentArcOffset = ((widget.initialEpisode! - 1) ~/ 40) * 40;
      _kitsuOffset = _currentArcOffset;
    }
    
    _initData();
  }

  @override
  void dispose() {
    _watchedSub?.cancel();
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
      int neededJikanPage1 = (_kitsuOffset ~/ 100) + 1;
      int neededJikanPage2 = ((_kitsuOffset + 39) ~/ 100) + 1;

      for (int page in {neededJikanPage1, neededJikanPage2}) {
        if (!_fetchedJikanPages.contains(page)) {
          final newJikan = await AniListService.fetchJikanEpisodes(widget.idMal, page);
          for (var ep in newJikan) {
            _jikanCache[ep['number']] = ep;
          }
          _fetchedJikanPages.add(page);
        }
      }

      final kitsuBatch = await AniListService.fetchKitsuEpisodesBatch(_kitsuId!, _kitsuOffset);
      
      if (kitsuBatch.isEmpty) {
        _hasMore = false;
      } else {
        for (var kEp in kitsuBatch) {
          final epNumber = kEp['number'] as int;
          final match = _jikanCache[epNumber];
          
          if (match != null) {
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
        
        if (isInitial && _episodes.isNotEmpty) {
          if (widget.initialEpisode != null) {
            int idx = _episodes.indexWhere((ep) => ep['number'] == widget.initialEpisode);
            _selectedEpIndex = idx != -1 ? idx : 0;
          } else {
            _selectedEpIndex = 0;
          }
        }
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

  Future<void> _toggleWatched(int epNumber) async {
    final isWatched = _watchedEpisodes.contains(epNumber);
    setState(() {
      if (isWatched) {
        _watchedEpisodes.remove(epNumber);
      } else {
        for (int i = 1; i <= epNumber; i++) {
          _watchedEpisodes.add(i);
        }
      }
    });
    
    try {
      final totalEps = widget.anime.episodes;
      if (isWatched) {
        await FirebaseService.removeWatchedEpisode(widget.idMal, epNumber);
        if (totalEps != null && epNumber == totalEps) {
          final list = await FirebaseService.getMyList();
          if (list[widget.idMal] == 'completed') {
            await FirebaseService.addFavorite(widget.idMal, status: 'watching');
          }
        }
      } else {
        await FirebaseService.markEpisodesUpTo(widget.idMal, epNumber);
        if (totalEps != null && epNumber == totalEps) {
          await FirebaseService.addFavorite(widget.idMal, status: 'completed');
        } else {
          final list = await FirebaseService.getMyList();
          final currentStatus = list[widget.idMal];
          if (currentStatus != 'watching' && currentStatus != 'completed') {
            await FirebaseService.addFavorite(widget.idMal, status: 'watching');
          }
        }
      }
    } catch (e) {
      setState(() {
        if (isWatched) _watchedEpisodes.add(epNumber);
        else _watchedEpisodes.remove(epNumber);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString(), style: const TextStyle(color: MiteruColors.ink)),
          backgroundColor: MiteruColors.danger,
        ));
      }
    }
  }

  void _onArcSelected(int? offset) {
    if (offset == null || _currentArcOffset == offset) return;
    setState(() {
      _currentArcOffset = offset;
      _kitsuOffset = offset;
      _episodes.clear();
      _hasMore = true;
      _selectedEpIndex = null;
    });
    _fetchMoreEpisodes(isInitial: true);
  }

  List<DropdownMenuItem<int>> _buildArcDropdownItems() {
    List<DropdownMenuItem<int>> items = [];
    final total = widget.anime.episodes ?? 1000; 
    for (int i = 0; i < total; i += 40) {
      int end = (i + 40 > total) && widget.anime.episodes != null ? total : i + 40;
      items.add(DropdownMenuItem(
        value: i,
        child: Text('Episodios ${i + 1} - $end', style: const TextStyle(color: MiteruColors.inkMuted)),
      ));
    }
    return items;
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

  void _translateSynopsis(int index) async {
    final ep = _episodes[index];
    if (ep['synopsis'] == null || ep['synopsis'].isEmpty) return;
    
    setState(() {
      ep['isTranslating'] = true;
    });

    try {
      final translator = GoogleTranslator();
      final trans = await translator.translate(ep['synopsis'], to: 'es');
      setState(() {
        ep['synopsis'] = trans.text;
        ep['isTranslated'] = true;
        ep['isTranslating'] = false;
      });
    } catch (_) {
      setState(() {
        ep['isTranslating'] = false;
      });
    }
  }

  Widget _buildEpisodeDetails(int index) {
    final ep = _episodes[index];
    final thumbnailUrl = (ep['thumbnail'] != null && ep['thumbnail'].toString().isNotEmpty) 
        ? ep['thumbnail']! 
        : (widget.anime.bannerImage ?? widget.anime.coverImage);
    
    final airDate = ep['aired'] != null ? DateTime.tryParse(ep['aired']) : null;
    final airDateStr = airDate != null ? '${airDate.day}/${airDate.month}/${airDate.year}' : 'Desconocida';
    
    final isTranslating = ep['isTranslating'] == true;
    final isTranslated = ep['isTranslated'] == true;
    final synopsis = (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty) 
        ? ep['synopsis'] 
        : 'No hay sinopsis disponible.';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Imagen en grande
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.network(
              thumbnailUrl,
              width: double.infinity,
              height: 250,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Image.network(
                widget.anime.bannerImage ?? widget.anime.coverImage,
                width: double.infinity,
                height: 250,
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => Container(
                  width: double.infinity,
                  height: 250,
                  color: MiteruColors.bg200,
                  child: const Icon(Icons.broken_image, color: MiteruColors.inkFaint, size: 40),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          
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
            style: const TextStyle(color: MiteruColors.ink, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          if (ep['titleJapanese'] != null || ep['titleRomaji'] != null) ...[
            const SizedBox(height: 6),
            Text(
              '${ep['titleJapanese'] ?? ''} ${ep['titleRomaji'] != null ? '(${ep['titleRomaji']})' : ''}',
              style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 14, fontStyle: FontStyle.italic),
            ),
          ],
          
          const SizedBox(height: 24),
          
          // Row Traducción y Título Sinopsis
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Sinopsis', style: TextStyle(color: MiteruColors.ink, fontSize: 18, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  if (ep['number'] != null)
                    TextButton.icon(
                      icon: Icon(_watchedEpisodes.contains(ep['number']) ? Icons.check_circle : Icons.radio_button_unchecked, 
                          color: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success : MiteruColors.inkMuted, size: 16),
                      label: Text(_watchedEpisodes.contains(ep['number']) ? 'Visto' : 'Marcar Visto', 
                          style: TextStyle(color: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success : MiteruColors.inkMuted)),
                      style: TextButton.styleFrom(
                        backgroundColor: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success.withOpacity(0.1) : Colors.white10,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _toggleWatched(ep['number']),
                    ),
                  const SizedBox(width: 8),
                  if (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty && !isTranslated)
                    TextButton.icon(
                      icon: isTranslating 
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.brand))
                          : const Icon(Icons.translate, color: MiteruColors.brand, size: 16),
                      label: Text(isTranslating ? 'Traduciendo...' : 'Traducir al Español', style: const TextStyle(color: MiteruColors.brand)),
                      style: TextButton.styleFrom(
                        backgroundColor: MiteruColors.brand.withOpacity(0.1),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: isTranslating ? null : () => _translateSynopsis(index),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Texto Sinopsis
          Text(
            synopsis,
            style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 15, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      itemCount: _episodes.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _episodes.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)),
          );
        }
        
        final ep = _episodes[index];
        final isSelected = _selectedEpIndex == index;
        final thumbnailUrl = (ep['thumbnail'] != null && ep['thumbnail'].toString().isNotEmpty) 
            ? ep['thumbnail']! 
            : (widget.anime.bannerImage ?? widget.anime.coverImage);

        return Card(
          color: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isSelected ? MiteruColors.brand.withOpacity(0.5) : Colors.white10),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              onExpansionChanged: (expanded) {
                if (expanded) setState(() => _selectedEpIndex = index);
              },
              tilePadding: const EdgeInsets.all(8),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  thumbnailUrl,
                  width: 100,
                  height: 60,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => Image.network(
                    widget.anime.bannerImage ?? widget.anime.coverImage,
                    width: 100,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 100, 
                      height: 60, 
                      color: MiteruColors.bg200,
                      child: const Icon(Icons.broken_image, color: MiteruColors.inkFaint, size: 16),
                    ),
                  ),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      ep['title'] ?? 'Episodio ${ep['number'] ?? ""}',
                      style: TextStyle(
                        color: _watchedEpisodes.contains(ep['number']) ? MiteruColors.inkFaint : MiteruColors.ink, 
                        fontSize: 14, fontWeight: FontWeight.bold
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_watchedEpisodes.contains(ep['number'])) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.check_circle, color: MiteruColors.success, size: 16),
                  ]
                ],
              ),
              subtitle: Text(
                '${ep['length'] ?? "??"} min',
                style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 12),
              ),
              children: [
                Container(
                  color: Colors.black12,
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (ep['score'] != null) 
                            _buildBadge(Icons.star, '${ep['score']}', MiteruColors.score),
                          if (ep['filler'] == true) 
                            _buildBadge(Icons.warning_amber_rounded, 'Relleno', MiteruColors.danger),
                          if (ep['recap'] == true) 
                            _buildBadge(Icons.history, 'Resumen', Colors.orangeAccent),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (ep['number'] != null)
                            TextButton.icon(
                              icon: Icon(_watchedEpisodes.contains(ep['number']) ? Icons.check_circle : Icons.radio_button_unchecked, 
                                  color: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success : MiteruColors.inkMuted, size: 14),
                              label: Text(_watchedEpisodes.contains(ep['number']) ? 'Visto' : 'Marcar Visto', 
                                  style: TextStyle(color: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success : MiteruColors.inkMuted, fontSize: 12)),
                              style: TextButton.styleFrom(backgroundColor: _watchedEpisodes.contains(ep['number']) ? MiteruColors.success.withOpacity(0.1) : Colors.white10),
                              onPressed: () => _toggleWatched(ep['number']),
                            ),
                          if (ep['synopsis'] != null && ep['synopsis'].toString().isNotEmpty && ep['isTranslated'] != true)
                            TextButton.icon(
                              icon: ep['isTranslating'] == true
                                  ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.brand))
                                  : const Icon(Icons.translate, color: MiteruColors.brand, size: 14),
                              label: Text(ep['isTranslating'] == true ? 'Traduciendo...' : 'Traducir', style: const TextStyle(color: MiteruColors.brand, fontSize: 12)),
                              style: TextButton.styleFrom(backgroundColor: MiteruColors.brand.withOpacity(0.1)),
                              onPressed: ep['isTranslating'] == true ? null : () => _translateSynopsis(index),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ep['synopsis'] ?? 'No hay sinopsis',
                        style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 13, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopList() {
    return ListView.builder(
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
        final isSelected = _selectedEpIndex == index;
        final thumbnailUrl = (ep['thumbnail'] != null && ep['thumbnail'].toString().isNotEmpty) 
            ? ep['thumbnail']! 
            : (widget.anime.bannerImage ?? widget.anime.coverImage);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() => _selectedEpIndex = index);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? MiteruColors.ink.withOpacity(0.08) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isSelected ? Colors.white24 : Colors.transparent),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      thumbnailUrl,
                      width: 120,
                      height: 68,
                      fit: BoxFit.cover,
                      errorBuilder: (c, e, s) => Image.network(
                        widget.anime.bannerImage ?? widget.anime.coverImage,
                        width: 120,
                        height: 68,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120, 
                          height: 68, 
                          color: MiteruColors.bg200,
                          child: const Icon(Icons.broken_image, color: MiteruColors.inkFaint, size: 20),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ep['title'] ?? 'Episodio ${ep['number'] ?? ""}',
                                style: TextStyle(
                                  color: isSelected 
                                      ? MiteruColors.ink 
                                      : (_watchedEpisodes.contains(ep['number']) ? Colors.white30 : MiteruColors.inkMuted), 
                                  fontSize: 14, 
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_watchedEpisodes.contains(ep['number'])) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.check_circle, color: MiteruColors.success, size: 14),
                            ]
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text('${ep['length'] ?? "??"}m', style: const TextStyle(color: MiteruColors.inkFaint, fontSize: 12)),
                            if (ep['filler'] == true) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.warning_amber_rounded, color: MiteruColors.danger, size: 12),
                              const SizedBox(width: 2),
                              const Text('Relleno', style: TextStyle(color: MiteruColors.danger, fontSize: 10)),
                            ],
                          ],
                        ),
                      ],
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 768;

        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: MiteruColors.bg000.withOpacity(0.85),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: MiteruColors.ink.withOpacity(0.1), width: 1.5),
              ),
              child: Column(
                children: [
                  // HEADER
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: MiteruColors.ink.withOpacity(0.1))),
                      gradient: LinearGradient(
                        colors: [MiteruColors.ink.withOpacity(0.05), Colors.transparent],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.video_library_rounded, color: MiteruColors.ink, size: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Episodios: ${widget.anime.title}', 
                                  style: const TextStyle(color: MiteruColors.ink, fontSize: 18, fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: MiteruColors.ink.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: _currentArcOffset,
                                    dropdownColor: MiteruColors.bg100,
                                    icon: const Icon(Icons.keyboard_arrow_down, color: MiteruColors.inkMuted),
                                    items: _buildArcDropdownItems(),
                                    onChanged: _onArcSelected,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: MiteruColors.inkMuted),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  
                  // BODY
                  Expanded(
                    child: _isLoading 
                        ? const Center(child: CircularProgressIndicator(color: MiteruColors.brand))
                        : _episodes.isEmpty
                            ? const Center(child: Text('No se encontraron episodios oficiales.', style: TextStyle(color: MiteruColors.inkFaint)))
                            : isDesktop
                                ? Row(
                                    children: [
                                      // PANEL IZQUIERDO (Lista)
                                      Expanded(
                                        flex: 2,
                                        child: _buildDesktopList(),
                                      ),
                                      // DIVISOR
                                      Container(width: 1, color: MiteruColors.ink.withOpacity(0.1)),
                                      // PANEL DERECHO (Detalles)
                                      Expanded(
                                        flex: 3,
                                        child: _selectedEpIndex != null 
                                            ? _buildEpisodeDetails(_selectedEpIndex!)
                                            : const Center(child: Text('Selecciona un episodio', style: TextStyle(color: MiteruColors.inkFaint))),
                                      ),
                                    ],
                                  )
                                : _buildMobileList(),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    );
  }
}
