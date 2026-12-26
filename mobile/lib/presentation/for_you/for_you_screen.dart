import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/smart_media_image.dart';
import '../../domain/models/catalog_models.dart';
import '../browse/series_detail_sheet.dart';
import '../players/series_watch_screen.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

class ForYouScreen extends StatefulWidget {
  final AppController controller;
  final bool isVisibleTab;

  const ForYouScreen({
    super.key,
    required this.controller,
    required this.isVisibleTab,
  });

  @override
  State<ForYouScreen> createState() => _ForYouScreenState();
}

class _ForYouScreenState extends State<ForYouScreen> {
  final PageController _pageController = PageController();
  int _activeIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _enterSeriesWatch(
    SeriesSummary summary, {
    int startEpisodeIndex = 0,
  }) async {
    try {
      final detail = await widget.controller.catalogRepository
          .fetchSeriesDetail(summary.slug);
      if (!mounted) return;
      final safeIdx =
          startEpisodeIndex.clamp(0, detail.episodes.length - 1);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SeriesWatchScreen(
            controller: widget.controller,
            seriesDetail: detail,
            initialEpisodeIndex: safeIdx,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.controller.discoveryFeed;

    if (widget.controller.isBootstrapping ||
        (widget.controller.isRefreshingCatalog && items.isEmpty)) {
      return const Center(
        child: CircularProgressIndicator(color: CinemaColors.accent),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.live_tv_rounded,
                  size: 52, color: CinemaColors.textMuted),
              const SizedBox(height: 14),
              Text(
                widget.controller.isOfflineConnection
                    ? 'You are offline. Check the Downloads tab to watch your saved Series & Movies.'
                    : 'No Complete Series published yet.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: CinemaColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: CinemaColors.accent),
                onPressed: widget.controller.refreshCatalogAndFeed,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh Feed'),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: items.length,
          onPageChanged: (idx) {
            setState(() {
              _activeIndex = idx;
            });
          },
          itemBuilder: (context, idx) {
            final item = items[idx];
            return _DiscoveryFeedCard(
              key: ValueKey('feed_${item.series.id}'),
              controller: widget.controller,
              item: item,
              shouldPlay: widget.isVisibleTab && idx == _activeIndex,
              onOpenSeriesAtEpisode: (epIdx) =>
                  _enterSeriesWatch(item.series, startEpisodeIndex: epIdx),
              onOpenEpisodeSheet: () => SeriesDetailSheet.show(
                context,
                controller: widget.controller,
                seriesSummary: item.series,
              ),
            );
          },
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Text(
                  'AIFLIX',
                  style: TextStyle(
                    color: CinemaColors.accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                    letterSpacing: 1.8,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Text(
                    'FOR YOU · COMPLETE SERIES',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DiscoveryFeedCard extends StatefulWidget {
  final AppController controller;
  final FeedItem item;
  final bool shouldPlay;
  final void Function(int episodeIndex) onOpenSeriesAtEpisode;
  final VoidCallback onOpenEpisodeSheet;

  const _DiscoveryFeedCard({
    super.key,
    required this.controller,
    required this.item,
    required this.shouldPlay,
    required this.onOpenSeriesAtEpisode,
    required this.onOpenEpisodeSheet,
  });

  @override
  State<_DiscoveryFeedCard> createState() => _DiscoveryFeedCardState();
}

class _DiscoveryFeedCardState extends State<_DiscoveryFeedCard> {
  VideoPlayerController? _player;
  bool _autoAdvanced = false;

  @override
  void initState() {
    super.initState();
    if (widget.shouldPlay) {
      _startPreview();
    }
  }

  @override
  void didUpdateWidget(covariant _DiscoveryFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shouldPlay && !oldWidget.shouldPlay) {
      if (_player == null) {
        _startPreview();
      } else {
        _player!.play();
      }
    } else if (!widget.shouldPlay && oldWidget.shouldPlay) {
      _player?.pause();
    }
  }

  Future<void> _startPreview() async {
    try {
      final ep = widget.item.premiereEpisode;
      final dl = widget.controller.downloadManager.getRecord(ep.id);
      VideoPlayerController controller;

      if (!kIsWeb &&
          dl != null &&
          dl.isReadyOffline &&
          File(dl.localVideoPath).existsSync()) {
        controller = VideoPlayerController.file(File(dl.localVideoPath));
      } else {
        final ticket =
            await widget.controller.catalogRepository.requestMediaTicket(
          targetKind: MediaTargetKind.episode,
          targetId: ep.id,
          isDownload: false,
        );
        controller =
            VideoPlayerController.networkUrl(Uri.parse(ticket.videoUrl));
      }

      await controller.initialize();
      controller.addListener(_onPreviewTick);
      if (widget.shouldPlay) {
        await controller.play();
      }

      if (mounted) {
        setState(() {
          _player = controller;
        });
      } else {
        await controller.dispose();
      }
    } catch (_) {}
  }

  void _onPreviewTick() {
    final p = _player;
    if (p == null || !mounted) return;
    final val = p.value;
    if (val.isInitialized &&
        val.duration.inMilliseconds > 800 &&
        val.position >= val.duration - const Duration(milliseconds: 260) &&
        !_autoAdvanced) {
      _autoAdvanced = true;
      p.pause();
      // Episode 1 finished on For You -> smoothly transition into Episode 2!
      final nextIdx = widget.item.series.totalEpisodes > 1 ? 1 : 0;
      widget.onOpenSeriesAtEpisode(nextIdx);
    }
  }

  @override
  void dispose() {
    _player?.removeListener(_onPreviewTick);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.item.series;
    final ep1 = widget.item.premiereEpisode;
    final p = _player;

    return GestureDetector(
      onTap: () {
        if (p == null || !p.value.isInitialized) return;
        setState(() {
          p.value.isPlaying ? p.pause() : p.play();
        });
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (p != null && p.value.isInitialized)
            Center(
              child: AspectRatio(
                aspectRatio:
                    p.value.aspectRatio > 0 ? p.value.aspectRatio : 9 / 16,
                child: VideoPlayer(p),
              ),
            )
          else
            SmartMediaImage(
              localPath: series.localPosterPath ?? ep1.localThumbnailPath,
              networkUrl:
                  series.posterUrl.isNotEmpty ? series.posterUrl : ep1.thumbnailUrl,
              fit: BoxFit.cover,
            ),

          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.2, 0.62, 1.0],
                colors: [
                  Color(0x99000000),
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xEB000000),
                ],
              ),
            ),
          ),

          // Right action buttons
          Positioned(
            right: 12,
            bottom: 108,
            child: Column(
              children: [
                _actionBubble(
                  icon: Icons.playlist_play_rounded,
                  label: 'Episodes (${series.totalEpisodes})',
                  onTap: widget.onOpenEpisodeSheet,
                ),
                const SizedBox(height: 16),
                _actionBubble(
                  icon: Icons.info_outline_rounded,
                  label: 'Credits',
                  onTap: () => CreditsInfoSheet.show(
                    context,
                    title: series.title,
                    synopsis: series.synopsis,
                    genres: series.genres,
                    releaseYear: series.releaseYear,
                    attribution: series.attribution,
                  ),
                ),
              ],
            ),
          ),

          // Bottom Series details + Watch Full Series CTA
          Positioned(
            left: 16,
            right: 84,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: CinemaColors.cyanBadge.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        'EP 1 OF ${series.totalEpisodes} · COMPLETE',
                        style: const TextStyle(
                          color: CinemaColors.cyanBadge,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ...series.genres.take(2).map(
                          (g) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white12,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              g,
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.white70),
                            ),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  series.title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  series.synopsis,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: CinemaColors.accent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  onPressed: () => widget.onOpenSeriesAtEpisode(0),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    'Watch All ${series.totalEpisodes} Episodes',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBubble({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(icon, color: Colors.white, size: 23),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
