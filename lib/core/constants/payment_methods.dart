import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

/// Supported KHQR transfer currencies (ISO 4217: 840 = USD, 116 = KHR).
enum KhqrCurrency { usd, khr }

/// Supported checkout payment methods including Cash On Delivery, ABA Bank, and ACLEDA Bank.
class PaymentMethodOption {
  final String id;
  final String title;
  final String shortCode;
  final String badgeLabel;
  final String subtitle;
  final Color primaryColor;
  final Color accentColor;
  final IconData icon;
  final bool isBankTransfer;
  final String accountName;
  final String accountNumber;
  final String khqrId;

  const PaymentMethodOption({
    required this.id,
    required this.title,
    required this.shortCode,
    this.badgeLabel = '',
    required this.subtitle,
    required this.primaryColor,
    required this.accentColor,
    required this.icon,
    this.isBankTransfer = false,
    this.accountName = 'SMART SHOE STORE',
    this.accountNumber = '',
    this.khqrId = '',
  });

  PaymentMethodOption copyWith({
    String? accountName,
    String? accountNumber,
    String? khqrId,
  }) {
    return PaymentMethodOption(
      id: id,
      title: title,
      shortCode: shortCode,
      badgeLabel: badgeLabel,
      subtitle: subtitle,
      primaryColor: primaryColor,
      accentColor: accentColor,
      icon: icon,
      isBankTransfer: isBankTransfer,
      accountName: accountName ?? this.accountName,
      accountNumber: accountNumber ?? this.accountNumber,
      khqrId: khqrId ?? this.khqrId,
    );
  }
}

/// Configurable store merchant details for ABA Bank and ACLEDA Bank transfers.
class BankPaymentSettings {
  final String abaAccountName;
  final String abaAccountNumber;
  final String abaKhqrId;
  final String acledaAccountName;
  final String acledaAccountNumber;
  final String acledaKhqrId;

  const BankPaymentSettings({
    this.abaAccountName = 'SMART SHOE STORE',
    this.abaAccountNumber = '001 234 567',
    this.abaKhqrId = 'smartshoestore@abaa',
    this.acledaAccountName = 'SMART SHOE STORE',
    this.acledaAccountNumber = '0100 0123 4567 89',
    this.acledaKhqrId = 'smartshoestore@aclb',
  });

  PaymentMethodOption resolve(PaymentMethodOption option) {
    if (option.id == PaymentMethods.aba.id) {
      return option.copyWith(
        accountName: abaAccountName,
        accountNumber: abaAccountNumber,
        khqrId: abaKhqrId,
      );
    }
    if (option.id == PaymentMethods.acleda.id) {
      return option.copyWith(
        accountName: acledaAccountName,
        accountNumber: acledaAccountNumber,
        khqrId: acledaKhqrId,
      );
    }
    return option;
  }

  factory BankPaymentSettings.fromMap(Map<String, dynamic> map) {
    return BankPaymentSettings(
      abaAccountName: (map['abaAccountName'] ?? 'SMART SHOE STORE').toString(),
      abaAccountNumber: (map['abaAccountNumber'] ?? '001 234 567').toString(),
      abaKhqrId: (map['abaKhqrId'] ?? 'smartshoestore@abaa').toString(),
      acledaAccountName:
          (map['acledaAccountName'] ?? 'SMART SHOE STORE').toString(),
      acledaAccountNumber:
          (map['acledaAccountNumber'] ?? '0100 0123 4567 89').toString(),
      acledaKhqrId: (map['acledaKhqrId'] ?? 'smartshoestore@aclb').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'abaAccountName': abaAccountName,
        'abaAccountNumber': abaAccountNumber,
        'abaKhqrId': abaKhqrId,
        'acledaAccountName': acledaAccountName,
        'acledaAccountNumber': acledaAccountNumber,
        'acledaKhqrId': acledaKhqrId,
      };
}

class PaymentMethods {
  PaymentMethods._();

  static const double khrPerUsd = 4100.0;

  static const List<String> paymentStatuses = [
    'Unpaid',
    'Awaiting Verification',
    'Paid',
    'Refunded',
  ];

  static const PaymentMethodOption cod = PaymentMethodOption(
    id: 'cod',
    title: 'Cash On Delivery',
    shortCode: 'COD',
    badgeLabel: 'PAY AT DOOR',
    subtitle: 'Pay with cash when your shoes arrive at your door.',
    primaryColor: AppColors.primary,
    accentColor: AppColors.secondary,
    icon: Icons.money_rounded,
  );

  static const PaymentMethodOption aba = PaymentMethodOption(
    id: 'aba',
    title: 'ABA Bank (KHQR / ABA Pay)',
    shortCode: 'ABA',
    badgeLabel: 'INSTANT KHQR',
    subtitle: 'Instant transfer via ABA Mobile or KHQR scan.',
    primaryColor: Color(0xFF005E7C),
    accentColor: Color(0xFF0086A8),
    icon: Icons.qr_code_2_rounded,
    isBankTransfer: true,
    accountName: 'SMART SHOE STORE',
    accountNumber: '001 234 567',
    khqrId: 'smartshoestore@abaa',
  );

  static const PaymentMethodOption acleda = PaymentMethodOption(
    id: 'acleda',
    title: 'ACLEDA Bank (KHQR / ToanChet)',
    shortCode: 'ACLEDA',
    badgeLabel: 'INSTANT KHQR',
    subtitle: 'Instant transfer via ACLEDA Mobile or KHQR scan.',
    primaryColor: Color(0xFF1B365D),
    accentColor: Color(0xFFC9A227),
    icon: Icons.account_balance_rounded,
    isBankTransfer: true,
    accountName: 'SMART SHOE STORE',
    accountNumber: '0100 0123 4567 89',
    khqrId: 'smartshoestore@aclb',
  );

  static const List<PaymentMethodOption> all = [
    cod,
    aba,
    acleda,
  ];

  static PaymentMethodOption byId(String id) {
    return all.firstWhere((m) => m.id == id, orElse: () => cod);
  }

  /// Converts USD amount to Cambodian Riel rounded to the nearest 100 KHR.
  static int toKhrAmount(double amountUsd) {
    final raw = (amountUsd * khrPerUsd).round();
    if (raw <= 0) return 0;
    return ((raw + 50) ~/ 100) * 100;
  }

  /// Formats a USD amount as Cambodian Riel (e.g. `615,000 ៛`).
  static String formatKhr(double amountUsd) {
    return '${NumberFormat('#,###').format(toKhrAmount(amountUsd))} ៛';
  }

  /// Generates an EMVCo/KHQR-structured string with CRC-16/CCITT-FALSE checksum.
  /// Supports both USD (`53=840`) and KHR (`53=116`).
  static String buildKhqrPayload({
    required PaymentMethodOption method,
    required double amountUsd,
    required String reference,
    KhqrCurrency currency = KhqrCurrency.usd,
  }) {
    String tlv(String tag, String value) {
      final len = value.length.toString().padLeft(2, '0');
      return '$tag$len$value';
    }

    final merchantInfo = tlv('00', method.khqrId);
    final isKhr = currency == KhqrCurrency.khr;
    final currencyCode = isKhr ? '116' : '840';
    final amountStr = isKhr
        ? toKhrAmount(amountUsd).toString()
        : amountUsd.toStringAsFixed(2);
    final additional = tlv('01', reference);
    final body = [
      tlv('00', '01'),
      tlv('01', '12'),
      tlv('29', merchantInfo),
      tlv('52', '5661'),
      tlv('53', currencyCode),
      tlv('54', amountStr),
      tlv('58', 'KH'),
      tlv('59', method.accountName),
      tlv('60', 'Phnom Penh'),
      tlv('62', additional),
      '6304',
    ].join();

    return '$body${_crc16Ccitt(body)}';
  }

  static String _crc16Ccitt(String input) {
    var crc = 0xFFFF;
    for (final unit in input.codeUnits) {
      crc ^= (unit & 0xFF) << 8;
      for (var i = 0; i < 8; i++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }
}
