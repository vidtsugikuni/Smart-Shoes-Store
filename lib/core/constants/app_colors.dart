import 'package:material_ui/material_ui.dart';

/// Brand and semantic color tokens for Smart Shoe Store.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF6C3EF4);
  static const Color secondary = Color(0xFF8E5CFF);
  static const Color background = Color(0xFFF8F6FF);
  static const Color surface = Colors.white;
  static const Color surfaceTint = Color(0xFFF1EDFF);
  static const Color textPrimary = Color(0xFF1F1836);
  static const Color textSecondary = Color(0xFF6B6580);
  static const Color border = Color(0xFFE7E1F6);

  static const Color darkBackground = Color(0xFF0F0B1E);
  static const Color darkSurface = Color(0xFF19142B);
  static const Color darkSurfaceTint = Color(0xFF261E42);
  static const Color darkTextPrimary = Color(0xFFF4F1FF);
  static const Color darkTextSecondary = Color(0xFFACA4C7);
  static const Color darkBorder = Color(0xFF2E254D);

  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);
  static const Color error = Color(0xFFDC2626);
  static const Color trackingBackground = Color(0xFFF8F9FC);
  static const Color trackingError = Color(0xFFEF4444);
  static const Color sky = Color(0xFF0EA5E9);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFEDE7FF), Color(0xFFF8F6FF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient darkSoftGradient = LinearGradient(
    colors: [Color(0xFF1C1436), darkBackground],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color card(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color tint(BuildContext context) =>
      isDark(context) ? darkSurfaceTint : surfaceTint;

  static Color ink(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color muted(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color outline(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static LinearGradient softBgGradient(BuildContext context) =>
      isDark(context) ? darkSoftGradient : softGradient;

  static Color statusColor(String status) {
    switch (status) {
      case 'Pending':
      case 'Awaiting Verification':
        return warning;
      case 'Confirmed':
      case 'Processing':
      case 'Preparing':
        return info;
      case 'Ready for Pickup':
        return sky;
      case 'Driver Assigned':
      case 'Picked Up':
        return secondary;
      case 'Out for Delivery':
      case 'Shipping':
      case 'On Delivery':
        return primary;
      case 'Delivered':
      case 'Paid':
      case 'Available':
        return success;
      case 'Delivery Failed':
      case 'Returned':
      case 'Cancelled':
      case 'Refunded':
        return trackingError;
      case 'Unpaid':
      case 'Offline':
        return textSecondary;
      default:
        return textSecondary;
    }
  }
}
