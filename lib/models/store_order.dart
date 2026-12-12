import 'package:cloud_firestore/cloud_firestore.dart';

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

/// Customer order document stored in `orders/{orderId}`.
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
  });

  int get totalItemsCount => items.fold(0, (acc, item) => acc + item.quantity);

  StoreOrder copyWith({
    String? status,
    String? paymentStatus,
    String? paymentReference,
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
      );

  factory StoreOrder.fromMap(String id, Map<String, dynamic> m) {
    final rawCreated = m['createdAt'];
    DateTime createdDate;
    if (rawCreated is Timestamp) {
      createdDate = rawCreated.toDate();
    } else if (rawCreated is String) {
      createdDate = DateTime.tryParse(rawCreated) ?? DateTime.now();
    } else {
      createdDate = DateTime.now();
    }

    final rawItems = m['items'] as List<dynamic>? ?? const [];
    final parsedItems = rawItems
        .whereType<Map>()
        .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    return StoreOrder(
      id: id,
      userId: (m['userId'] ?? '').toString(),
      customerName: (m['customerName'] ?? '').toString(),
      phone: (m['phone'] ?? '').toString(),
      address: (m['address'] ?? '').toString(),
      items: parsedItems,
      subtotal: (m['subtotal'] as num? ?? m['total'] as num? ?? 0).toDouble(),
      deliveryFee: (m['deliveryFee'] as num? ?? 0).toDouble(),
      discount: (m['discount'] as num? ?? 0).toDouble(),
      total: (m['total'] as num? ?? 0).toDouble(),
      status: (m['status'] ?? 'Pending').toString(),
      paymentMethod: (m['paymentMethod'] ?? 'Cash On Delivery').toString(),
      paymentStatus: (m['paymentStatus'] ?? 'Unpaid').toString(),
      paymentReference: m['paymentReference']?.toString(),
      createdAt: createdDate,
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'customerName': customerName,
        'phone': phone,
        'address': address,
        'items': items.map((e) => e.toMap()).toList(),
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        'discount': discount,
        'total': total,
        'status': status,
        'paymentMethod': paymentMethod,
        'paymentStatus': paymentStatus,
        if (paymentReference != null) 'paymentReference': paymentReference,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}
