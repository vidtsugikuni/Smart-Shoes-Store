import 'product.dart';

/// Cart item stored locally and optionally synced to `cart/{uid}/items/{key}`.
class CartItem {
  final ShoeProduct product;
  final String size;
  final String color;
  int quantity;

  CartItem({
    required this.product,
    required this.size,
    required this.color,
    this.quantity = 1,
  });

  String get key => '${product.id}_${size}_$color';
  double get total => product.price * quantity;

  Map<String, dynamic> toMap() => {
        'productId': product.id,
        'productName': product.name,
        'brand': product.brand,
        'image': product.images.isNotEmpty ? product.images.first : '',
        'price': product.price,
        'size': size,
        'color': color,
        'quantity': quantity,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
