import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/cinema_theme.dart';
import '../../domain/models/catalog_models.dart';

class CreditsInfoSheet extends StatelessWidget {
  final String title;
  final String synopsis;
  final List<String> genres;
  final int releaseYear;
  final AttributionInfo attribution;

  const CreditsInfoSheet({
    super.key,
    required this.title,
    required this.synopsis,
    required this.genres,
    required this.releaseYear,
    required this.attribution,
  });

  static Future<void> showMovie(BuildContext context, MovieItem movie) {
    return show(
      context,
      title: movie.title,
      synopsis: movie.synopsis,
      genres: movie.genres,
      releaseYear: movie.releaseYear,
      attribution: movie.attribution,
    );
  }

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String synopsis,
    required List<String> genres,
    required int releaseYear,
    required AttributionInfo attribution,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreditsInfoSheet(
        title: title,
        synopsis: synopsis,
        genres: genres,
        releaseYear: releaseYear,
        attribution: attribution,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: CinemaColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.verified_outlined,
                    color: CinemaColors.cyanBadge, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: CinemaColors.textPrimary,
                    ),
                  ),
                ),
                if (releaseYear > 0)
                  Text(
                    '$releaseYear',
                    style: const TextStyle(
                      color: CinemaColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (genres.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: genres
                    .map(
                      (g) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: CinemaColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: CinemaColors.border),
                        ),
                        child: Text(
                          g,
                          style: const TextStyle(
                            fontSize: 11,
                            color: CinemaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            const SizedBox(height: 14),
            Text(
              synopsis,
              style: const TextStyle(
                color: CinemaColors.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            const Divider(color: CinemaColors.border),
            const SizedBox(height: 10),
            const Text(
              'CREDITS & LICENSE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: CinemaColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            _infoRow('Creator', attribution.creatorCredit),
            const SizedBox(height: 6),
            _infoRow('License', attribution.licenseType),
            const SizedBox(height: 6),
            _infoRow('License URL', attribution.licenseUrl),
            const SizedBox(height: 6),
            _infoRow('Source', attribution.sourceUrl),
            if (attribution.sourceUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: attribution.sourceUrl));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Source attribution URL copied.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy Source Attribution Link'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
              color: CinemaColors.textMuted,
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.trim().isEmpty ? 'Unavailable offline' : value,
            style: const TextStyle(
              color: CinemaColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
