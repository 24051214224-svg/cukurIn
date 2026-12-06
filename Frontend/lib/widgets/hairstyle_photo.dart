import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class HairstylePhoto extends StatelessWidget {
  const HairstylePhoto({
    super.key,
    required this.imageUrl,
    required this.hairstyleName,
    required this.height,
    this.fit = BoxFit.cover,
  });

  final String? imageUrl;
  final String hairstyleName;
  final double height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    return SizedBox(
      width: double.infinity,
      height: height,
      child: url == null || url.isEmpty
          ? _PhotoFallback()
          : Semantics(
              image: true,
              label: 'Foto gaya rambut $hairstyleName',
              child: Image.network(
                url,
                fit: fit,
                errorBuilder: (context, error, stackTrace) =>
                    const _PhotoFallback(error: true),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const _PhotoFallback(loading: true);
                },
              ),
            ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({this.loading = false, this.error = false});

  final bool loading;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.softBlueGrey,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const CircularProgressIndicator(color: AppColors.oceanBlue)
            else
              const Icon(
                Icons.content_cut_rounded,
                size: 36,
                color: AppColors.oceanBlue,
              ),
            const SizedBox(height: 8),
            Text(
              loading
                  ? 'Memuat foto...'
                  : error
                  ? 'Foto tidak dapat dimuat'
                  : 'Foto belum tersedia',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
