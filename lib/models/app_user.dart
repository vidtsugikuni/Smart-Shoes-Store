import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore user profile model supporting Customer, Driver, and Admin roles.
class AppUser {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final String address;
  final String photoUrl;
  final String photoPublicId;
  final List<String> favoriteIds;
  final int totalOrders;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.role = 'customer',
    this.address = '',
    this.photoUrl = '',
    this.photoPublicId = '',
    this.favoriteIds = const [],
    this.totalOrders = 0,
    required this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  bool get isDriver => role == 'driver';
  bool get isCustomer => role == 'customer';

  AppUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? role,
    String? address,
    String? photoUrl,
    String? photoPublicId,
    List<String>? favoriteIds,
    int? totalOrders,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      address: address ?? this.address,
      photoUrl: photoUrl ?? this.photoUrl,
      photoPublicId: photoPublicId ?? this.photoPublicId,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      totalOrders: totalOrders ?? this.totalOrders,
      createdAt: createdAt,
    );
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    final rawCreated = map['createdAt'];
    DateTime parsedDate;
    if (rawCreated is Timestamp) {
      parsedDate = rawCreated.toDate();
    } else if (rawCreated is String) {
      parsedDate = DateTime.tryParse(rawCreated) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    return AppUser(
      id: id,
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      role: (map['role'] ?? 'customer').toString(),
      address: (map['address'] ?? '').toString(),
      photoUrl: (map['photoUrl'] ?? '').toString(),
      photoPublicId: (map['photoPublicId'] ?? '').toString(),
      favoriteIds: List<String>.from(map['favoriteIds'] ?? const []),
      totalOrders: (map['totalOrders'] as num? ?? 0).toInt(),
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'phone': phone,
        'role': role,
        'address': address,
        if (photoUrl.isNotEmpty) 'photoUrl': photoUrl,
        if (photoPublicId.isNotEmpty) 'photoPublicId': photoPublicId,
        'favoriteIds': favoriteIds,
        'totalOrders': totalOrders,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}
