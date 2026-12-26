import 'package:cloud_firestore/cloud_firestore.dart';

/// Customer review attached to a shoe product.
class ProductReview {
  final String id;
  final String userId;
  final String userName;
  final double rating;
  final String comment;
  final DateTime createdAt;

  const ProductReview({
    required this.id,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProductReview.fromMap(Map<String, dynamic> map) {
    final raw = map['createdAt'];
    DateTime date;
    if (raw is Timestamp) {
      date = raw.toDate();
    } else if (raw is String) {
      date = DateTime.tryParse(raw) ?? DateTime.now();
    } else {
      date = DateTime.now();
    }
    return ProductReview(
      id: (map['id'] ?? '').toString(),
      userId: (map['userId'] ?? '').toString(),
      userName: (map['userName'] ?? 'Verified Buyer').toString(),
      rating: (map['rating'] as num? ?? 5).toDouble(),
      comment: (map['comment'] ?? '').toString(),
      createdAt: date,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'rating': rating,
        'comment': comment,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// Shoe product document stored in `products/{productId}`.
class ShoeProduct {
  final String id;
  final String name;
  final String description;
  final String brand;
  final String categoryId;
  final double price;
  final double? originalPrice;
  final List<String> images;
  final Map<String, String> imagePublicIds;
  final List<String> sizes;
  final List<String> colors;
  final int stock;
  final double rating;
  final int reviewCount;
  final List<ProductReview> reviews;
  final bool isNewArrival;
  final bool isPopular;
  final bool featured;
  final bool active;
  final DateTime createdAt;

  ShoeProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.brand,
    required this.categoryId,
    required this.price,
    this.originalPrice,
    this.images = const [],
    this.imagePublicIds = const {},
    this.sizes = const [],
    this.colors = const [],
    this.stock = 0,
    this.rating = 4.5,
    this.reviewCount = 0,
    this.reviews = const [],
    this.isNewArrival = false,
    this.isPopular = false,
    this.featured = false,
    this.active = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  int get discountPercent => hasDiscount
      ? (((originalPrice! - price) / originalPrice!) * 100).round()
      : 0;

  ShoeProduct copyWith({
    String? id,
    String? name,
    String? description,
    String? brand,
    String? categoryId,
    double? price,
    double? originalPrice,
    List<String>? images,
    Map<String, String>? imagePublicIds,
    List<String>? sizes,
    List<String>? colors,
    int? stock,
    double? rating,
    int? reviewCount,
    List<ProductReview>? reviews,
    bool? isNewArrival,
    bool? isPopular,
    bool? featured,
    bool? active,
  }) {
    return ShoeProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      brand: brand ?? this.brand,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      images: images ?? this.images,
      imagePublicIds: imagePublicIds ?? this.imagePublicIds,
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      stock: stock ?? this.stock,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      reviews: reviews ?? this.reviews,
      isNewArrival: isNewArrival ?? this.isNewArrival,
      isPopular: isPopular ?? this.isPopular,
      featured: featured ?? this.featured,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }

  factory ShoeProduct.fromMap(String id, Map<String, dynamic> m) {
    final rawCreated = m['createdAt'];
    DateTime createdDate;
    if (rawCreated is Timestamp) {
      createdDate = rawCreated.toDate();
    } else if (rawCreated is String) {
      createdDate = DateTime.tryParse(rawCreated) ?? DateTime.now();
    } else {
      createdDate = DateTime.now();
    }

    final rawReviews = m['reviews'] as List<dynamic>? ?? const [];
    final parsedReviews = rawReviews
        .whereType<Map>()
        .map((r) => ProductReview.fromMap(Map<String, dynamic>.from(r)))
        .toList();

    final rawPublicIds = m['imagePublicIds'];
    final parsedPublicIds = <String, String>{};
    if (rawPublicIds is Map) {
      rawPublicIds.forEach((k, v) {
        if (k != null && v != null && v.toString().trim().isNotEmpty) {
          parsedPublicIds[k.toString()] = v.toString();
        }
      });
    }

    return ShoeProduct(
      id: id,
      name: (m['name'] ?? '').toString(),
      description: (m['description'] ?? '').toString(),
      brand: (m['brand'] ?? '').toString(),
      categoryId: (m['categoryId'] ?? '').toString(),
      price: (m['price'] as num? ?? 0).toDouble(),
      originalPrice: (m['originalPrice'] as num?)?.toDouble(),
      images: List<String>.from(m['images'] ?? const []),
      imagePublicIds: parsedPublicIds,
      sizes: List<String>.from(m['sizes'] ?? const []),
      colors: List<String>.from(m['colors'] ?? const []),
      stock: (m['stock'] as num? ?? 0).toInt(),
      rating: (m['rating'] as num? ?? 4.5).toDouble(),
      reviewCount: (m['reviewCount'] as num? ?? parsedReviews.length).toInt(),
      reviews: parsedReviews,
      isNewArrival: m['isNewArrival'] as bool? ?? false,
      isPopular: m['isPopular'] as bool? ?? false,
      featured: m['featured'] as bool? ?? false,
      active: m['active'] as bool? ?? true,
      createdAt: createdDate,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'brand': brand,
        'categoryId': categoryId,
        'price': price,
        if (originalPrice != null) 'originalPrice': originalPrice,
        'images': images,
        if (imagePublicIds.isNotEmpty) 'imagePublicIds': imagePublicIds,
        'sizes': sizes,
        'colors': colors,
        'stock': stock,
        'rating': rating,
        'reviewCount': reviewCount,
        'reviews': reviews.map((r) => r.toMap()).toList(),
        'isNewArrival': isNewArrival,
        'isPopular': isPopular,
        'featured': featured,
        'active': active,
        'createdAt': createdAt.millisecondsSinceEpoch == 0
            ? DateTime.now().toUtc().toIso8601String()
            : createdAt.toUtc().toIso8601String(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
