import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';

/// Lightweight English & Khmer localization dictionary for M3 Shoes Store.
class AppStrings {
  AppStrings._();

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'home': 'Home',
      'categories': 'Categories',
      'cart': 'Cart',
      'orders': 'Orders',
      'profile': 'Profile',
      'wishlist': 'Wishlist',
      'delivery_addresses': 'Delivery Addresses',
      'order_history': 'Order History',
      'saved_favorites': 'Saved Favorites',
      'language': 'Language',
      'dark_mode': 'Dark Mode',
      'help_support': 'Help & Support',
      'logout': 'Logout',
      'size_guide': 'Size Guide',
      'step_delivery': '1. Delivery',
      'step_payment': '2. Payment',
      'step_confirm': '3. Confirm',
      'in_stock_only': 'In Stock Only',
    },
    'km': {
      'home': 'ទំព័រដើម',
      'categories': 'ប្រភេទទំនិញ',
      'cart': 'កន្ត្រកទំនិញ',
      'orders': 'ការបញ្ជាទិញ',
      'profile': 'គណនី',
      'wishlist': 'បញ្ជីចូលចិត្ត',
      'delivery_addresses': 'អាសយដ្ឋានដឹកជញ្ជូន',
      'order_history': 'ប្រវត្តិការបញ្ជាទិញ',
      'saved_favorites': 'ស្បែកជើងដែលចូលចិត្ត',
      'language': 'ភាសា (Language)',
      'dark_mode': 'ផ្ទាំងងងឹត (Dark Mode)',
      'help_support': 'ជំនួយ និងការគាំទ្រ',
      'logout': 'ចាកចេញ',
      'size_guide': 'តារាងទំហំស្បែកជើង',
      'step_delivery': '១. ដឹកជញ្ជូន',
      'step_payment': '២. ទូទាត់ប្រាក់',
      'step_confirm': '៣. បញ្ជាក់',
      'in_stock_only': 'មានក្នុងស្តុកប៉ុណ្ណោះ',
    },
  };

  static String of(BuildContext context, String key) {
    String code = 'en';
    try {
      code = context.watch<LocaleProvider>().languageCode;
    } catch (_) {
      code = 'en';
    }
    return _strings[code]?[key] ?? _strings['en']?[key] ?? key;
  }

  static String translate(String languageCode, String key) {
    return _strings[languageCode]?[key] ?? _strings['en']?[key] ?? key;
  }
}
