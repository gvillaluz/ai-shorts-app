import 'package:flutter/material.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/smart_media_image.dart';
import '../../domain/models/catalog_models.dart';
import '../../domain/models/local_models.dart';
import '../browse/series_detail_sheet.dart';
import '../downloads/settings_screen.dart';
import '../players/movie_watch_screen.dart';
import '../players/series_watch_screen.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

class DownloadsScreen extends StatelessWidget {
  final AppController controller;

  const DownloadsScreen({super.key, required this.controller});

  MovieItem _offlineMovie(OfflineDownloadRecord rec) {
    return rec.savedMovie ??
        MovieItem(
          id: rec.targetId,
          slug: rec.targetId,
          title: rec.title,
          synopsis: 'Saved offline inside AIFlix.',
          genres: const ['Offline'],
          releaseYear: 0,
          durationSeconds: rec.durationSeconds,
          posterUrl: '',
          backdropUrl: '',
          localPosterPath: rec.localPosterPath,
          hasSubtitles: rec.localSubtitlePath != null,
          width: 1920,
          height: 1080,
          sizeBytes: rec.totalBytes,
          featured: false,
          attribution: const AttributionInfo(
            licenseType: '',
            licenseUrl: '',
            creatorCredit: '',
            sourceUrl: '',
          ),
        );
  }

  Future<void> _playDownloadedRecord(
    BuildContext context,
    OfflineDownloadRecord rec,
  ) async {
    try {
      if (rec.targetKind == MediaTargetKind.movie) {
        final match = _offlineMovie(rec);
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                MovieWatchScreen(controller: controller, movie: match),
          ),
        );
      } else {
        final slug = rec.seriesSlug;
        if (slug != null) {
          final detail = await controller.catalogRepository.fetchSeriesDetail(slug);
          final epIdx = detail.episodes
              .indexWhere((element) => element.id == rec.targetId);
          if (!context.mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SeriesWatchScreen(
                controller: controller,
                seriesDetail: detail,
                initialEpisodeIndex: epIdx >= 0 ? epIdx : 0,
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _resumeWatchProgress(
    BuildContext context,
    WatchProgressRecord item,
  ) async {
    try {
      if (item.targetKind == MediaTargetKind.movie) {
        final download = controller.downloadManager.getRecord(item.targetId);
        if (download != null && download.isReadyOffline) {
          await _playDownloadedRecord(context, download);
          return;
        }
        final movies = controller.catalog.movies;
        MovieItem? movie;
        for (final m in movies) {
          if (m.id == item.targetId) {
            movie = m;
            break;
          }
        }
        if (movie == null) {
          final cached = await controller.localStore.listCachedMovies();
          for (final m in cached) {
            if (m.id == item.targetId) {
              movie = m;
              break;
            }
          }
        }
        if (movie != null && context.mounted) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MovieWatchScreen(
                controller: controller,
                movie: movie!,
              ),
            ),
          );
        }
      } else if (item.seriesSlug != null) {
        final detail = await controller.catalogRepository
            .fetchSeriesDetail(item.seriesSlug!);
        final idx = detail.episodes
            .indexWhere((ep) => ep.id == item.targetId);
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SeriesWatchScreen(
              controller: controller,
              seriesDetail: detail,
              initialEpisodeIndex: idx >= 0 ? idx : 0,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloads = controller.downloadManager.recordsByTargetId.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final usedBytes = controller.downloadManager.totalBytesUsed;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Downloads & Library',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings (Wi-Fi Only & Storage)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: controller),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // Wi-Fi Only & Storage Status Summary Card
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    controller.isOfflineConnection
                        ? Icons.airplanemode_active_rounded
                        : (controller.settings.wifiOnlyDownloads
                            ? Icons.wifi_lock_rounded
                            : Icons.signal_cellular_alt_rounded),
                    color: CinemaColors.cyanBadge,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.isOfflineConnection
                              ? 'Airplane / Offline Mode Active'
                              : (controller.settings.wifiOnlyDownloads
                                  ? 'Smart Downloads: Wi-Fi Only'
                                  : 'Downloads: Wi-Fi & Cellular Enabled'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${downloads.length} saved items · ${Formatters.formatBytes(usedBytes)} in private AIFlix storage',
                          style: const TextStyle(
                            fontSize: 12,
                            color: CinemaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SettingsScreen(controller: controller),
                        ),
                      );
                    },
                    child: const Text('Settings'),
                  ),
                ],
              ),
            ),
          ),

          // Continue Watching Rail
          if (controller.continueWatching.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'CONTINUE WATCHING',
              style: TextStyle(
                color: CinemaColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 128,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.continueWatching.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final prog = controller.continueWatching[idx];
                  return GestureDetector(
                    onTap: () => _resumeWatchProgress(context, prog),
                    child: Container(
                      width: 210,
                      decoration: BoxDecoration(
                        color: CinemaColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CinemaColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                SmartMediaImage(
                                  localPath: prog.localPosterPath,
                                  networkUrl: prog.posterUrl,
                                ),
                                Container(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.play_circle_outline_rounded,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          LinearProgressIndicator(
                            value: prog.fraction,
                            minHeight: 3,
                            backgroundColor: Colors.white12,
                            color: CinemaColors.accent,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              prog.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 22),
          const Text(
            'IN-APP OFFLINE DOWNLOADS',
            style: TextStyle(
              color: CinemaColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),

          if (downloads.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: CinemaColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: CinemaColors.border),
              ),
              child: Column(
                children: [
                  const Icon(Icons.download_for_offline_outlined,
                      size: 46, color: CinemaColors.textMuted),
                  const SizedBox(height: 12),
                  const Text(
                    'No Offline Downloads Yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Save Complete Series or AI Movies to watch offline anytime inside AIFlix—even in Airplane Mode.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CinemaColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: () => controller.setTab(1),
                    child: const Text('Explore Series & Movies'),
                  ),
                ],
              ),
            )
          else
            ...downloads.map(
              (rec) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  leading: SizedBox(
                    width: 56,
                    height: 76,
                    child: SmartMediaImage(
                      localPath: rec.localPosterPath,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  title: Text(
                    rec.seriesTitle != null
                        ? '${rec.seriesTitle} · Ep ${rec.episodeNumber}'
                        : rec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      Text(
                        _statusSubtitle(rec),
                        style: TextStyle(
                          fontSize: 12,
                          color: rec.state == DownloadState.failed
                              ? CinemaColors.accentSoft
                              : CinemaColors.textSecondary,
                        ),
                      ),
                      if (rec.isReadyOffline && rec.targetKind == MediaTargetKind.movie)
                        TextButton(
                          onPressed: () async {
                            final movie = _offlineMovie(rec);
                            await CreditsInfoSheet.show(
                              context,
                              title: movie.title,
                              synopsis: movie.synopsis,
                              genres: movie.genres,
                              releaseYear: movie.releaseYear,
                              attribution: movie.attribution,
                            );
                          },
                          child: const Text('Info & Credits'),
                        ),
                      if (rec.state == DownloadState.downloading ||
                          rec.state == DownloadState.paused) ...[
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: rec.progress > 0 ? rec.progress : null,
                          minHeight: 3,
                          color: CinemaColors.cyanBadge,
                          backgroundColor: Colors.white12,
                        ),
                      ],
                    ],
                  ),
                  trailing: _buildTrailingActions(context, rec),
                  onTap: rec.isReadyOffline
                      ? () => _playDownloadedRecord(context, rec)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _statusSubtitle(OfflineDownloadRecord rec) {
    switch (rec.state) {
      case DownloadState.completed:
        return 'Ready Offline · ${Formatters.formatDuration(rec.durationSeconds)} · ${Formatters.formatBytes(rec.downloadedBytes)}';
      case DownloadState.downloading:
        return 'Downloading ${(rec.progress * 100).toStringAsFixed(0)}% · ${Formatters.formatBytes(rec.downloadedBytes)} / ${Formatters.formatBytes(rec.totalBytes)}';
      case DownloadState.queued:
        return 'Queued for download...';
      case DownloadState.paused:
        return 'Paused at ${Formatters.formatBytes(rec.downloadedBytes)}';
      case DownloadState.failed:
        return rec.errorMessage ?? 'Download interrupted — tap resume';
    }
  }

  Widget _buildTrailingActions(
    BuildContext context,
    OfflineDownloadRecord rec,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (rec.state == DownloadState.completed)
          IconButton(
            tooltip: 'Play Offline',
            onPressed: () => _playDownloadedRecord(context, rec),
            icon: const Icon(Icons.play_circle_fill_rounded,
                color: CinemaColors.accentSoft),
          )
        else if (rec.state == DownloadState.downloading ||
            rec.state == DownloadState.queued)
          IconButton(
            tooltip: 'Pause',
            onPressed: () =>
                controller.downloadManager.pauseDownload(rec.targetId),
            icon: const Icon(Icons.pause_circle_outline_rounded),
          )
        else
          IconButton(
            tooltip: 'Resume Download',
            onPressed: () => handleDownloadActionWithWifiGuard(
              context,
              controller,
              () => controller.downloadManager.resumeDownload(rec.targetId),
            ),
            icon: const Icon(Icons.play_for_work_rounded,
                color: CinemaColors.cyanBadge),
          ),
        IconButton(
          tooltip: 'Delete Offline Copy',
          onPressed: () =>
              controller.downloadManager.deleteDownload(rec.targetId),
          icon: const Icon(Icons.delete_outline_rounded,
              color: CinemaColors.textMuted),
        ),
      ],
    );
  }
}
