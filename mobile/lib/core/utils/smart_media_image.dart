import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/cinema_theme.dart';

class SmartMediaImage extends StatelessWidget {
  final String? localPath;
  final String? networkUrl;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const SmartMediaImage({
    super.key,
    this.localPath,
    this.networkUrl,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (!kIsWeb && localPath != null && localPath!.isNotEmpty && File(localPath!).existsSync()) {
      child = Image.file(
        File(localPath!),
        fit: fit,
        errorBuilder: (_, _, _) => _fallbackPlaceholder(),
      );
    } else if (networkUrl != null && networkUrl!.isNotEmpty) {
      child = Image.network(
        networkUrl!,
        fit: fit,
        loadingBuilder: (context, widget, progress) {
          if (progress == null) return widget;
          return _fallbackPlaceholder(isLoading: true);
        },
        errorBuilder: (_, _, _) => _fallbackPlaceholder(),
      );
    } else {
      child = _fallbackPlaceholder();
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }

  Widget _fallbackPlaceholder({bool isLoading = false}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [CinemaColors.surfaceElevated, CinemaColors.surface],
        ),
      ),
      alignment: Alignment.center,
      child: isLoading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: CinemaColors.accent),
            )
          : const Icon(Icons.movie_filter_outlined, color: CinemaColors.textMuted, size: 32),
    );
  }
}
