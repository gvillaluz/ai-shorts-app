import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/smart_media_image.dart';
import '../../domain/models/catalog_models.dart';
import '../browse/series_detail_sheet.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

class SeriesWatchScreen extends StatefulWidget {
  final AppController controller;
  final SeriesDetail seriesDetail;
  final int initialEpisodeIndex;

  const SeriesWatchScreen({
    super.key,
    required this.controller,
    required this.seriesDetail,
    this.initialEpisodeIndex = 0,
  });

  @override
  State<SeriesWatchScreen> createState() => _SeriesWatchScreenState();
}

class _SeriesWatchScreenState extends State<SeriesWatchScreen> {
  late final PageController _pageController;
  late int _activeIndex;
  late bool _subtitlesEnabled;

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.initialEpisodeIndex.clamp(
      0,
      widget.seriesDetail.episodes.length - 1,
    );
    _subtitlesEnabled = widget.controller.settings.subtitlesEnabledByDefault;
    _pageController = PageController(initialPage: _activeIndex);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _pageController.dispose();
    super.dispose();
  }

  void _goToEpisode(int index) {
    if (index < 0 || index >= widget.seriesDetail.episodes.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _openEpisodesDrawer() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (_, _) {
            final episodes = widget.seriesDetail.episodes;
            final summary = widget.seriesDetail.summary;
            final allSaved = episodes.every(
              (ep) => widget.controller.downloadManager.isDownloaded(ep.id),
            );

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.68,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: CinemaColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  summary.title,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Complete Series · ${episodes.length} Episodes',
                                  style: const TextStyle(
                                    color: CinemaColors.cyanBadge,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: allSaved
                                ? null
                                : () => handleDownloadActionWithWifiGuard(
                                      context,
                                      widget.controller,
                                      () => widget.controller.downloadManager
                                          .enqueueCompleteSeriesDownload(
                                              widget.seriesDetail),
                                      successNotice:
                                          'Queued complete series for offline viewing.',
                                    ),
                            icon: Icon(
                              allSaved
                                  ? Icons.download_done_rounded
                                  : Icons.download_rounded,
                              size: 17,
                            ),
                            label: Text(allSaved ? 'Saved' : 'Download All'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: CinemaColors.border),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: episodes.length,
                        itemBuilder: (_, idx) {
                          final ep = episodes[idx];
                          final isCurrent = idx == _activeIndex;
                          final isWatched = widget
                              .controller.completedTargetIds
                              .contains(ep.id);
                          final isDownloaded = widget.controller.downloadManager
                              .isDownloaded(ep.id);

                          return Card(
                            color: isCurrent
                                ? CinemaColors.accent.withValues(alpha: 0.18)
                                : CinemaColors.surfaceElevated,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isCurrent
                                    ? CinemaColors.accent
                                    : CinemaColors.surface,
                                foregroundColor: Colors.white,
                                child: Text('${ep.episodeNumber}'),
                              ),
                              title: Text(
                                ep.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: isCurrent
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${Formatters.formatDuration(ep.durationSeconds)} · ${Formatters.formatBytes(ep.sizeBytes)}',
                                style: const TextStyle(
                                  color: CinemaColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isWatched)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(Icons.check_circle,
                                          size: 18,
                                          color: CinemaColors.success),
                                    ),
                                  if (isDownloaded)
                                    const Icon(Icons.offline_pin_rounded,
                                        size: 18, color: CinemaColors.cyanBadge)
                                  else
                                    IconButton(
                                      iconSize: 20,
                                      onPressed: () =>
                                          handleDownloadActionWithWifiGuard(
                                        context,
                                        widget.controller,
                                        () => widget.controller.downloadManager
                                            .enqueueEpisodeDownload(
                                          series: summary,
                                          episode: ep,
                                        ),
                                      ),
                                      icon:
                                          const Icon(Icons.download_outlined),
                                    ),
                                ],
                              ),
                              onTap: () {
                                Navigator.of(sheetCtx).pop();
                                _goToEpisode(idx);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final episodes = widget.seriesDetail.episodes;

    return Scaffold(
      backgroundColor: Colors.black,
      body: PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        itemCount: episodes.length,
        onPageChanged: (idx) {
          setState(() {
            _activeIndex = idx;
          });
        },
        itemBuilder: (context, idx) {
          final ep = episodes[idx];
          return _PortraitEpisodeViewport(
            key: ValueKey('ep_view_${ep.id}'),
            controller: widget.controller,
            seriesDetail: widget.seriesDetail,
            episode: ep,
            isActive: idx == _activeIndex,
            hasPrev: idx > 0,
            hasNext: idx < episodes.length - 1,
            subtitlesEnabled: _subtitlesEnabled,
            onToggleSubtitles: () {
              setState(() {
                _subtitlesEnabled = !_subtitlesEnabled;
              });
            },
            onPrevEpisode: () => _goToEpisode(idx - 1),
            onNextEpisode: () => _goToEpisode(idx + 1),
            onOpenEpisodesList: _openEpisodesDrawer,
          );
        },
      ),
    );
  }
}

class _PortraitEpisodeViewport extends StatefulWidget {
  final AppController controller;
  final SeriesDetail seriesDetail;
  final EpisodeItem episode;
  final bool isActive;
  final bool hasPrev;
  final bool hasNext;
  final bool subtitlesEnabled;
  final VoidCallback onToggleSubtitles;
  final VoidCallback onPrevEpisode;
  final VoidCallback onNextEpisode;
  final VoidCallback onOpenEpisodesList;

  const _PortraitEpisodeViewport({
    super.key,
    required this.controller,
    required this.seriesDetail,
    required this.episode,
    required this.isActive,
    required this.hasPrev,
    required this.hasNext,
    required this.subtitlesEnabled,
    required this.onToggleSubtitles,
    required this.onPrevEpisode,
    required this.onNextEpisode,
    required this.onOpenEpisodesList,
  });

  @override
  State<_PortraitEpisodeViewport> createState() =>
      _PortraitEpisodeViewportState();
}

class _PortraitEpisodeViewportState extends State<_PortraitEpisodeViewport> {
  VideoPlayerController? _player;
  Timer? _progressTimer;
  bool _loading = true;
  bool _playingOfflineFile = false;
  bool _didTriggerAutoAdvance = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _initPlayback();
    }
  }

  @override
  void didUpdateWidget(covariant _PortraitEpisodeViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      if (_player == null) {
        _initPlayback();
      } else {
        _player!.play();
      }
    } else if (!widget.isActive && oldWidget.isActive) {
      _player?.pause();
      _persistProgress();
    }
  }

  Future<void> _initPlayback() async {
    setState(() {
      _loading = true;
      _error = null;
      _didTriggerAutoAdvance = false;
    });

    try {
      final dl =
          widget.controller.downloadManager.getRecord(widget.episode.id);
      VideoPlayerController controller;
      Future<ClosedCaptionFile>? captionFuture;

      if (!kIsWeb &&
          dl != null &&
          dl.isReadyOffline &&
          File(dl.localVideoPath).existsSync()) {
        _playingOfflineFile = true;
        if (dl.localSubtitlePath != null &&
            File(dl.localSubtitlePath!).existsSync()) {
          final vtt = await File(dl.localSubtitlePath!).readAsString();
          captionFuture = Future.value(WebVTTCaptionFile(vtt));
        }
        controller = VideoPlayerController.file(
          File(dl.localVideoPath),
          closedCaptionFile: captionFuture,
        );
      } else {
        _playingOfflineFile = false;
        final ticket =
            await widget.controller.catalogRepository.requestMediaTicket(
          targetKind: MediaTargetKind.episode,
          targetId: widget.episode.id,
          isDownload: false,
        );
        if (ticket.subtitleUrl != null && ticket.subtitleUrl!.isNotEmpty) {
          final vtt = await widget.controller.catalogRepository
              .fetchSubtitleText(ticket.subtitleUrl!);
          if (vtt != null && vtt.isNotEmpty) {
            captionFuture = Future.value(WebVTTCaptionFile(vtt));
          }
        }
        controller = VideoPlayerController.networkUrl(
          Uri.parse(ticket.videoUrl),
          closedCaptionFile: captionFuture,
        );
      }

      await controller.initialize();
      final saved = await widget.controller.localStore
          .getWatchProgress(widget.episode.id);
      if (saved != null && !saved.completed && saved.positionSeconds > 2) {
        await controller.seekTo(Duration(seconds: saved.positionSeconds));
      }

      controller.addListener(_onPlayerTick);
      if (widget.isActive) {
        await controller.play();
      }

      _progressTimer?.cancel();
      _progressTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _persistProgress(),
      );

      if (mounted) {
        setState(() {
          _player = controller;
          _loading = false;
        });
      } else {
        await controller.dispose();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _onPlayerTick() {
    final p = _player;
    if (p == null || !mounted) return;
    setState(() {});

    final val = p.value;
    if (val.isInitialized &&
        val.duration.inMilliseconds > 800 &&
        val.position >= val.duration - const Duration(milliseconds: 250) &&
        !_didTriggerAutoAdvance) {
      _didTriggerAutoAdvance = true;
      _persistProgress(forceCompleted: true);
      if (widget.hasNext) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && widget.isActive) {
            widget.onNextEpisode();
          }
        });
      }
    }
  }

  Future<void> _persistProgress({bool forceCompleted = false}) async {
    final p = _player;
    if (p == null || !p.value.isInitialized) return;
    final pos = p.value.position.inSeconds;
    final dur = p.value.duration.inSeconds > 0
        ? p.value.duration.inSeconds
        : widget.episode.durationSeconds;
    final dl = widget.controller.downloadManager.getRecord(widget.episode.id);

    await widget.controller.recordPlaybackProgress(
      targetId: widget.episode.id,
      targetKind: MediaTargetKind.episode,
      title: '${widget.seriesDetail.summary.title} · Ep ${widget.episode.episodeNumber}',
      seriesSlug: widget.seriesDetail.summary.slug,
      episodeNumber: widget.episode.episodeNumber,
      posterUrl: widget.episode.thumbnailUrl,
      localPosterPath: dl?.localPosterPath ?? widget.episode.localThumbnailPath,
      positionSeconds: pos,
      durationSeconds: dur,
      forceCompleted: forceCompleted,
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _persistProgress();
    _player?.removeListener(_onPlayerTick);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.seriesDetail.summary;
    final ep = widget.episode;
    final player = _player;
    final isPaused =
        player != null && player.value.isInitialized && !player.value.isPlaying;

    return GestureDetector(
      onTap: () {
        if (player == null || !player.value.isInitialized) return;
        if (player.value.isPlaying) {
          player.pause();
        } else {
          player.play();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (player != null && player.value.isInitialized)
            Center(
              child: AspectRatio(
                aspectRatio: player.value.aspectRatio > 0
                    ? player.value.aspectRatio
                    : 9 / 16,
                child: VideoPlayer(player),
              ),
            )
          else
            SmartMediaImage(
              localPath: ep.localThumbnailPath,
              networkUrl: ep.thumbnailUrl,
              fit: BoxFit.cover,
            ),

          // Subtle top & bottom cinema vignette for readable controls
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.18, 0.70, 1.0],
                colors: [
                  Color(0xB8000000),
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xDE000000),
                ],
              ),
            ),
          ),

          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: CinemaColors.accent),
            )
          else if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: CinemaColors.accentSoft, size: 42),
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: CinemaColors.textPrimary),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _initPlayback,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (isPaused)
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 48, color: Colors.white),
              ),
            ),

          // Closed captions (.vtt)
          if (widget.subtitlesEnabled &&
              player != null &&
              player.value.caption.text.isNotEmpty)
            Positioned(
              left: 20,
              right: 76,
              bottom: 138,
              child: ClosedCaption(
                text: player.value.caption.text,
                textStyle: const TextStyle(
                  fontSize: 15,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

          // Top navigation bar
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            summary.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                'Episode ${ep.episodeNumber} of ${summary.totalEpisodes}',
                                style: const TextStyle(
                                  color: CinemaColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              if (_playingOfflineFile) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: CinemaColors.cyanBadge
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'OFFLINE',
                                    style: TextStyle(
                                      color: CinemaColors.cyanBadge,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Toggle Closed Captions',
                      onPressed: widget.onToggleSubtitles,
                      icon: Icon(
                        widget.subtitlesEnabled
                            ? Icons.closed_caption_rounded
                            : Icons.closed_caption_off_outlined,
                        color: widget.subtitlesEnabled
                            ? CinemaColors.cyanBadge
                            : Colors.white70,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Info & Credits',
                      onPressed: () => CreditsInfoSheet.show(
                        context,
                        title: summary.title,
                        synopsis: summary.synopsis,
                        genres: summary.genres,
                        releaseYear: summary.releaseYear,
                        attribution: summary.attribution,
                      ),
                      icon: const Icon(Icons.info_outline_rounded,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Right vertical rail: Up/Down episode arrow buttons + Episodes list + Offline Download
          Positioned(
            right: 10,
            bottom: 106,
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (_, _) {
                final downloaded =
                    widget.controller.downloadManager.isDownloaded(ep.id);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _railButton(
                      icon: Icons.keyboard_arrow_up_rounded,
                      label: 'Prev',
                      enabled: widget.hasPrev,
                      onTap: widget.onPrevEpisode,
                    ),
                    const SizedBox(height: 12),
                    _railButton(
                      icon: Icons.keyboard_arrow_down_rounded,
                      label: 'Next',
                      enabled: widget.hasNext,
                      onTap: widget.onNextEpisode,
                    ),
                    const SizedBox(height: 16),
                    _railButton(
                      icon: Icons.playlist_play_rounded,
                      label: '${ep.episodeNumber}/${summary.totalEpisodes}',
                      accent: true,
                      onTap: widget.onOpenEpisodesList,
                    ),
                    const SizedBox(height: 16),
                    _railButton(
                      icon: downloaded
                          ? Icons.download_done_rounded
                          : Icons.download_for_offline_outlined,
                      label: downloaded ? 'Saved' : 'Save',
                      onTap: downloaded
                          ? null
                          : () => handleDownloadActionWithWifiGuard(
                                context,
                                widget.controller,
                                () => widget.controller.downloadManager
                                    .enqueueEpisodeDownload(
                                  series: summary,
                                  episode: ep,
                                ),
                                successNotice:
                                    'Saving ${ep.title} for offline playback.',
                              ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Bottom episode metadata + persistent Episodes button + slim scrub bar
          Positioned(
            left: 14,
            right: 14,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 64),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ep.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        if (ep.synopsis.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            ep.synopsis,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: widget.onOpenEpisodesList,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.view_list_rounded,
                                    size: 16, color: CinemaColors.cyanBadge),
                                const SizedBox(width: 6),
                                Text(
                                  'All Episodes (${ep.episodeNumber} / ${summary.totalEpisodes})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.expand_less_rounded, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (player != null && player.value.isInitialized)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: VideoProgressIndicator(
                        player,
                        allowScrubbing: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        colors: const VideoProgressColors(
                          playedColor: CinemaColors.accent,
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _railButton({
    required IconData icon,
    required String label,
    bool enabled = true,
    bool accent = false,
    VoidCallback? onTap,
  }) {
    final effectiveTap = enabled ? onTap : null;
    return GestureDetector(
      onTap: effectiveTap,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent
                    ? CinemaColors.accent.withValues(alpha: 0.85)
                    : Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 3),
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
      ),
    );
  }
}
