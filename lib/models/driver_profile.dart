import 'package:cloud_firestore/cloud_firestore.dart';

/// Delivery driver profile stored in `drivers/{driverId}` (UID matches `users/{uid}`).
class DriverProfile {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String photoUrl;
  final String vehicleType;
  final String vehiclePlate;
  final bool isOnline;
  final String availabilityStatus; // Available, On Delivery, Offline
  final List<String> activeOrderIds;
  final int completedDeliveries;
  final double totalCodCollected;
  final double unsettledCodAmount;
  final double? lastLatitude;
  final double? lastLongitude;
  final DateTime? lastLocationAt;
  final DateTime updatedAt;

  DriverProfile({
    required this.id,
    required this.name,
    this.email = '',
    required this.phone,
    this.photoUrl = '',
    this.vehicleType = 'Motorbike',
    this.vehiclePlate = '',
    this.isOnline = false,
    this.availabilityStatus = 'Offline',
    this.activeOrderIds = const [],
    this.completedDeliveries = 0,
    this.totalCodCollected = 0.0,
    this.unsettledCodAmount = 0.0,
    this.lastLatitude,
    this.lastLongitude,
    this.lastLocationAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool get isAvailable => isOnline && availabilityStatus != 'Offline';

  DriverProfile copyWith({
    String? name,
    String? email,
    String? phone,
    String? photoUrl,
    String? vehicleType,
    String? vehiclePlate,
    bool? isOnline,
    String? availabilityStatus,
    List<String>? activeOrderIds,
    int? completedDeliveries,
    double? totalCodCollected,
    double? unsettledCodAmount,
    double? lastLatitude,
    double? lastLongitude,
    DateTime? lastLocationAt,
    DateTime? updatedAt,
  }) =>
      DriverProfile(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        photoUrl: photoUrl ?? this.photoUrl,
        vehicleType: vehicleType ?? this.vehicleType,
        vehiclePlate: vehiclePlate ?? this.vehiclePlate,
        isOnline: isOnline ?? this.isOnline,
        availabilityStatus: availabilityStatus ?? this.availabilityStatus,
        activeOrderIds: activeOrderIds ?? this.activeOrderIds,
        completedDeliveries: completedDeliveries ?? this.completedDeliveries,
        totalCodCollected: totalCodCollected ?? this.totalCodCollected,
        unsettledCodAmount: unsettledCodAmount ?? this.unsettledCodAmount,
        lastLatitude: lastLatitude ?? this.lastLatitude,
        lastLongitude: lastLongitude ?? this.lastLongitude,
        lastLocationAt: lastLocationAt ?? this.lastLocationAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  factory DriverProfile.fromMap(String id, Map<String, dynamic> map) {
    final online = map['isOnline'] as bool? ?? false;
    final activeIds = List<String>.from(map['activeOrderIds'] ?? const []);
    final status = (map['availabilityStatus'] ??
            (online
                ? (activeIds.isNotEmpty ? 'On Delivery' : 'Available')
                : 'Offline'))
        .toString();

    return DriverProfile(
      id: id,
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      photoUrl: (map['photoUrl'] ?? '').toString(),
      vehicleType: (map['vehicleType'] ?? 'Motorbike').toString(),
      vehiclePlate: (map['vehiclePlate'] ?? '').toString(),
      isOnline: online,
      availabilityStatus: status,
      activeOrderIds: activeIds,
      completedDeliveries: (map['completedDeliveries'] as num? ?? 0).toInt(),
      totalCodCollected: (map['totalCodCollected'] as num? ?? 0).toDouble(),
      unsettledCodAmount: (map['unsettledCodAmount'] as num? ?? 0).toDouble(),
      lastLatitude: (map['lastLatitude'] as num?)?.toDouble(),
      lastLongitude: (map['lastLongitude'] as num?)?.toDouble(),
      lastLocationAt: _parseDate(map['lastLocationAt']),
      updatedAt: _parseDate(map['updatedAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        if (photoUrl.isNotEmpty) 'photoUrl': photoUrl,
        'vehicleType': vehicleType.trim(),
        'vehiclePlate': vehiclePlate.trim(),
        'isOnline': isOnline,
        'availabilityStatus': availabilityStatus,
        'activeOrderIds': activeOrderIds,
        'completedDeliveries': completedDeliveries,
        'totalCodCollected': double.parse(totalCodCollected.toStringAsFixed(2)),
        'unsettledCodAmount':
            double.parse(unsettledCodAmount.toStringAsFixed(2)),
        if (lastLatitude != null) 'lastLatitude': lastLatitude,
        if (lastLongitude != null) 'lastLongitude': lastLongitude,
        if (lastLocationAt != null)
          'lastLocationAt': lastLocationAt!.toUtc().toIso8601String(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
