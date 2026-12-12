import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../core/constants/app_colors.dart';

/// Displays a product or banner image with graceful loading and fallback styling.
class ShoeImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final double borderRadius;
  final double fallbackIconSize;

  const ShoeImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.borderRadius = 14,
    this.fallbackIconSize = 42,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.trim().isEmpty) {
      return _fallback(context);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        fit: fit,
        placeholder: (_, __) => Container(
          color: AppColors.tint(context),
          child: const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => _fallback(context),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.tint(context),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: Icon(
          Icons.directions_run_rounded,
          size: fallbackIconSize,
          color: AppColors.primary.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
