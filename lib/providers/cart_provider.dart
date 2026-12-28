import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/firestore_service.dart';

/// Summary breakdown for either the full cart or a direct "Buy Now" checkout.
class CartTotals {
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double total;
  final String? promoCode;
  final String? promoMessage;

  const CartTotals({
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
    this.promoCode,
    this.promoMessage,
  });

  static const Map<String, String> promoHints = {
    'STEP10': 'Extra 10% off order',
    'FREESHIP': 'Free delivery anywhere',
    'SMART20': '\$20 off orders \$100+',
  };

  factory CartTotals.fromItems(
    List<CartItem> items, {
    String? promoCode,
    double? deliveryFeeOverride,
    double? freeShippingThreshold,
  }) {
    final subtotal = items.fold<double>(0.0, (sum, item) => sum + item.total);
    final freeThreshold =
        freeShippingThreshold ?? AppConstants.freeShippingThreshold;
    final baseDeliveryFee =
        deliveryFeeOverride ?? AppConstants.standardDeliveryFee;
    var deliveryFee = items.isEmpty
        ? 0.0
        : (subtotal >= freeThreshold ? 0.0 : baseDeliveryFee);
    var discount = subtotal >= AppConstants.discountThreshold
        ? double.parse(
            (subtotal * AppConstants.discountRate).toStringAsFixed(2),
          )
        : 0.0;

    final code = promoCode?.trim().toUpperCase();
    String? appliedCode;
    String? promoMessage;
    if (items.isNotEmpty && code != null && code.isNotEmpty) {
      switch (code) {
        case 'STEP10':
          appliedCode = 'STEP10';
          promoMessage = 'STEP10 applied (10% off)';
          discount = double.parse(
            (discount + subtotal * 0.10).toStringAsFixed(2),
          );
          break;
        case 'FREESHIP':
          appliedCode = 'FREESHIP';
          promoMessage = 'FREESHIP applied (Free Delivery)';
          deliveryFee = 0.0;
          break;
        case 'SMART20':
          if (subtotal >= 100) {
            appliedCode = 'SMART20';
            promoMessage = 'SMART20 applied (\$20 off)';
            discount = double.parse((discount + 20.0).toStringAsFixed(2));
          } else {
            promoMessage = 'SMART20 requires \$100+ subtotal';
          }
          break;
        default:
          promoMessage = 'Invalid promo code';
      }
    }

    final total = (subtotal + deliveryFee - discount)
        .clamp(0.0, double.infinity)
        .toDouble();
    return CartTotals(
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      discount: discount,
      total: total,
      promoCode: appliedCode,
      promoMessage: promoMessage,
    );
  }
}

/// Manages shopping cart state, totals, discounts, delivery fee, and optional Firestore sync.
class CartProvider extends ChangeNotifier {
  final FirestoreService? _firestore;
  final Map<String, CartItem> _items = {};
  String? _uid;

  CartProvider({FirestoreService? firestoreService, bool enableFirebase = true})
      : _firestore = enableFirebase
            ? (firestoreService ?? FirestoreService())
            : firestoreService;

  List<CartItem> get items => _items.values.toList();

  int get count => _items.values.fold(0, (sum, item) => sum + item.quantity);

  CartTotals get totals => CartTotals.fromItems(items);

  double get subtotal => totals.subtotal;

  double get deliveryFee => totals.deliveryFee;

  double get discount => totals.discount;

  double get total => totals.total;

  int quantityForProduct(String productId) => _items.values
      .where((i) => i.product.id == productId)
      .fold(0, (sum, i) => sum + i.quantity);

  void setUserId(String? uid) {
    _uid = uid;
  }

  Future<void> syncFromFirestore(String uid, List<ShoeProduct> catalog) async {
    _uid = uid;
    if (_firestore == null || catalog.isEmpty) return;
    try {
      final rawItems = await _firestore.fetchCartItems(uid);
      if (rawItems.isEmpty) return;
      for (final data in rawItems) {
        final productId = (data['productId'] ?? '').toString();
        final match = catalog.where((p) => p.id == productId).toList();
        if (match.isEmpty) continue;
        final size = (data['size'] ?? '').toString();
        final color = (data['color'] ?? '').toString();
        final qty = (data['quantity'] as num? ?? 1).toInt();
        final item = CartItem(
          product: match.first,
          size: size,
          color: color,
          quantity: qty,
        );
        _items.putIfAbsent(item.key, () => item);
      }
      notifyListeners();
    } catch (_) {
      // Fail softly; local cart remains available.
    }
  }

  /// Adds [quantity] of [product] to the cart, returning false if out of stock
  /// or if stock limits prevent adding more.
  bool tryAdd(
    ShoeProduct product,
    String size,
    String color, {
    int quantity = 1,
  }) {
    if (product.stock <= 0 || quantity <= 0) return false;
    final inCartForProduct = quantityForProduct(product.id);
    final remaining = product.stock - inCartForProduct;
    if (remaining <= 0) return false;

    final toAdd = quantity.clamp(1, remaining);
    final item = CartItem(
      product: product,
      size: size,
      color: color,
      quantity: toAdd,
    );
    if (_items.containsKey(item.key)) {
      _items[item.key]!.quantity += toAdd;
    } else {
      _items[item.key] = item;
    }
    notifyListeners();
    final uid = _uid;
    if (uid != null && _firestore != null) {
      _firestore.upsertCartItem(uid, _items[item.key]!).catchError((_) {});
    }
    return true;
  }

  void add(
    ShoeProduct product,
    String size,
    String color, {
    int quantity = 1,
  }) {
    tryAdd(product, size, color, quantity: quantity);
  }

  void changeQuantity(String key, int quantity) {
    if (!_items.containsKey(key)) return;
    if (quantity <= 0) {
      remove(key);
      return;
    }
    final maxStock = _items[key]!.product.stock;
    _items[key]!.quantity =
        maxStock > 0 ? quantity.clamp(1, maxStock) : quantity;
    notifyListeners();
    final uid = _uid;
    if (uid != null && _firestore != null) {
      _firestore.upsertCartItem(uid, _items[key]!).catchError((_) {});
    }
  }

  void remove(String key) {
    _items.remove(key);
    notifyListeners();
    final uid = _uid;
    if (uid != null && _firestore != null) {
      _firestore.removeCartItem(uid, key).catchError((_) {});
    }
  }

  void clear() {
    _items.clear();
    notifyListeners();
    final uid = _uid;
    if (uid != null && _firestore != null) {
      _firestore.clearCart(uid).catchError((_) {});
    }
  }
}
