import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import '../services/firebase_service.dart';
import '../widgets/episode_tracker_dialog.dart';
import 'details_screen.dart';
import '../widgets/miteru_ui.dart';

class MyListScreen extends StatefulWidget {
  /// Filtro compartido con Perfil, que lo cambia al tocar un contador.
  final ValueNotifier<String> filter;
  const MyListScreen({super.key, required this.filter});

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen> {
  /// Filtro de estado: 'all', 'watching', 'to_watch' o 'completed'.
  String get _filter => widget.filter.value;

  void _onFilterChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.filter.addListener(_onFilterChanged);
  }

  @override
  void dispose() {
    widget.filter.removeListener(_onFilterChanged);
    super.dispose();
  }

  final _authStream = FirebaseService.authStateChanges;

  // Lista guardada: no se vuelve a pedir al filtrar ni al cambiar el tamaño de la ventana.
  Future<(Map<int, String>, List<Anime>)>? _listFuture;
  String? _listUid;
  Map<int, List<int>> _watched = {};

  Future<(Map<int, String>, List<Anime>)> _loadList() async {
    // Una sola lectura trae la lista y los episodios vistos (para la barra de progreso).
    final (myList, watched) = await FirebaseService.libraryStream().first;
    _watched = watched;
    if (myList.isEmpty) return (myList, <Anime>[]);
    return (myList, await AniListService.getAnimesByIds(myList.keys.toList()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      appBar: AppBar(
        backgroundColor: MiteruColors.bg000,
        elevation: 0,
        // Título dentro de la misma columna que filtros y cuadrícula para que queden alineados.
        titleSpacing: 0,
        title: const ContentWidth(child: Text('Mi Lista', style: TextStyle(color: MiteruColors.ink, fontWeight: FontWeight.bold))),
        centerTitle: false,
      ),
      body: StreamBuilder<User?>(
        stream: _authStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
          }

          final user = snapshot.data;
          if (user == null) {
            return _buildGuestView();
          }

          if (_listUid != user.uid) {
            _listUid = user.uid;
            _listFuture = null;
          }
          return _buildListView();
        },
      ),
    );
  }

  Widget _buildGuestView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.bookmark_outline_rounded, size: 80, color: Colors.white24),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Guarda animes desde su ficha y aparecerán aquí.\nNo necesitas registrarte.',
              textAlign: TextAlign.center,
              style: TextStyle(color: MiteruColors.inkFaint, fontSize: 16, height: 1.4),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Usa el menú para ir a la pestaña Perfil.'))
              );
            },
            icon: const Icon(Icons.person),
            label: const Text('Ir al Perfil'),
            style: ElevatedButton.styleFrom(
              backgroundColor: MiteruColors.brand,
              foregroundColor: MiteruColors.onBrand,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildListView() {
    return FutureBuilder<(Map<int, String>, List<Anime>)>(
      future: _listFuture ??= _loadList(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error al cargar: ${snapshot.error}', style: const TextStyle(color: MiteruColors.ink)));
        }

        final myListMap = snapshot.data!.$1;
        if (myListMap.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox_rounded, size: 80, color: Colors.white24),
                SizedBox(height: 16),
                Text('Aún no tienes animes guardados', style: TextStyle(color: MiteruColors.inkFaint, fontSize: 16)),
              ],
            ),
          );
        }

        final animes = snapshot.data!.$2;
        String statusOf(Anime a) => myListMap[a.idMal] ?? 'to_watch';
        final visible = _filter == 'all' ? animes : animes.where((a) => statusOf(a) == _filter).toList();
        final screenWidth = MediaQuery.sizeOf(context).width;

        return Column(
          children: [
            ContentWidth(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                child: Row(
                  children: [
                    for (final f in const [('all', 'Todos'), ('watching', 'Viendo'), ('to_watch', 'Por ver'), ('completed', 'Completado')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${f.$2} · ${f.$1 == 'all' ? animes.length : animes.where((a) => statusOf(a) == f.$1).length}'),
                          selected: _filter == f.$1,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: _filter == f.$1 ? MiteruColors.brandText : MiteruColors.ink,
                            fontWeight: _filter == f.$1 ? FontWeight.w700 : FontWeight.w500,
                          ),
                          onSelected: (_) => widget.filter.value = f.$1,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ContentWidth(
                child: LayoutBuilder(
                  builder: (context, constraints) => GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 40),
                    gridDelegate: animeGridDelegate(constraints.maxWidth, screenWidth: screenWidth),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final anime = visible[index];
                      return AnimeCard(
                        anime: anime,
                        badge: _buildStatusBadge(statusOf(anime)),
                        watched: _watched[anime.idMal]?.length,
                        onTap: () => Navigator.push(context, MaterialPageRoute(
                          builder: (context) => DetailsScreen(idMal: anime.idMal, initialHexColor: anime.hexColor),
                        )).then((_) => setState(() => _listFuture = null)),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    IconData iconData;
    String text;

    switch (status) {
      case 'watching':
        color = MiteruColors.brandText;
        iconData = Icons.play_circle_outline_rounded;
        text = 'Viendo';
        break;
      case 'completed':
        color = MiteruColors.success;
        iconData = Icons.check_circle_outline_rounded;
        text = 'Completado';
        break;
      case 'to_watch':
      default:
        color = MiteruColors.onScrim;
        iconData = Icons.bookmark_outline_rounded;
        text = 'Por ver';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: MiteruColors.scrim, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, color: color, size: 12),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
