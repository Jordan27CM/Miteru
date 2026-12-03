import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import 'details_screen.dart';
import 'match_screen.dart';
import '../widgets/miteru_ui.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  
  Timer? _debounce;
  
  List<Anime> _searchResults = [];
  List<String> _searchHistory = [];
  
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _searchSeq = 0;
  int _page = 1;
  
  // Hub Data
  List<Anime> _trendingAnimes = [];
  List<Anime> _topRatedAnimes = [];
  bool _isLoadingHub = true;
  
  // Filters
  final List<String> _selectedGenres = [];
  String? _selectedFormat;
  
  final List<String> _availableGenres = [
    'Action', 'Adventure', 'Comedy', 'Drama', 'Fantasy', 'Horror', 
    'Mecha', 'Music', 'Mystery', 'Psychological', 'Romance', 
    'Sci-Fi', 'Slice of Life', 'Sports', 'Supernatural', 'Thriller'
  ];
  
  final List<String> _availableFormats = ['TV', 'MOVIE', 'OVA', 'ONA', 'SPECIAL'];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadHubData();
    _performSearch(isInitial: true);
    _scrollController.addListener(_onScroll);
  }

  Future<void> _loadHubData() async {
    try {
      final trending = await AniListService.advancedSearchAnime(sort: 'TRENDING_DESC');
      final topRated = await AniListService.advancedSearchAnime(sort: 'SCORE_DESC');
      if (mounted) {
        setState(() {
          _trendingAnimes = trending.take(10).toList();
          _topRatedAnimes = topRated.take(10).toList();
          _isLoadingHub = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingHub = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _searchHistory = prefs.getStringList('search_history') ?? [];
    });
  }

  Future<void> _saveToHistory(String query) async {
    if (query.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    _searchHistory.remove(query);
    _searchHistory.insert(0, query);
    if (_searchHistory.length > 10) _searchHistory = _searchHistory.sublist(0, 10);
    await prefs.setStringList('search_history', _searchHistory);
    setState(() {});
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('search_history');
    setState(() => _searchHistory.clear());
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && !_isLoadingMore && _hasMore && (_searchController.text.isNotEmpty || _hasActiveFilters())) {
        _fetchMore();
      }
    }
  }

  bool _hasActiveFilters() {
    return _selectedGenres.isNotEmpty || _selectedFormat != null;
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch(isInitial: true);
    });
  }

  Future<void> _performSearch({bool isInitial = false}) async {
    final seq = ++_searchSeq;
    if (isInitial) {
      setState(() {
        _isLoading = true;
        _page = 1;
        _searchResults.clear();
        _hasMore = true;
      });
    }

    final query = _searchController.text;
    if (isInitial && query.isNotEmpty) {
      _saveToHistory(query);
    }

    try {
      List<Anime> results;
      
      if (_hasActiveFilters()) {
        results = await AniListService.advancedSearchAnime(
          query: query.isEmpty ? null : query,
          genres: _selectedGenres.isEmpty ? null : _selectedGenres,
          format: _selectedFormat,
          page: _page,
        );
      } else {
        results = await AniListService.advancedSearchAnime(
          query: query,
          page: _page,
        );
      }

      if (!mounted || seq != _searchSeq) return; // llegó tarde: ya hay una búsqueda más nueva
      setState(() {
        if (isInitial) {
          _searchResults = results;
        } else {
          _searchResults.addAll(results);
        }
        
        // Se filtran los animes sin idMal, así que una página corta no significa que sea la última.
        // shortcut: se detiene si una página entera viene sin idMal; usar pageInfo.hasNextPage si pasa.
        if (results.isEmpty) {
          _hasMore = false;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isLoading = false;
        _hasMore = false;
      });
    }
  }

  Future<void> _fetchMore() async {
    setState(() {
      _isLoadingMore = true;
      _page++;
    });
    await _performSearch();
    setState(() {
      _isLoadingMore = false;
    });
  }

  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: MiteruColors.bg100,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Filtros Avanzados', style: TextStyle(color: MiteruColors.ink, fontSize: 20, fontWeight: FontWeight.bold)),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            _selectedGenres.clear();
                            _selectedFormat = null;
                          });
                        },
                        child: const Text('Limpiar', style: TextStyle(color: MiteruColors.danger)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text('Géneros', style: TextStyle(color: MiteruColors.inkMuted, fontSize: 16)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _availableGenres.map((g) {
                          final isSelected = _selectedGenres.contains(g);
                          return FilterChip(
                            label: Text(g),
                            selected: isSelected,
                            selectedColor: MiteruColors.brand.withValues(alpha: 0.3),
                            checkmarkColor: MiteruColors.brand,
                            backgroundColor: MiteruColors.ink.withValues(alpha: 0.05),
                            labelStyle: TextStyle(color: isSelected ? MiteruColors.brand : MiteruColors.inkMuted),
                            side: BorderSide(color: isSelected ? MiteruColors.brand : Colors.white10),
                            onSelected: (bool value) {
                              setModalState(() {
                                if (value) {
                                  _selectedGenres.add(g);
                                } else {
                                  _selectedGenres.remove(g);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Formato', style: TextStyle(color: MiteruColors.inkMuted, fontSize: 16)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: _availableFormats.map((f) {
                      final isSelected = _selectedFormat == f;
                      return ChoiceChip(
                        label: Text(f),
                        selected: isSelected,
                        selectedColor: MiteruColors.brand.withValues(alpha: 0.3),
                        backgroundColor: MiteruColors.ink.withValues(alpha: 0.05),
                        labelStyle: TextStyle(color: isSelected ? MiteruColors.brand : MiteruColors.inkMuted),
                        side: BorderSide(color: isSelected ? MiteruColors.brand : Colors.white10),
                        onSelected: (bool value) {
                          setModalState(() {
                            _selectedFormat = value ? f : null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MiteruColors.brand,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() {});
                        _performSearch(isInitial: true);
                      },
                      child: const Text('Aplicar Filtros', style: TextStyle(color: MiteruColors.ink, fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            );
          }
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: SafeArea(
        child: Column(
          children: [
            // BARRA DE BÚSQUEDA FLOTANTE
            ContentWidth(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: MiteruColors.ink.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: MiteruColors.ink.withValues(alpha: 0.1)),
                      ),
                      child: Row(
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Icon(Icons.search_rounded, color: MiteruColors.inkFaint),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              focusNode: _focusNode,
                              onChanged: _onSearchChanged,
                              style: const TextStyle(color: MiteruColors.ink, fontSize: 16),
                              decoration: const InputDecoration(
                                hintText: 'Buscar animes, géneros...',
                                hintStyle: TextStyle(color: Colors.white30),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close, color: MiteruColors.inkFaint),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                            ),
                          Container(width: 1, height: 24, color: Colors.white24),
                          IconButton(
                            icon: Icon(
                              _hasActiveFilters() ? Icons.filter_alt : Icons.filter_alt_outlined, 
                              color: _hasActiveFilters() ? MiteruColors.brand : MiteruColors.inkFaint
                            ),
                            onPressed: _showFilterModal,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            ContentWidth(child: _buildMatchBanner()),
            const SizedBox(height: 16),

            // CUERPO DE LA PANTALLA
            Expanded(
              child: GestureDetector(
                onPanDown: (_) => FocusScope.of(context).unfocus(),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Acceso a Match (antes botón flotante "Ver Juntos", que tapaba resultados).
  Widget _buildMatchBanner() {
    return Material(
      color: MiteruColors.bg100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: MiteruColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          Navigator.push(context, MaterialPageRoute(builder: (context) => const MatchScreen()));
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: MiteruColors.brandSoft, shape: BoxShape.circle),
                child: const Icon(Icons.group_rounded, color: MiteruColors.brandText),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('¿No saben qué ver?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: MiteruColors.ink)),
                    SizedBox(height: 2),
                    Text('Ver juntos: elijan con Match', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: MiteruColors.inkMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: MiteruColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    bool isDiscovering = _searchController.text.isEmpty && !_hasActiveFilters();

    if (_isLoading && !isDiscovering) {
      return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
    }

    if (!isDiscovering && _searchResults.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 80, color: Colors.white12),
            SizedBox(height: 16),
            Text('No se encontraron resultados', style: TextStyle(color: MiteruColors.inkFaint, fontSize: 16)),
          ],
        ),
      );
    }

    return LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth;
    final inset = sideInset(width, screenWidth: MediaQuery.sizeOf(context).width);
    return CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (isDiscovering)
          SliverToBoxAdapter(
            child: _buildDiscoveryHeader(inset),
          ),
        
        if (isDiscovering)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: 16, bottom: 12),
              child: ContentWidth(child: SectionHeader('Explorar todo')),
            ),
          ),

        SliverPadding(
          padding: EdgeInsets.only(left: inset, right: inset, bottom: 40),
          sliver: SliverGrid(
            gridDelegate: animeGridDelegate(width - 2 * inset, screenWidth: MediaQuery.sizeOf(context).width),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index == _searchResults.length) {
                  return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
                }
                return _buildCard(_searchResults[index]);
              },
              childCount: _searchResults.length + (_hasMore ? 1 : 0),
            ),
          ),
        ),
      ],
    );
    });
  }

  /// [inset]: margen lateral para que las filas horizontales empiecen alineadas con la columna.
  Widget _buildDiscoveryHeader(double inset) {
    if (_isLoadingHub) {
      return const SizedBox(
        height: 300,
        child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
          // Historial
          if (_searchHistory.isNotEmpty) ...[
            ContentWidth(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Búsquedas Recientes', style: TextStyle(color: MiteruColors.ink, fontSize: 18, fontWeight: FontWeight.bold)),
                  TextButton(
                    onPressed: _clearHistory,
                    child: const Text('Borrar', style: TextStyle(color: Colors.white30)),
                  ),
                ],
              ),
            ),
            ContentWidth(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _searchHistory.map((query) {
                  return ActionChip(
                    label: Text(query, style: const TextStyle(color: MiteruColors.inkMuted)),
                    backgroundColor: MiteruColors.ink.withValues(alpha: 0.05),
                    side: BorderSide(color: MiteruColors.ink.withValues(alpha: 0.1)),
                    onPressed: () {
                      _searchController.text = query;
                      _onSearchChanged(query);
                      _performSearch(isInitial: true);
                    },
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 32),
          ],
          
          // Categorías rápidas en un scroll horizontal
          const ContentWidth(child: SectionHeader('Explorar')),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: inset),
              children: [
                _buildSmallCategoryChip('Acción', 'Action', Colors.redAccent),
                _buildSmallCategoryChip('Romance', 'Romance', Colors.pinkAccent),
                _buildSmallCategoryChip('Comedia', 'Comedy', Colors.orangeAccent),
                _buildSmallCategoryChip('Fantasía', 'Fantasy', Colors.deepPurpleAccent),
                _buildSmallCategoryChip('Deportes', 'Sports', Colors.amber),
                _buildSmallCategoryChip('Terror', 'Horror', MiteruColors.inkMuted),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Animes en Tendencia
          if (_trendingAnimes.isNotEmpty) ...[
            const ContentWidth(child: SectionHeader('En Tendencia')),
            const SizedBox(height: 16),
            SizedBox(
              height: kCarouselHeight,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: inset),
                itemCount: _trendingAnimes.length,
                itemBuilder: (context, index) {
                  return _buildHorizontalAnimeCard(_trendingAnimes[index]);
                },
              ),
            ),
            const SizedBox(height: 32),
          ],

          // Mejor Valorados
          if (_topRatedAnimes.isNotEmpty) ...[
            const ContentWidth(child: SectionHeader('Mejor Valorados')),
            const SizedBox(height: 16),
            SizedBox(
              height: kCarouselHeight,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: inset),
                itemCount: _topRatedAnimes.length,
                itemBuilder: (context, index) {
                  return _buildHorizontalAnimeCard(_topRatedAnimes[index]);
                },
              ),
            ),
          ],
        ],
      );
  }

  Widget _buildSmallCategoryChip(String title, String genre, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        backgroundColor: color.withValues(alpha: 0.1),
        side: BorderSide(color: color.withValues(alpha: 0.3)),
        onPressed: () {
          setState(() {
            _searchController.clear();
            _selectedGenres.clear();
            _selectedGenres.add(genre);
          });
          _performSearch(isInitial: true);
        },
      ),
    );
  }

  void _openDetails(Anime anime) {
    FocusScope.of(context).unfocus();
    Navigator.push(context, MaterialPageRoute(
      builder: (context) => DetailsScreen(idMal: anime.idMal, initialHexColor: anime.hexColor),
    ));
  }

  Widget _buildHorizontalAnimeCard(Anime anime) {
    return Container(
      width: kCarouselCardWidth,
      margin: const EdgeInsets.only(right: 12),
      child: _buildCard(anime),
    );
  }

  Widget _buildCard(Anime anime) => AnimeCard(anime: anime, onTap: () => _openDetails(anime));
}
