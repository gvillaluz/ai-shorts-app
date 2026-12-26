import 'package:flutter/material.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/smart_media_image.dart';
import '../../domain/models/catalog_models.dart';
import '../browse/series_detail_sheet.dart';
import '../players/movie_watch_screen.dart';
import '../state/app_controller.dart';
import '../widgets/credits_info_sheet.dart';

class BrowseScreen extends StatefulWidget {
  final AppController controller;

  const BrowseScreen({super.key, required this.controller});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final catalog = c.catalog;
    final heroMovie = catalog.featuredMovies.isNotEmpty
        ? catalog.featuredMovies.first
        : (catalog.movies.isNotEmpty ? catalog.movies.first : null);
    final heroSeries = catalog.featuredSeries.isNotEmpty
        ? catalog.featuredSeries.first
        : (catalog.series.isNotEmpty ? catalog.series.first : null);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text(
              'AIFLIX',
              style: TextStyle(
                color: CinemaColors.accent,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.8,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Browse',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            if (catalog.isOfflineSnapshot)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: CinemaColors.cyanBadge.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.airplanemode_active_rounded,
                        size: 13, color: CinemaColors.cyanBadge),
                    SizedBox(width: 4),
                    Text(
                      'OFFLINE CATALOG',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: CinemaColors.cyanBadge,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: CinemaColors.accent,
        onRefresh: c.refreshCatalogAndFeed,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Search field
            TextField(
              controller: _searchController,
              onSubmitted: (value) =>
                  c.applyBrowseFilters(genre: c.selectedGenre, query: value),
              decoration: InputDecoration(
                hintText: 'Search AI Complete Series or Movies...',
                prefixIcon: const Icon(Icons.search_rounded,
                    color: CinemaColors.textMuted),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          c.applyBrowseFilters(
                              genre: c.selectedGenre, query: '');
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear_rounded, size: 18),
                      ),
                filled: true,
                fillColor: CinemaColors.surfaceElevated,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: CinemaColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: CinemaColors.border),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),

            // Genre filter chips
            if (catalog.genres.isNotEmpty)
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: c.selectedGenre == null,
                        onSelected: (_) => c.applyBrowseFilters(
                          genre: null,
                          query: _searchController.text,
                        ),
                      ),
                    ),
                    ...catalog.genres.map(
                      (genre) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(genre),
                          selected: c.selectedGenre == genre,
                          onSelected: (_) => c.applyBrowseFilters(
                            genre: c.selectedGenre == genre ? null : genre,
                            query: _searchController.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 18),

            // Featured Cinema Spotlight (when unfiltered)
            if (c.selectedGenre == null &&
                c.searchQuery.isEmpty &&
                (heroMovie != null || heroSeries != null)) ...[
              _buildHeroSpotlight(context, heroMovie, heroSeries),
              const SizedBox(height: 24),
            ],

            // Complete Series vertical posters shelf
            _sectionHeader(
              title: 'Complete AI Series (9:16)',
              subtitle: 'Every episode from Ep 1 to Finale unlocked',
            ),
            const SizedBox(height: 12),
            if (catalog.series.isEmpty)
              _emptySectionNote('No matching Complete Series found.')
            else
              SizedBox(
                height: 242,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: catalog.series.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final s = catalog.series[idx];
                    return _SeriesPosterCard(
                      series: s,
                      onTap: () => SeriesDetailSheet.show(
                        context,
                        controller: c,
                        seriesSummary: s,
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 26),

            // AI Movies landscape widescreen cards
            _sectionHeader(
              title: 'AI Movies (16:9 Cinema)',
              subtitle: 'Full landscape films with offline download',
            ),
            const SizedBox(height: 12),
            if (catalog.movies.isEmpty)
              _emptySectionNote('No matching AI Movies found.')
            else
              ...catalog.movies.map(
                (movie) => _MovieLandscapeCard(
                  controller: c,
                  movie: movie,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSpotlight(
    BuildContext context,
    MovieItem? movie,
    SeriesSummary? series,
  ) {
    final isMovie = movie != null;
    final title = isMovie ? movie.title : series!.title;
    final synopsis = isMovie ? movie.synopsis : series!.synopsis;
    final imageUrl = isMovie
        ? (movie.backdropUrl.isNotEmpty ? movie.backdropUrl : movie.posterUrl)
        : series!.posterUrl;
    final localImg =
        isMovie ? movie.localPosterPath : series!.localPosterPath;

    return GestureDetector(
      onTap: () {
        if (isMovie) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MovieWatchScreen(
                controller: widget.controller,
                movie: movie,
              ),
            ),
          );
        } else if (series != null) {
          SeriesDetailSheet.show(
            context,
            controller: widget.controller,
            seriesSummary: series,
          );
        }
      },
      child: Container(
        height: 214,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: CinemaColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SmartMediaImage(
              localPath: localImg,
              networkUrl: imageUrl,
              fit: BoxFit.cover,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x22000000),
                    Color(0xEE000000),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: CinemaColors.accent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isMovie
                          ? 'FEATURED AI MOVIE · 16:9'
                          : 'FEATURED COMPLETE SERIES',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    synopsis,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: CinemaColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12,
            color: CinemaColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _emptySectionNote(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: CinemaColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CinemaColors.border),
      ),
      child: Text(
        message,
        style: const TextStyle(color: CinemaColors.textMuted, fontSize: 13),
      ),
    );
  }
}

class _SeriesPosterCard extends StatelessWidget {
  final SeriesSummary series;
  final VoidCallback onTap;

  const _SeriesPosterCard({required this.series, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SmartMediaImage(
                    localPath: series.localPosterPath,
                    networkUrl: series.posterUrl,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  Positioned(
                    top: 7,
                    left: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color:
                                CinemaColors.cyanBadge.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        '${series.totalEpisodes} EPS',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: CinemaColors.cyanBadge,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              series.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            Text(
              series.genres.take(2).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: CinemaColors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovieLandscapeCard extends StatelessWidget {
  final AppController controller;
  final MovieItem movie;

  const _MovieLandscapeCard({
    required this.controller,
    required this.movie,
  });

  @override
  Widget build(BuildContext context) {
    final downloaded = controller.downloadManager.isDownloaded(movie.id);
    final dlRecord = controller.downloadManager.getRecord(movie.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MovieWatchScreen(
                controller: controller,
                movie: movie,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SmartMediaImage(
                    localPath:
                        dlRecord?.localPosterPath ?? movie.localPosterPath,
                    networkUrl: movie.backdropUrl.isNotEmpty
                        ? movie.backdropUrl
                        : movie.posterUrl,
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${Formatters.formatDuration(movie.durationSeconds)} · 16:9',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white30),
                      ),
                      child: const Icon(Icons.play_arrow_rounded,
                          size: 32, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          movie.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${movie.releaseYear} · ${movie.genres.join(" • ")} · ${Formatters.formatBytes(movie.sizeBytes)}${movie.hasSubtitles ? " · CC" : ""}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: CinemaColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          movie.synopsis,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: CinemaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: downloaded
                        ? 'Downloaded Offline'
                        : 'Download Movie Offline',
                    onPressed: downloaded
                        ? null
                        : () => handleDownloadActionWithWifiGuard(
                              context,
                              controller,
                              () => controller.downloadManager
                                  .enqueueMovieDownload(movie),
                              successNotice:
                                  'Downloading ${movie.title} for offline viewing.',
                            ),
                    icon: Icon(
                      downloaded
                          ? Icons.download_done_rounded
                          : Icons.download_for_offline_outlined,
                      color: downloaded
                          ? CinemaColors.success
                          : CinemaColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Info & License Credits',
                    onPressed: () => CreditsInfoSheet.show(
                      context,
                      title: movie.title,
                      synopsis: movie.synopsis,
                      genres: movie.genres,
                      releaseYear: movie.releaseYear,
                      attribution: movie.attribution,
                    ),
                    icon: const Icon(Icons.info_outline_rounded,
                        color: CinemaColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
