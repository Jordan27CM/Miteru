import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/anime_model.dart';
import '../services/firebase_service.dart';
import '../services/anilist_service.dart';
import '../screens/details_screen.dart';
import '../widgets/episodes_modal.dart';

class EpisodeTrackerDialog extends StatefulWidget {
  final Anime anime;

  const EpisodeTrackerDialog({super.key, required this.anime});

  static void show(BuildContext context, Anime anime) {
    showDialog(
      context: context,
      builder: (context) => EpisodeTrackerDialog(anime: anime),
    );
  }

  @override
  State<EpisodeTrackerDialog> createState() => _EpisodeTrackerDialogState();
}

class _EpisodeTrackerDialogState extends State<EpisodeTrackerDialog> {
  Set<int> _localWatched = {};
  bool _initialized = false;
  int? _realEpisodeCount;
  StreamSubscription<List<int>>? _watchedSubscription;
  int _currentOffset = 0;

  @override
  void initState() {
    super.initState();
    _fetchEpisodeCount();
    _watchedSubscription = FirebaseService.getWatchedEpisodesStream(widget.anime.idMal).listen((watchedList) {
      if (mounted) {
        setState(() {
          _localWatched = watchedList.toSet();
          _initialized = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _watchedSubscription?.cancel();
    super.dispose();
  }

  Future<void> _fetchEpisodeCount() async {
    if (widget.anime.episodes != null) return; // Ya tenemos el conteo
    try {
      final kitsuId = await AniListService.getKitsuId(widget.anime.idMal);
      if (kitsuId != null) {
        final res = await http.get(Uri.parse('https://kitsu.io/api/edge/anime/$kitsuId?fields[anime]=episodeCount'));
        if (res.statusCode == 200) {
          final data = json.decode(res.body);
          final count = data['data']?['attributes']?['episodeCount'];
          if (count != null && mounted) {
            setState(() => _realEpisodeCount = count);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _handleEpisodeToggle(int ep, bool currentlyWatched, int? totalEps) async {
    // ACTUALIZACIÓN INMEDIATA (Optimistic UI)
    setState(() {
      if (currentlyWatched) {
        _localWatched.remove(ep);
      } else {
        for (int i = 1; i <= ep; i++) {
          _localWatched.add(i);
        }
      }
    });

    if (currentlyWatched) {
      await FirebaseService.removeWatchedEpisode(widget.anime.idMal, ep);
      if (totalEps != null && ep == totalEps) {
        final list = await FirebaseService.getMyList();
        if (list[widget.anime.idMal] == 'completed') {
          await FirebaseService.addFavorite(widget.anime.idMal, status: 'watching');
        }
      }
    } else {
      await FirebaseService.markEpisodesUpTo(widget.anime.idMal, ep);
      if (totalEps != null && ep == totalEps) {
        await FirebaseService.addFavorite(widget.anime.idMal, status: 'completed');
      } else {
        final list = await FirebaseService.getMyList();
        final currentStatus = list[widget.anime.idMal];
        if (currentStatus != 'watching' && currentStatus != 'completed') {
          await FirebaseService.addFavorite(widget.anime.idMal, status: 'watching');
        }
      }
    }
  }

  List<DropdownMenuItem<int>> _buildArcDropdownItems(int total) {
    List<DropdownMenuItem<int>> items = [];
    for (int i = 0; i < total; i += 40) {
      int end = (i + 40 > total) ? total : i + 40;
      items.add(DropdownMenuItem(
        value: i,
        child: Text('Capítulos ${i + 1} - $end', style: const TextStyle(color: MiteruColors.inkMuted)),
      ));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    bool isNotReleased = widget.anime.status == 'NOT_YET_RELEASED';

    final maxWatched = _localWatched.isEmpty ? 0 : _localWatched.reduce((a, b) => a > b ? a : b);
    int totalEps = widget.anime.episodes ?? _realEpisodeCount ?? (maxWatched < 40 ? 100 : maxWatched + 100);



    return Dialog(
          backgroundColor: MiteruColors.bg100,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Progreso: ${widget.anime.title}',
                    style: const TextStyle(color: MiteruColors.ink, fontSize: 18, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    if (totalEps > 40)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: MiteruColors.ink.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _currentOffset,
                            dropdownColor: MiteruColors.bg100,
                            icon: const Icon(Icons.keyboard_arrow_down, color: MiteruColors.inkMuted),
                            items: _buildArcDropdownItems(totalEps),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _currentOffset = val;
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),


                  if (isNotReleased)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: MiteruColors.danger.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                      child: const Text('Este anime aún no se ha estrenado.', style: TextStyle(color: MiteruColors.danger, fontSize: 13)),
                    )
                  else ...[
                    const Divider(color: Colors.white12),
                    Flexible(
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: (totalEps - _currentOffset) > 40 ? 40 : (totalEps - _currentOffset),
                          itemBuilder: (context, index) {
                            int ep = _currentOffset + index + 1;
                          bool isWatched = _localWatched.contains(ep);

                          String epTitle = 'Capítulo $ep';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: isWatched ? MiteruColors.success.withOpacity(0.1) : MiteruColors.ink.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isWatched ? MiteruColors.success.withOpacity(0.5) : Colors.transparent),
                            ),
                            child: ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              title: Text(
                                epTitle,
                                style: TextStyle(
                                  color: isWatched ? MiteruColors.success : MiteruColors.ink,
                                  fontWeight: isWatched ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 14,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.info_outline_rounded, color: MiteruColors.brand),
                                    tooltip: 'Detalles del capítulo',
                                    onPressed: () {
                                      Navigator.pop(context); // Cerrar tracker
                                      showDialog(
                                        context: context,
                                        builder: (_) => Dialog(
                                          backgroundColor: Colors.transparent,
                                          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 800),
                                            child: EpisodesModal(idMal: widget.anime.idMal, anime: widget.anime, initialEpisode: ep),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      isWatched ? Icons.check_circle_rounded : Icons.circle_outlined,
                                      color: isWatched ? MiteruColors.success : MiteruColors.inkFaint,
                                    ),
                                    onPressed: () => _handleEpisodeToggle(ep, isWatched, widget.anime.episodes),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white12,
                        foregroundColor: MiteruColors.ink,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Cerrar', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
  }
}
