/// Shoe category document stored in `categories/{categoryId}`.
class ShoeCategory {
  final String id;
  final String name;
  final String icon;
  final String imageUrl;
  final String imagePublicId;
  final String description;
  final int sortOrder;
  final bool active;

  const ShoeCategory({
    required this.id,
    required this.name,
    this.icon = '👟',
    this.imageUrl = '',
    this.imagePublicId = '',
    this.description = '',
    this.sortOrder = 0,
    this.active = true,
  });

  ShoeCategory copyWith({
    String? id,
    String? name,
    String? icon,
    String? imageUrl,
    String? imagePublicId,
    String? description,
    int? sortOrder,
    bool? active,
  }) {
    return ShoeCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      imageUrl: imageUrl ?? this.imageUrl,
      imagePublicId: imagePublicId ?? this.imagePublicId,
      description: description ?? this.description,
      sortOrder: sortOrder ?? this.sortOrder,
      active: active ?? this.active,
    );
  }

  factory ShoeCategory.fromMap(String id, Map<String, dynamic> map) {
    return ShoeCategory(
      id: id,
      name: (map['name'] ?? '').toString(),
      icon: (map['icon'] ?? '👟').toString(),
      imageUrl: (map['imageUrl'] ?? '').toString(),
      imagePublicId: (map['imagePublicId'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      sortOrder: (map['sortOrder'] as num? ?? 0).toInt(),
      active: map['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'icon': icon,
        // Firestore saves categories with merge: true. Explicit empty values
        // clear removed images instead of retaining their previous references.
        'imageUrl': imageUrl,
        'imagePublicId': imagePublicId,
        'description': description,
        'sortOrder': sortOrder,
        'active': active,
      };
}
