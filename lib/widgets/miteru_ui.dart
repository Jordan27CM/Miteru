import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/anime_model.dart';
import '../theme/miteru_theme.dart';

// Piezas compartidas del rediseño: tarjeta de anime, cuadrícula, márgenes y encabezados.

const double kContentMaxWidth = 1280;
const double kBpTablet = 640;
const double kBpDesktop = 1024;

/// Margen lateral de página: 16 móvil, 24 tablet, 32 escritorio.
double pagePadding(double width) => width < kBpTablet ? 16 : (width < kBpDesktop ? 24 : 32);

/// Separación entre tarjetas: 12 móvil, 24 desde tablet.
double gridGap(double width) => width < kBpTablet ? 12 : 24;

/// Alto del bloque de texto bajo el póster (gap + título 2 líneas + metadatos).
const double kCardTextHeight = 8 + 38 + 4 + 18;

/// Carruseles horizontales: tarjeta de ancho fijo y alto de la fila que la contiene.
const double kCarouselCardWidth = 140;
const double kCarouselHeight = kCarouselCardWidth * 1.5 + kCardTextHeight;

/// Margen lateral para slivers y listas horizontales: el mismo que ContentWidth (máx. 1280 centrado
/// + pagePadding). [width] es el ancho del área; el margen depende del ancho de pantalla, como en ContentWidth.
double sideInset(double width, {double? screenWidth}) {
  final pad = pagePadding(screenWidth ?? width);
  final content = math.min(width, kContentMaxWidth) - 2 * pad;
  return (width - content) / 2;
}

/// Columnas automáticas: tarjetas de al menos 150px (móvil) o 180px (escritorio), mínimo 2.
SliverGridDelegate animeGridDelegate(double contentWidth, {double? screenWidth}) {
  final screen = screenWidth ?? contentWidth;
  final gap = gridGap(screen);
  final minTile = screen < kBpDesktop ? 150.0 : 180.0;
  final columns = math.max(2, ((contentWidth + gap) / (minTile + gap)).floor());
  final tileWidth = (contentWidth - gap * (columns - 1)) / columns;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    crossAxisSpacing: gap,
    mainAxisSpacing: gap,
    mainAxisExtent: tileWidth * 1.5 + kCardTextHeight,
  );
}

/// AniList da la nota en 0–100; el diseño la muestra en 0–10 con un decimal.
String formatScore(int percent) => (percent / 10).toStringAsFixed(1);

/// Columna de contenido: ocupa el ancho disponible hasta 1280px (centrada) con el margen lateral
/// del tamaño de pantalla. Su contenido empieza siempre a la izquierda, alineado con las cuadrículas.
class ContentWidth extends StatelessWidget {
  final Widget child;
  const ContentWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
        child: SizedBox(
          width: double.infinity,
          child: Padding(padding: EdgeInsets.symmetric(horizontal: pagePadding(width)), child: child),
        ),
      ),
    );
  }
}

/// Título de sección con "Ver todo" opcional.
class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const SectionHeader(this.title, {super.key, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700, color: MiteruColors.ink)),
        ),
        if (onSeeAll != null) TextButton(onPressed: onSeeAll, child: const Text('Ver todo')),
      ],
    );
  }
}

/// Nota con estrella ámbar; sin nota muestra "Sin nota".
class ScoreBadge extends StatelessWidget {
  final int? percent;
  const ScoreBadge(this.percent, {super.key});

  @override
  Widget build(BuildContext context) {
    final has = percent != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: MiteruColors.bg100, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (has) const Icon(Icons.star_rounded, size: 14, color: MiteruColors.score),
          if (has) const SizedBox(width: 4),
          Text(
            has ? formatScore(percent!) : 'Sin nota',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: has ? MiteruColors.score : MiteruColors.inkMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de anime: póster 2:3 con nota (y un badge opcional arriba a la derecha),
/// título de 2 líneas y "año · episodios" debajo.
/// Con [watched] (episodios vistos) muestra una barra de progreso al pie del póster.
class AnimeCard extends StatelessWidget {
  final Anime anime;
  final VoidCallback? onTap;
  final Widget? badge;
  final int? watched;
  const AnimeCard({super.key, required this.anime, this.onTap, this.badge, this.watched});

  @override
  Widget build(BuildContext context) {
    final total = anime.episodes;
    final seen = watched ?? 0;
    final meta = [
      if (anime.seasonYear != null) '${anime.seasonYear}',
      if (seen > 0) total != null ? '$seen/$total ep.' : '$seen ep. vistos' else if (total != null) '$total ep.',
    ].join(' · ');

    return Semantics(
      button: onTap != null,
      label: anime.title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        // Sin recuadro gris al pasar el mouse; el foco de teclado sí se ve.
        hoverColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: MiteruColors.bg200),
                    if (anime.coverImage.isNotEmpty)
                      Image.network(
                        anime.coverImage,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _Initial(anime.title),
                      )
                    else
                      _Initial(anime.title),
                    if (anime.averageScore != null)
                      Positioned(left: 8, bottom: 8, child: ScoreBadge(anime.averageScore)),
                    if (badge != null) Positioned(top: 8, right: 8, child: badge!),
                    if (seen > 0 && total != null && total > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: (seen / total).clamp(0.0, 1.0),
                          minHeight: 4,
                          backgroundColor: MiteruColors.scrim,
                          color: MiteruColors.brand,
                          semanticsLabel: 'Progreso',
                          semanticsValue: '$seen de $total episodios',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              anime.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, height: 19 / 14, fontWeight: FontWeight.w600, color: MiteruColors.ink),
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500, color: MiteruColors.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  final String title;
  const _Initial(this.title);

  @override
  Widget build(BuildContext context) => Center(
        child: Text(
          title.isEmpty ? '?' : title.characters.first,
          style: miteruDisplay(fontSize: 48, color: MiteruColors.lineStrong),
        ),
      );
}
