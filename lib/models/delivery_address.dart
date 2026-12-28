import '../core/constants/delivery_constants.dart';

/// Saved customer delivery address stored in `users/{uid}/addresses/{addressId}`.
/// Supports Cambodian address hierarchy (Province/City, Khan/District, Sangkat/Commune,
/// Village, Street, House) and Khmer Unicode text alongside optional map coordinates.
class DeliveryAddress {
  final String id;
  final String fullName;
  final String phone;
  final String province;
  final String district;
  final String commune;
  final String village;
  final String streetNumber;
  final String houseNumber;
  final String instructions;
  final double? latitude;
  final double? longitude;
  final String zoneId;
  final bool isDefault;
  final DateTime updatedAt;

  DeliveryAddress({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.province,
    this.district = '',
    this.commune = '',
    this.village = '',
    this.streetNumber = '',
    this.houseNumber = '',
    this.instructions = '',
    this.latitude,
    this.longitude,
    String? zoneId,
    this.isDefault = false,
    DateTime? updatedAt,
  })  : zoneId = (zoneId != null && zoneId.trim().isNotEmpty)
            ? zoneId.trim()
            : DeliveryConstants.resolveZoneIdForProvince(province),
        updatedAt = updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool get hasCoordinates => latitude != null && longitude != null;

  /// Human-readable single-line Cambodia address supporting Khmer & English text.
  String get formattedAddress {
    final parts = <String>[
      if (houseNumber.trim().isNotEmpty) 'House ${houseNumber.trim()}',
      if (streetNumber.trim().isNotEmpty) 'St. ${streetNumber.trim()}',
      if (village.trim().isNotEmpty) village.trim(),
      if (commune.trim().isNotEmpty) commune.trim(),
      if (district.trim().isNotEmpty) district.trim(),
      if (province.trim().isNotEmpty) province.trim(),
    ];
    return parts.join(', ');
  }

  DeliveryAddress copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? province,
    String? district,
    String? commune,
    String? village,
    String? streetNumber,
    String? houseNumber,
    String? instructions,
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
    String? zoneId,
    bool? isDefault,
    DateTime? updatedAt,
  }) {
    final nextProvince = province ?? this.province;
    return DeliveryAddress(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      province: nextProvince,
      district: district ?? this.district,
      commune: commune ?? this.commune,
      village: village ?? this.village,
      streetNumber: streetNumber ?? this.streetNumber,
      houseNumber: houseNumber ?? this.houseNumber,
      instructions: instructions ?? this.instructions,
      latitude: clearCoordinates ? null : (latitude ?? this.latitude),
      longitude: clearCoordinates ? null : (longitude ?? this.longitude),
      zoneId:
          zoneId ?? DeliveryConstants.resolveZoneIdForProvince(nextProvince),
      isDefault: isDefault ?? this.isDefault,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DeliveryAddress.fromMap(String id, Map<String, dynamic> map) {
    final province = (map['province'] ?? 'Phnom Penh (ភ្នំពេញ)').toString();
    return DeliveryAddress(
      id: id,
      fullName: (map['fullName'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      province: province,
      district: (map['district'] ?? '').toString(),
      commune: (map['commune'] ?? '').toString(),
      village: (map['village'] ?? '').toString(),
      streetNumber: (map['streetNumber'] ?? '').toString(),
      houseNumber: (map['houseNumber'] ?? '').toString(),
      instructions: (map['instructions'] ?? '').toString(),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      zoneId: map['zoneId']?.toString(),
      isDefault: map['isDefault'] as bool? ?? false,
      updatedAt: DateTime.tryParse((map['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'province': province.trim(),
        'district': district.trim(),
        'commune': commune.trim(),
        'village': village.trim(),
        'streetNumber': streetNumber.trim(),
        'houseNumber': houseNumber.trim(),
        'instructions': instructions.trim(),
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'zoneId': zoneId,
        'isDefault': isDefault,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
