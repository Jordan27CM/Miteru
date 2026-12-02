import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../models/anime_model.dart';
import '../services/anilist_service.dart';
import 'details_screen.dart';
import '../widgets/miteru_ui.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Se piden una sola vez: build se repite al cambiar el tamaño de la ventana.
  late final Future<List<Anime>> _topAiring = AniListService.getTopAiringAnime();
  late final Future<List<Anime>> _trending = AniListService.getTrendingAnime();

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: MiteruColors.bg000,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            FutureBuilder<List<Anime>>(
              future: _topAiring,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(height: 250, child: Center(child: CircularProgressIndicator(color: MiteruColors.brand)));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const SizedBox();
                }

                return _buildCarousel(context, snapshot.data!);
              },
            ),
            
            const SizedBox(height: 24),
            const ContentWidth(child: SectionHeader('Tendencias actuales')),
            const SizedBox(height: 12),

            FutureBuilder<List<Anime>>(
              future: _trending,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No se encontraron animes.', style: TextStyle(color: MiteruColors.ink)));
                }

                return ContentWidth(
                  child: LayoutBuilder(
                    builder: (context, constraints) => GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: animeGridDelegate(constraints.maxWidth, screenWidth: screenWidth),
                      itemCount: snapshot.data!.length,
                      itemBuilder: (context, index) {
                        final anime = snapshot.data![index];
                        return AnimeCard(
                          anime: anime,
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (context) => DetailsScreen(idMal: anime.idMal, initialHexColor: anime.hexColor),
                          )),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildCarousel(BuildContext context, List<Anime> animes) {
    return CarouselSlider(
      options: CarouselOptions(
        height: 220.0,
        autoPlay: true,
        enlargeCenterPage: true,
        autoPlayInterval: const Duration(seconds: 4),
        viewportFraction: 0.85,
      ),
      items: animes.map((anime) {
        final imageToUse = anime.bannerImage ?? anime.coverImage;

        return GestureDetector(
          onTap: () {
            Navigator.push(context, MaterialPageRoute(
              builder: (context) => DetailsScreen(idMal: anime.idMal, initialHexColor: anime.hexColor),
            ));
          },
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 10.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: MiteruColors.bg200),
                  Image.network(imageToUse, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
                  // Velo oscuro (scrim) bajo el texto, sin degradado de color.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      color: MiteruColors.scrim,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: MiteruColors.brandSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('TOP EN EMISIÓN', style: TextStyle(color: MiteruColors.brandText, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.66)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            anime.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: miteruDisplay(fontSize: 22, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
