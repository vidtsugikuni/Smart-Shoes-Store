import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/theme_provider.dart';

/// Compact icon button that toggles between Light and Dark mode when ThemeProvider is mounted.
class ThemeToggleButton extends StatelessWidget {
  final bool tonal;

  const ThemeToggleButton({super.key, this.tonal = false});

  @override
  Widget build(BuildContext context) {
    ThemeProvider? themeProvider;
    try {
      themeProvider = context.watch<ThemeProvider>();
    } catch (_) {
      return const SizedBox.shrink();
    }

    final isDark = themeProvider.isDark || AppColors.isDark(context);
    final icon = Icon(
      isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
    );
    final tooltip = isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode';

    if (tonal) {
      return IconButton.filledTonal(
        onPressed: themeProvider.toggle,
        tooltip: tooltip,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.tint(context),
          foregroundColor: AppColors.primary,
        ),
        icon: icon,
      );
    }

    return IconButton(
      onPressed: themeProvider.toggle,
      tooltip: tooltip,
      icon: icon,
    );
  }
}
