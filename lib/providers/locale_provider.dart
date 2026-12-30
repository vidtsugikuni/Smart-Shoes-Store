import 'package:flutter/foundation.dart';

/// Manages English (`en`) and Khmer (`km`) UI language switching.
class LocaleProvider extends ChangeNotifier {
  String _languageCode = 'en';

  String get languageCode => _languageCode;
  bool get isKhmer => _languageCode == 'km';
  String get displayName => isKhmer ? 'ខ្មែរ (Khmer)' : 'English';

  void setLanguage(String code) {
    final normalized = code == 'km' ? 'km' : 'en';
    if (_languageCode == normalized) return;
    _languageCode = normalized;
    notifyListeners();
  }

  void toggleLanguage() {
    setLanguage(isKhmer ? 'en' : 'km');
  }
}
