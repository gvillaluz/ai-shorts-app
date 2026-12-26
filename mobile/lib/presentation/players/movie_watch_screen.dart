import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/catalog_models.dart';
import '../browse/series_detail_sheet.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

class MovieWatchScreen extends StatefulWidget {
  final AppController controller;
  final MovieItem movie;

  const MovieWatchScreen({
    super.key,
    required this.controller,
    required this.movie,
  });

  @override
  State<MovieWatchScreen> createState() => _MovieWatchScreenState();
}

class _MovieWatchScreenState extends State<MovieWatchScreen> {
  VideoPlayerController? _player;
  Timer? _overlayTimer;
  Timer? _progressTimer;
  bool _loading = true;
  bool _showControls = true;
  bool _playingOffline = false;
  late bool _subtitlesEnabled;
  String? _resumedBanner;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subtitlesEnabled = widget.controller.settings.subtitlesEnabledByDefault;
    _enterLandscapeCinemaMode();
    WakelockPlus.enable();
    _initMoviePlayback();
  }

  Future<void> _enterLandscapeCinemaMode() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _restorePortraitUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _initMoviePlayback() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final dl = widget.controller.downloadManager.getRecord(widget.movie.id);
      VideoPlayerController controller;
      Future<ClosedCaptionFile>? captionFuture;

      if (!kIsWeb &&
          dl != null &&
          dl.isReadyOffline &&
          File(dl.localVideoPath).existsSync()) {
        _playingOffline = true;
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
        _playingOffline = false;
        final ticket =
            await widget.controller.catalogRepository.requestMediaTicket(
          targetKind: MediaTargetKind.movie,
          targetId: widget.movie.id,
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
      final saved =
          await widget.controller.localStore.getWatchProgress(widget.movie.id);
      if (saved != null && !saved.completed && saved.positionSeconds > 4) {
        final resumeDur = Duration(seconds: saved.positionSeconds);
        await controller.seekTo(resumeDur);
        _resumedBanner =
            'Resumed from ${Formatters.formatClockPosition(resumeDur)}';
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _resumedBanner = null;
            });
          }
        });
      }

      controller.addListener(_onTick);
      await controller.play();
      _scheduleControlsAutoHide();

      _progressTimer?.cancel();
      _progressTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _saveProgress(),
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

  void _onTick() {
    if (mounted) setState(() {});
  }

  void _scheduleControlsAutoHide() {
    _overlayTimer?.cancel();
    _overlayTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_player?.value.isPlaying ?? false)) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _scheduleControlsAutoHide();
    }
  }

  Future<void> _skipSeconds(int deltaSeconds) async {
    final p = _player;
    if (p == null || !p.value.isInitialized) return;
    final target = p.value.position + Duration(seconds: deltaSeconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > p.value.duration ? p.value.duration : target);
    await p.seekTo(clamped);
    _scheduleControlsAutoHide();
  }

  Future<void> _saveProgress() async {
    final p = _player;
    if (p == null || !p.value.isInitialized) return;
    final dl = widget.controller.downloadManager.getRecord(widget.movie.id);
    final dur = p.value.duration.inSeconds > 0
        ? p.value.duration.inSeconds
        : widget.movie.durationSeconds;

    await widget.controller.recordPlaybackProgress(
      targetId: widget.movie.id,
      targetKind: MediaTargetKind.movie,
      title: widget.movie.title,
      posterUrl: widget.movie.backdropUrl.isNotEmpty
          ? widget.movie.backdropUrl
          : widget.movie.posterUrl,
      localPosterPath: dl?.localPosterPath ?? widget.movie.localPosterPath,
      positionSeconds: p.value.position.inSeconds,
      durationSeconds: dur,
    );
  }

  @override
  void dispose() {
    _overlayTimer?.cancel();
    _progressTimer?.cancel();
    _saveProgress();
    _player?.removeListener(_onTick);
    _player?.dispose();
    WakelockPlus.disable();
    _restorePortraitUi();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final p = _player;
    final totalMs = p != null && p.value.isInitialized
        ? p.value.duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = p != null && p.value.isInitialized
        ? p.value.position.inMilliseconds.toDouble().clamp(0.0, totalMs)
        : 0.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (p != null && p.value.isInitialized)
              Center(
                child: AspectRatio(
                  aspectRatio:
                      p.value.aspectRatio > 0 ? p.value.aspectRatio : 16 / 9,
                  child: VideoPlayer(p),
                ),
              ),

            if (_loading)
              const Center(
                child: CircularProgressIndicator(color: CinemaColors.accent),
              )
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline,
                          color: CinemaColors.accentSoft, size: 42),
                      const SizedBox(height: 10),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Back'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            onPressed: _initMoviePlayback,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            if (_subtitlesEnabled &&
                p != null &&
                p.value.caption.text.isNotEmpty)
              Positioned(
                left: 60,
                right: 60,
                bottom: _showControls ? 86 : 26,
                child: ClosedCaption(
                  text: p.value.caption.text,
                  textStyle: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            if (_resumedBanner != null)
              Positioned(
                top: 64,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: CinemaColors.border),
                    ),
                    child: Text(
                      _resumedBanner!,
                      style: const TextStyle(
                          color: CinemaColors.cyanBadge, fontSize: 12),
                    ),
                  ),
                ),
              ),

            if (_showControls && _error == null)
              AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: SafeArea(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Top bar
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.arrow_back_rounded,
                                  color: Colors.white),
                            ),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      movie.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: _playingOffline
                                          ? CinemaColors.cyanBadge
                                              .withValues(alpha: 0.22)
                                          : Colors.white12,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _playingOffline
                                          ? 'OFFLINE PLAYBACK'
                                          : '16:9 CINEMA',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: _playingOffline
                                            ? CinemaColors.cyanBadge
                                            : Colors.white70,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Closed Captions',
                              onPressed: () {
                                setState(() {
                                  _subtitlesEnabled = !_subtitlesEnabled;
                                });
                              },
                              icon: Icon(
                                _subtitlesEnabled
                                    ? Icons.closed_caption_rounded
                                    : Icons.closed_caption_off_outlined,
                                color: _subtitlesEnabled
                                    ? CinemaColors.cyanBadge
                                    : Colors.white70,
                              ),
                            ),
                            ListenableBuilder(
                              listenable: widget.controller,
                              builder: (_, _) {
                                final saved = widget.controller.downloadManager
                                    .isDownloaded(movie.id);
                                return IconButton(
                                  tooltip: saved
                                      ? 'Downloaded Offline'
                                      : 'Download Movie Offline',
                                  onPressed: saved
                                      ? null
                                      : () => handleDownloadActionWithWifiGuard(
                                            context,
                                            widget.controller,
                                            () => widget
                                                .controller.downloadManager
                                                .enqueueMovieDownload(movie),
                                            successNotice:
                                                'Downloading ${movie.title} for offline viewing.',
                                          ),
                                  icon: Icon(
                                    saved
                                        ? Icons.download_done_rounded
                                        : Icons.download_for_offline_outlined,
                                    color: saved
                                        ? CinemaColors.success
                                        : Colors.white,
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Info & Credits',
                              onPressed: () => CreditsInfoSheet.show(
                                context,
                                title: movie.title,
                                synopsis: movie.synopsis,
                                genres: movie.genres,
                                releaseYear: movie.releaseYear,
                                attribution: movie.attribution,
                              ),
                              icon: const Icon(Icons.info_outline_rounded,
                                  color: Colors.white),
                            ),
                          ],
                        ),

                        // Center transport: -10s, Play/Pause, +10s
                        if (p != null && p.value.isInitialized)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                iconSize: 38,
                                onPressed: () => _skipSeconds(-10),
                                icon: const Icon(Icons.replay_10_rounded,
                                    color: Colors.white),
                              ),
                              const SizedBox(width: 28),
                              IconButton(
                                iconSize: 58,
                                onPressed: () {
                                  if (p.value.isPlaying) {
                                    p.pause();
                                  } else {
                                    p.play();
                                    _scheduleControlsAutoHide();
                                  }
                                },
                                icon: Icon(
                                  p.value.isPlaying
                                      ? Icons.pause_circle_filled_rounded
                                      : Icons.play_circle_fill_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 28),
                              IconButton(
                                iconSize: 38,
                                onPressed: () => _skipSeconds(10),
                                icon: const Icon(Icons.forward_10_rounded,
                                    color: Colors.white),
                              ),
                            ],
                          ),

                        // Bottom timeline scrubber
                        if (p != null && p.value.isInitialized)
                          Row(
                            children: [
                              Text(
                                Formatters.formatClockPosition(
                                    p.value.position),
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white70),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: CinemaColors.accent,
                                    inactiveTrackColor: Colors.white24,
                                    thumbColor: CinemaColors.accentSoft,
                                    trackHeight: 3.5,
                                  ),
                                  child: Slider(
                                    min: 0.0,
                                    max: totalMs > 0 ? totalMs : 1.0,
                                    value: currentMs,
                                    onChanged: (val) {
                                      p.seekTo(
                                          Duration(milliseconds: val.round()));
                                      _scheduleControlsAutoHide();
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                Formatters.formatClockPosition(
                                    p.value.duration),
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white70),
                              ),
                            ],
                          )
                        else
                          const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
