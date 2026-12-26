import 'package:flutter/material.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/smart_media_image.dart';
import '../../domain/interfaces/i_download_manager.dart';
import '../../domain/models/catalog_models.dart';
import '../../domain/models/local_models.dart';
import '../downloads/settings_screen.dart';
import '../players/series_watch_screen.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

Future<void> handleDownloadActionWithWifiGuard(
  BuildContext context,
  AppController controller,
  Future<void> Function() action, {
  String? successNotice,
}) async {
  try {
    await action();
    if (context.mounted && successNotice != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successNotice)),
      );
    }
  } on WifiOnlyBlockedException catch (e) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: CinemaColors.surfaceElevated,
        title: const Text('Wi-Fi Only Downloads Enabled'),
        content: Text(
          e.message,
          style: const TextStyle(color: CinemaColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CinemaColors.accent),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: controller),
                ),
              );
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }
}

class SeriesDetailSheet extends StatefulWidget {
  final AppController controller;
  final SeriesSummary seriesSummary;

  const SeriesDetailSheet({
    super.key,
    required this.controller,
    required this.seriesSummary,
  });

  static Future<void> show(
    BuildContext context, {
    required AppController controller,
    required SeriesSummary seriesSummary,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.86,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        builder: (_, scrollController) => SeriesDetailSheet(
          controller: controller,
          seriesSummary: seriesSummary,
        ),
      ),
    );
  }

  @override
  State<SeriesDetailSheet> createState() => _SeriesDetailSheetState();
}

class _SeriesDetailSheetState extends State<SeriesDetailSheet> {
  SeriesDetail? _detail;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.controller.catalogRepository
          .fetchSeriesDetail(widget.seriesSummary.slug);
      if (mounted) {
        setState(() {
          _detail = detail;
          _loading = false;
        });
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final s = _detail?.summary ?? widget.seriesSummary;
        final episodes = _detail?.episodes ?? const [];
        final allDownloaded = episodes.isNotEmpty &&
            episodes.every(
                (ep) => widget.controller.downloadManager.isDownloaded(ep.id));

        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: CinemaColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        height: 144,
                        child: SmartMediaImage(
                          localPath: s.localPosterPath,
                          networkUrl: s.posterUrl,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: CinemaColors.cyanBadge
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'COMPLETE SERIES · ${s.totalEpisodes} EPISODES',
                                style: const TextStyle(
                                  color: CinemaColors.cyanBadge,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: CinemaColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${s.releaseYear} · ${s.genres.join(" • ")}',
                              style: const TextStyle(
                                color: CinemaColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.synopsis,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CinemaColors.textSecondary,
                                fontSize: 13,
                                height: 1.38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: CinemaColors.accent,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _detail == null
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => SeriesWatchScreen(
                                        controller: widget.controller,
                                        seriesDetail: _detail!,
                                        initialEpisodeIndex: 0,
                                      ),
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text(
                            'Play Episode 1',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: const BorderSide(color: CinemaColors.border),
                          ),
                          onPressed: _detail == null || allDownloaded
                              ? null
                              : () => handleDownloadActionWithWifiGuard(
                                    context,
                                    widget.controller,
                                    () => widget.controller.downloadManager
                                        .enqueueCompleteSeriesDownload(
                                            _detail!),
                                    successNotice:
                                        'Queued all ${episodes.length} episodes of ${s.title} for offline viewing.',
                                  ),
                          icon: Icon(
                            allDownloaded
                                ? Icons.download_done_rounded
                                : Icons.download_for_offline_outlined,
                            color: allDownloaded
                                ? CinemaColors.success
                                : CinemaColors.textPrimary,
                          ),
                          label: Text(
                            allDownloaded ? 'Series Saved' : 'Download All',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Info & License Credits',
                        onPressed: () => CreditsInfoSheet.show(
                          context,
                          title: s.title,
                          synopsis: s.synopsis,
                          genres: s.genres,
                          releaseYear: s.releaseYear,
                          attribution: s.attribution,
                        ),
                        icon: const Icon(Icons.info_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'ALL EPISODES',
                    style: TextStyle(
                      color: CinemaColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(
                        child: CircularProgressIndicator(
                            color: CinemaColors.accent),
                      ),
                    )
                  else if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: CinemaColors.accentSoft),
                      ),
                    )
                  else
                    ...List.generate(episodes.length, (idx) {
                      final ep = episodes[idx];
                      final rec =
                          widget.controller.downloadManager.getRecord(ep.id);
                      final watched = widget.controller.completedTargetIds
                          .contains(ep.id);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          leading: SizedBox(
                            width: 52,
                            height: 76,
                            child: SmartMediaImage(
                              localPath:
                                  rec?.localPosterPath ?? ep.localThumbnailPath,
                              networkUrl: ep.thumbnailUrl,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ep.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (watched)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(Icons.check_circle,
                                      size: 16, color: CinemaColors.success),
                                ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${Formatters.formatDuration(ep.durationSeconds)} · ${Formatters.formatBytes(ep.sizeBytes)}${ep.hasSubtitles ? " · CC" : ""}\n${ep.synopsis}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CinemaColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          trailing: _buildEpisodeDownloadButton(ep, rec),
                          onTap: () {
                            Navigator.of(context).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SeriesWatchScreen(
                                  controller: widget.controller,
                                  seriesDetail: _detail!,
                                  initialEpisodeIndex: idx,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEpisodeDownloadButton(
    EpisodeItem ep,
    OfflineDownloadRecord? rec,
  ) {
    if (rec?.state == DownloadState.completed) {
      return const Icon(Icons.download_done_rounded,
          color: CinemaColors.success);
    }
    if (rec?.state == DownloadState.downloading ||
        rec?.state == DownloadState.queued) {
      return SizedBox(
        width: 28,
        height: 28,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: rec!.progress > 0 ? rec.progress : null,
              strokeWidth: 2.4,
              color: CinemaColors.cyanBadge,
            ),
            IconButton(
              padding: EdgeInsets.zero,
              iconSize: 15,
              onPressed: () =>
                  widget.controller.downloadManager.pauseDownload(ep.id),
              icon: const Icon(Icons.pause_rounded),
            ),
          ],
        ),
      );
    }
    return IconButton(
      tooltip: 'Download Episode Offline',
      onPressed: () => handleDownloadActionWithWifiGuard(
        context,
        widget.controller,
        () => widget.controller.downloadManager.enqueueEpisodeDownload(
          series: _detail!.summary,
          episode: ep,
        ),
        successNotice: 'Downloading ${ep.title} for offline playback.',
      ),
      icon: const Icon(Icons.download_outlined),
    );
  }
}
