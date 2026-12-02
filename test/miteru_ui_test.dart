import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/models/anime_model.dart';
import 'package:web_anime/widgets/miteru_ui.dart';

void main() {
  test('formatScore pasa de 0–100 a 0–10 con un decimal', () {
    expect(formatScore(87), '8.7');
    expect(formatScore(90), '9.0');
  });

  test('pagePadding sigue los breakpoints del diseño', () {
    expect(pagePadding(390), 16);
    expect(pagePadding(800), 24);
    expect(pagePadding(1280), 32);
  });

  test('sideInset centra a 1280px en pantallas anchas', () {
    expect(sideInset(390), 16);
    expect(sideInset(1600), (1600 - 1216) / 2);
  });

  test('animeGridDelegate: 2 columnas en móvil, 6 en escritorio de 1216px', () {
    final mobile = animeGridDelegate(358) as SliverGridDelegateWithFixedCrossAxisCount;
    expect(mobile.crossAxisCount, 2);
    expect(mobile.crossAxisSpacing, 12);

    final desktop = animeGridDelegate(1216, screenWidth: 1280) as SliverGridDelegateWithFixedCrossAxisCount;
    expect(desktop.crossAxisCount, 6);
    // Póster 2:3 + texto debajo.
    final tile = (1216 - 24 * 5) / 6;
    expect(desktop.mainAxisExtent, closeTo(tile * 1.5 + kCardTextHeight, 0.01));
  });

  testWidgets('AnimeCard muestra título, metadatos y nota', (tester) async {
    final anime = Anime(idMal: 1, title: 'Frieren', coverImage: '', hexColor: '#000000', seasonYear: 2023, episodes: 28, averageScore: 91);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 160, height: 320, child: AnimeCard(anime: anime))),
    ));
    expect(find.text('Frieren'), findsOneWidget);
    expect(find.text('2023 · 28 ep.'), findsOneWidget);
    expect(find.text('9.1'), findsOneWidget);
  });

  testWidgets('ContentWidth alinea a la izquierda un contenido estrecho', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Column(children: [ContentWidth(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Text('chips')))])),
    ));
    // (1600 - 1280) / 2 de centrado + 32 de margen.
    expect(tester.getTopLeft(find.text('chips')).dx, 192);
  });
}
