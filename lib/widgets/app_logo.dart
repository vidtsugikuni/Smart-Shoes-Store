import 'package:material_ui/material_ui.dart';
import '../core/constants/app_colors.dart';

/// Displays the official Smart Shoe Store brand logo with rounded corners and graceful fallback.
class AppLogo extends StatelessWidget {
  final double size;
  final double borderRadius;
  final bool showShadow;

  const AppLogo({
    super.key,
    this.size = 78,
    this.borderRadius = 20,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  blurRadius: size * 0.26,
                  offset: Offset(0, size * 0.1),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          'assets/images/app_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            alignment: Alignment.center,
            child: Icon(
              Icons.directions_run_rounded,
              size: size * 0.54,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
