import 'package:cloud_firestore/cloud_firestore.dart';

/// Immutable audit log entry for every order/delivery status transition.
class StatusHistoryEntry {
  final String previousStatus;
  final String newStatus;
  final String updatedBy;
  final String updatedByRole;
  final DateTime updatedAt;
  final String notes;

  const StatusHistoryEntry({
    required this.previousStatus,
    required this.newStatus,
    required this.updatedBy,
    this.updatedByRole = '',
    required this.updatedAt,
    this.notes = '',
  });

  factory StatusHistoryEntry.fromMap(Map<String, dynamic> map) {
    final raw = map['updatedAt'];
    DateTime dt;
    if (raw is Timestamp) {
      dt = raw.toDate();
    } else if (raw is String) {
      dt = DateTime.tryParse(raw) ?? DateTime.now();
    } else {
      dt = DateTime.now();
    }
    return StatusHistoryEntry(
      previousStatus: (map['previousStatus'] ?? '').toString(),
      newStatus: (map['newStatus'] ?? '').toString(),
      updatedBy: (map['updatedBy'] ?? '').toString(),
      updatedByRole: (map['updatedByRole'] ?? '').toString(),
      updatedAt: dt,
      notes: (map['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'previousStatus': previousStatus,
        'newStatus': newStatus,
        'updatedBy': updatedBy,
        if (updatedByRole.isNotEmpty) 'updatedByRole': updatedByRole,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      };
}

/// Real-time delivery tracking document stored in `deliveries/{orderId}`.
class DeliveryRecord {
  final String orderId;
  final String customerId;
  final String driverId;
  final String driverName;
  final String driverPhone;
  final String driverVehicle;
  final String driverPlate;
  final String deliveryAddress;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final double deliveryFee;
  final String deliveryStatus;
  final String paymentMethod;
  final String paymentStatus;
  final double codAmountToCollect;
  final double codCollectedAmount;
  final DateTime? codCollectedAt;
  final String? codCollectedByDriverId;
  final bool codSettled;
  final double? driverLatitude;
  final double? driverLongitude;
  final DateTime? driverLocationUpdatedAt;
  final bool trackingActive;
  final DateTime? assignedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final String deliveryNotes;
  final String? failureReason;
  final String? problemReport;
  final List<StatusHistoryEntry> statusHistory;

  const DeliveryRecord({
    required this.orderId,
    required this.customerId,
    this.driverId = '',
    this.driverName = '',
    this.driverPhone = '',
    this.driverVehicle = '',
    this.driverPlate = '',
    this.deliveryAddress = '',
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.deliveryFee = 0,
    this.deliveryStatus = 'Pending',
    this.paymentMethod = 'Cash On Delivery',
    this.paymentStatus = 'Unpaid',
    this.codAmountToCollect = 0,
    this.codCollectedAmount = 0,
    this.codCollectedAt,
    this.codCollectedByDriverId,
    this.codSettled = false,
    this.driverLatitude,
    this.driverLongitude,
    this.driverLocationUpdatedAt,
    this.trackingActive = false,
    this.assignedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.deliveryNotes = '',
    this.failureReason,
    this.problemReport,
    this.statusHistory = const [],
  });

  bool get hasDestination =>
      deliveryLatitude != null && deliveryLongitude != null;

  bool get hasDriverLocation =>
      driverLatitude != null && driverLongitude != null;

  bool get isCod =>
      paymentMethod.toLowerCase().contains('cash on delivery') ||
      paymentMethod.toLowerCase() == 'cod';

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  factory DeliveryRecord.fromMap(String orderId, Map<String, dynamic> map) {
    final rawHistory = map['statusHistory'] as List<dynamic>? ?? const [];
    final history = rawHistory
        .whereType<Map>()
        .map((e) => StatusHistoryEntry.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    return DeliveryRecord(
      orderId: orderId,
      customerId: (map['customerId'] ?? map['userId'] ?? '').toString(),
      driverId: (map['driverId'] ?? '').toString(),
      driverName: (map['driverName'] ?? '').toString(),
      driverPhone: (map['driverPhone'] ?? '').toString(),
      driverVehicle: (map['driverVehicle'] ?? '').toString(),
      driverPlate: (map['driverPlate'] ?? '').toString(),
      deliveryAddress: (map['deliveryAddress'] ?? '').toString(),
      deliveryLatitude: (map['deliveryLatitude'] as num?)?.toDouble(),
      deliveryLongitude: (map['deliveryLongitude'] as num?)?.toDouble(),
      deliveryFee: (map['deliveryFee'] as num? ?? 0).toDouble(),
      deliveryStatus: (map['deliveryStatus'] ?? 'Pending').toString(),
      paymentMethod: (map['paymentMethod'] ?? 'Cash On Delivery').toString(),
      paymentStatus: (map['paymentStatus'] ?? 'Unpaid').toString(),
      codAmountToCollect: (map['codAmountToCollect'] as num? ?? 0).toDouble(),
      codCollectedAmount: (map['codCollectedAmount'] as num? ?? 0).toDouble(),
      codCollectedAt: _parseDate(map['codCollectedAt']),
      codCollectedByDriverId: map['codCollectedByDriverId']?.toString(),
      codSettled: map['codSettled'] as bool? ?? false,
      driverLatitude: (map['driverLatitude'] as num?)?.toDouble(),
      driverLongitude: (map['driverLongitude'] as num?)?.toDouble(),
      driverLocationUpdatedAt: _parseDate(map['driverLocationUpdatedAt']),
      trackingActive: map['trackingActive'] as bool? ?? false,
      assignedAt: _parseDate(map['assignedAt']),
      pickedUpAt: _parseDate(map['pickedUpAt']),
      deliveredAt: _parseDate(map['deliveredAt']),
      deliveryNotes: (map['deliveryNotes'] ?? '').toString(),
      failureReason: map['failureReason']?.toString(),
      problemReport: map['problemReport']?.toString(),
      statusHistory: history,
    );
  }

  Map<String, dynamic> toMap() => {
        'orderId': orderId,
        'customerId': customerId,
        'driverId': driverId,
        'driverName': driverName,
        'driverPhone': driverPhone,
        'driverVehicle': driverVehicle,
        'driverPlate': driverPlate,
        'deliveryAddress': deliveryAddress,
        if (deliveryLatitude != null) 'deliveryLatitude': deliveryLatitude,
        if (deliveryLongitude != null) 'deliveryLongitude': deliveryLongitude,
        'deliveryFee': deliveryFee,
        'deliveryStatus': deliveryStatus,
        'paymentMethod': paymentMethod,
        'paymentStatus': paymentStatus,
        'codAmountToCollect': codAmountToCollect,
        'codCollectedAmount': codCollectedAmount,
        if (codCollectedAt != null)
          'codCollectedAt': codCollectedAt!.toUtc().toIso8601String(),
        if (codCollectedByDriverId != null)
          'codCollectedByDriverId': codCollectedByDriverId,
        'codSettled': codSettled,
        if (driverLatitude != null) 'driverLatitude': driverLatitude,
        if (driverLongitude != null) 'driverLongitude': driverLongitude,
        if (driverLocationUpdatedAt != null)
          'driverLocationUpdatedAt':
              driverLocationUpdatedAt!.toUtc().toIso8601String(),
        'trackingActive': trackingActive,
        if (assignedAt != null)
          'assignedAt': assignedAt!.toUtc().toIso8601String(),
        if (pickedUpAt != null)
          'pickedUpAt': pickedUpAt!.toUtc().toIso8601String(),
        if (deliveredAt != null)
          'deliveredAt': deliveredAt!.toUtc().toIso8601String(),
        'deliveryNotes': deliveryNotes,
        if (failureReason != null) 'failureReason': failureReason,
        if (problemReport != null) 'problemReport': problemReport,
        'statusHistory': statusHistory.map((e) => e.toMap()).toList(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
