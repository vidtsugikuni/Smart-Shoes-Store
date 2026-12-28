import 'delivery_constants.dart';

/// Global application constants, order statuses, and presets.
class AppConstants {
  AppConstants._();

  static const String appName = 'Smart Shoe Store';
  static const String tagline = 'Step in Style';

  static const List<String> orderStatuses = [
    'Pending',
    'Processing',
    'Shipping',
    'Delivered',
    'Cancelled',
  ];

  static const List<String> deliveryStatuses = DeliveryConstants.allStatuses;

  static const List<String> defaultSizes = [
    '37',
    '38',
    '39',
    '40',
    '41',
    '42',
    '43',
    '44',
    '45',
  ];

  static const List<String> defaultColors = [
    'Purple',
    'Black',
    'White',
    'Red',
    'Blue',
    'Grey',
    'Green',
    'Orange',
  ];

  static const List<String> categoryIcons = [
    '👟',
    '🏃',
    '🏀',
    '⚽',
    '👞',
    '🥾',
    '⚡',
    '🔥',
  ];

  static const double freeShippingThreshold = 80.0;
  static const double standardDeliveryFee = 5.0;
  static const double discountThreshold = 150.0;
  static const double discountRate = 0.10;
}
