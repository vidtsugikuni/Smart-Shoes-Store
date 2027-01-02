import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/delivery_constants.dart';
import 'delivery_record.dart';

/// Individual line item within a customer order.
class OrderItem {
  final String productId;
  final String name;
  final String image;
  final double price;
  final String size;
  final String color;
  final int quantity;

  const OrderItem({
    required this.productId,
    required this.name,
    required this.image,
    required this.price,
    required this.size,
    required this.color,
    required this.quantity,
  });

  double get lineTotal => price * quantity;

  factory OrderItem.fromMap(Map<String, dynamic> map) => OrderItem(
        productId: (map['productId'] ?? '').toString(),
        name: (map['name'] ?? '').toString(),
        image: (map['image'] ?? '').toString(),
        price: (map['price'] as num? ?? 0).toDouble(),
        size: (map['size'] ?? '').toString(),
        color: (map['color'] ?? '').toString(),
        quantity: (map['quantity'] as num? ?? 1).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'name': name,
        'image': image,
        'price': price,
        'size': size,
        'color': color,
        'quantity': quantity,
      };
}

/// Customer order document stored in `orders/{orderId}` with full delivery lifecycle fields.
class StoreOrder {
  final String id;
  final String userId;
  final String customerName;
  final String phone;
  final String address;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double total;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final String? paymentReference;
  final DateTime createdAt;

  // Delivery management fields (backward-compatible defaults for legacy orders)
  final String driverId;
  final String driverName;
  final String driverPhone;
  final String deliveryZoneId;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final String deliveryStatus;
  final String deliveryNotes;
  final bool deliveryArchived;
  final DateTime? assignedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final double codCollectedAmount;
  final DateTime? codCollectedAt;
  final String? codCollectedByDriverId;
  final bool codSettled;
  final String? failureReason;
  final String? problemReport;
  final List<StatusHistoryEntry> statusHistory;

  const StoreOrder({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
    required this.status,
    this.paymentMethod = 'Cash On Delivery',
    this.paymentStatus = 'Unpaid',
    this.paymentReference,
    required this.createdAt,
    this.driverId = '',
    this.driverName = '',
    this.driverPhone = '',
    this.deliveryZoneId = '',
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.deliveryStatus = '',
    this.deliveryNotes = '',
    this.deliveryArchived = false,
    this.assignedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.codCollectedAmount = 0.0,
    this.codCollectedAt,
    this.codCollectedByDriverId,
    this.codSettled = false,
    this.failureReason,
    this.problemReport,
    this.statusHistory = const [],
  });

  int get totalItemsCount => items.fold(0, (acc, item) => acc + item.quantity);

  String get effectiveDeliveryStatus => deliveryStatus.trim().isNotEmpty
      ? deliveryStatus
      : DeliveryConstants.normalizeStatus(status);

  /// Archive affects only the admin dispatch list, never order/payment history.
  bool get isTerminalDelivery {
    final current = DeliveryConstants.normalizeStatus(status);
    final delivery = DeliveryConstants.normalizeStatus(effectiveDeliveryStatus);
    return current == delivery &&
        const {'Delivered', 'Cancelled', 'Returned'}.contains(current);
  }

  bool get canArchiveDelivery => isTerminalDelivery &&
      paymentStatus != 'Awaiting Verification' &&
      !(codCollectedAmount > 0 && !codSettled);

  bool get isDeliveryArchived => deliveryArchived && canArchiveDelivery;

  bool get hasDriver => driverId.trim().isNotEmpty;

  bool get hasCoordinates =>
      deliveryLatitude != null && deliveryLongitude != null;

  bool get isCod =>
      paymentMethod.toLowerCase().contains('cash on delivery') ||
      paymentMethod.toLowerCase() == 'cod';

  double get codAmountToCollect =>
      (isCod && paymentStatus != 'Paid') ? total : 0.0;

  StoreOrder copyWith({
    String? status,
    String? paymentStatus,
    String? paymentReference,
    String? driverId,
    String? driverName,
    String? driverPhone,
    String? deliveryZoneId,
    double? deliveryLatitude,
    double? deliveryLongitude,
    String? deliveryStatus,
    String? deliveryNotes,
    bool? deliveryArchived,
    DateTime? assignedAt,
    DateTime? pickedUpAt,
    DateTime? deliveredAt,
    double? codCollectedAmount,
    DateTime? codCollectedAt,
    String? codCollectedByDriverId,
    bool? codSettled,
    String? failureReason,
    String? problemReport,
    List<StatusHistoryEntry>? statusHistory,
  }) =>
      StoreOrder(
        id: id,
        userId: userId,
        customerName: customerName,
        phone: phone,
        address: address,
        items: items,
        subtotal: subtotal,
        deliveryFee: deliveryFee,
        discount: discount,
        total: total,
        status: status ?? this.status,
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        paymentReference: paymentReference ?? this.paymentReference,
        createdAt: createdAt,
        driverId: driverId ?? this.driverId,
        driverName: driverName ?? this.driverName,
        driverPhone: driverPhone ?? this.driverPhone,
        deliveryZoneId: deliveryZoneId ?? this.deliveryZoneId,
        deliveryLatitude: deliveryLatitude ?? this.deliveryLatitude,
        deliveryLongitude: deliveryLongitude ?? this.deliveryLongitude,
        deliveryStatus: deliveryStatus ?? this.deliveryStatus,
        deliveryNotes: deliveryNotes ?? this.deliveryNotes,
        deliveryArchived: deliveryArchived ?? this.deliveryArchived,
        assignedAt: assignedAt ?? this.assignedAt,
        pickedUpAt: pickedUpAt ?? this.pickedUpAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        codCollectedAmount: codCollectedAmount ?? this.codCollectedAmount,
        codCollectedAt: codCollectedAt ?? this.codCollectedAt,
        codCollectedByDriverId:
            codCollectedByDriverId ?? this.codCollectedByDriverId,
        codSettled: codSettled ?? this.codSettled,
        failureReason: failureReason ?? this.failureReason,
        problemReport: problemReport ?? this.problemReport,
        statusHistory: statusHistory ?? this.statusHistory,
      );

  static DateTime? _parseNullableDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  factory StoreOrder.fromMap(String id, Map<String, dynamic> m) {
    final createdDate = _parseNullableDate(m['createdAt']) ?? DateTime.now();

    final rawItems = m['items'] as List<dynamic>? ?? const [];
    final parsedItems = rawItems
        .whereType<Map>()
        .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    final rawHistory = m['statusHistory'] as List<dynamic>? ?? const [];
    final parsedHistory = rawHistory
        .whereType<Map>()
        .map((e) => StatusHistoryEntry.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    final parsedStatus = (m['status'] ?? 'Pending').toString();
    final parsedDeliveryStatus = (m['deliveryStatus'] ?? '').toString().trim();

    return StoreOrder(
      id: id,
      userId: (m['userId'] ?? m['customerId'] ?? '').toString(),
      customerName: (m['customerName'] ?? '').toString(),
      phone: (m['phone'] ?? '').toString(),
      address: (m['address'] ?? m['deliveryAddress'] ?? '').toString(),
      items: parsedItems,
      subtotal: (m['subtotal'] as num? ?? m['total'] as num? ?? 0).toDouble(),
      deliveryFee: (m['deliveryFee'] as num? ?? 0).toDouble(),
      discount: (m['discount'] as num? ?? 0).toDouble(),
      total: (m['total'] as num? ?? 0).toDouble(),
      status: parsedStatus,
      paymentMethod: (m['paymentMethod'] ?? 'Cash On Delivery').toString(),
      paymentStatus: (m['paymentStatus'] ?? 'Unpaid').toString(),
      paymentReference: m['paymentReference']?.toString(),
      createdAt: createdDate,
      driverId: (m['driverId'] ?? '').toString(),
      driverName: (m['driverName'] ?? '').toString(),
      driverPhone: (m['driverPhone'] ?? '').toString(),
      deliveryZoneId: (m['deliveryZoneId'] ?? '').toString(),
      deliveryLatitude: (m['deliveryLatitude'] as num?)?.toDouble(),
      deliveryLongitude: (m['deliveryLongitude'] as num?)?.toDouble(),
      deliveryStatus: parsedDeliveryStatus,
      deliveryNotes: (m['deliveryNotes'] ?? '').toString(),
      deliveryArchived: m['deliveryArchived'] == true,
      assignedAt: _parseNullableDate(m['assignedAt']),
      pickedUpAt: _parseNullableDate(m['pickedUpAt']),
      deliveredAt: _parseNullableDate(m['deliveredAt']),
      codCollectedAmount: (m['codCollectedAmount'] as num? ?? 0).toDouble(),
      codCollectedAt: _parseNullableDate(m['codCollectedAt']),
      codCollectedByDriverId: m['codCollectedByDriverId']?.toString(),
      codSettled: m['codSettled'] as bool? ?? false,
      failureReason: m['failureReason']?.toString(),
      problemReport: m['problemReport']?.toString(),
      statusHistory: parsedHistory,
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'customerId': userId,
        'customerName': customerName,
        'phone': phone,
        'address': address,
        'deliveryAddress': address,
        'items': items.map((e) => e.toMap()).toList(),
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        'discount': discount,
        'total': total,
        'status': status,
        'deliveryStatus': effectiveDeliveryStatus,
        'paymentMethod': paymentMethod,
        'paymentStatus': paymentStatus,
        if (paymentReference != null) 'paymentReference': paymentReference,
        'driverId': driverId,
        if (driverName.isNotEmpty) 'driverName': driverName,
        if (driverPhone.isNotEmpty) 'driverPhone': driverPhone,
        if (deliveryZoneId.isNotEmpty) 'deliveryZoneId': deliveryZoneId,
        if (deliveryLatitude != null) 'deliveryLatitude': deliveryLatitude,
        if (deliveryLongitude != null) 'deliveryLongitude': deliveryLongitude,
        if (deliveryNotes.isNotEmpty) 'deliveryNotes': deliveryNotes,
        if (deliveryArchived) 'deliveryArchived': true,
        if (assignedAt != null)
          'assignedAt': assignedAt!.toUtc().toIso8601String(),
        if (pickedUpAt != null)
          'pickedUpAt': pickedUpAt!.toUtc().toIso8601String(),
        if (deliveredAt != null)
          'deliveredAt': deliveredAt!.toUtc().toIso8601String(),
        'codCollectedAmount': codCollectedAmount,
        if (codCollectedAt != null)
          'codCollectedAt': codCollectedAt!.toUtc().toIso8601String(),
        if (codCollectedByDriverId != null)
          'codCollectedByDriverId': codCollectedByDriverId,
        'codSettled': codSettled,
        if (failureReason != null) 'failureReason': failureReason,
        if (problemReport != null) 'problemReport': problemReport,
        'statusHistory': statusHistory.map((e) => e.toMap()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}
