import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/delivery_constants.dart';
import '../core/constants/payment_methods.dart';
import '../core/errors/app_exception.dart';
import '../models/app_user.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/delivery_record.dart';
import '../models/product.dart';
import '../models/store_order.dart';

/// Central Cloud Firestore data access service for products, categories, orders, cart, and customers.
class FirestoreService {
  final FirebaseFirestore _db;

  FirestoreService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------

  Future<List<ShoeCategory>> fetchCategories({bool activeOnly = true}) async {
    try {
      Query<Map<String, dynamic>> query = _db.collection('categories');
      if (activeOnly) {
        query = query.where('active', isEqualTo: true);
      }
      final snap = await query.get();
      final list = snap.docs
          .map((d) => ShoeCategory.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> saveCategory(ShoeCategory category) async {
    try {
      final docRef = category.id.isEmpty
          ? _db.collection('categories').doc(
                category.name
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
              )
          : _db.collection('categories').doc(category.id);
      await docRef.set(category.toMap(), SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> deleteCategory(String id) async {
    try {
      // Do not orphan products that are still available to customers.
      final linked = await _db.collection('products')
          .where('categoryId', isEqualTo: id)
          .get(const GetOptions(source: Source.server));
      if (linked.docs.any((doc) => doc.data()['active'] != false)) {
        throw const AppException(
          'This category still has active products. Move or delete those products first.',
        );
      }
      await _db.collection('categories').doc(id).delete();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Products
  // ---------------------------------------------------------------------------

  Future<List<ShoeProduct>> fetchProducts({bool activeOnly = true}) async {
    try {
      Query<Map<String, dynamic>> query = _db.collection('products');
      if (activeOnly) {
        query = query.where('active', isEqualTo: true);
      }
      final snap = await query.get();
      final list = snap.docs
          .map((d) => ShoeProduct.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<String> saveProduct(ShoeProduct product) async {
    try {
      final ref = product.id.isEmpty
          ? _db.collection('products').doc()
          : _db.collection('products').doc(product.id);
      await ref.set(product.toMap(), SetOptions(merge: true));
      return ref.id;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> deleteProduct(String id) async {
    try {
      // Keep the document and images for historical orders. Open orders may
      // still need to restore stock, so protect items in unresolved orders.
      final openOrders = await _db.collection('orders').where(
        'status',
        whereIn: const [
          'Pending', 'Confirmed', 'Preparing', 'Processing',
          'Ready for Pickup', 'Driver Assigned', 'Picked Up',
          'Out for Delivery', 'Shipping', 'Delivery Failed',
        ],
      ).get(const GetOptions(source: Source.server));
      final inUse = openOrders.docs.any((doc) =>
          StoreOrder.fromMap(doc.id, doc.data())
              .items.any((item) => item.productId == id));
      if (inUse) {
        throw const AppException(
          'This product is in an open order. Complete or cancel that order first.',
        );
      }
      await _db.collection('products').doc(id).update({
        'active': false,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> addProductReview(
    String productId,
    List<ProductReview> reviews,
    double averageRating,
  ) async {
    try {
      await _db.collection('products').doc(productId).update({
        'reviews': reviews.map((r) => r.toMap()).toList(),
        'reviewCount': reviews.length,
        'rating': double.parse(averageRating.toStringAsFixed(1)),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Cart (server-synced per customer)
  // ---------------------------------------------------------------------------

  Future<void> upsertCartItem(String uid, CartItem item) async {
    try {
      await _db
          .collection('cart')
          .doc(uid)
          .collection('items')
          .doc(item.key)
          .set(item.toMap(), SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> removeCartItem(String uid, String key) async {
    try {
      await _db
          .collection('cart')
          .doc(uid)
          .collection('items')
          .doc(key)
          .delete();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> clearCart(String uid) async {
    try {
      final snap =
          await _db.collection('cart').doc(uid).collection('items').get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchCartItems(String uid) async {
    try {
      final snap =
          await _db.collection('cart').doc(uid).collection('items').get();
      return snap.docs.map((d) => d.data()).toList();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Orders
  // ---------------------------------------------------------------------------

  Future<void> createOrder(StoreOrder order) async {
    try {
      await _db.runTransaction((tx) async {
        // 1. Validate & prepare stock decrements for existing Firestore products.
        final productUpdates = <DocumentReference<Map<String, dynamic>>, int>{};
        final quantities = <String, int>{};
        for (final item in order.items) {
          if (item.productId.trim().isEmpty || item.quantity <= 0) {
            throw const AppException('Invalid order item.');
          }
          quantities.update(item.productId, (q) => q + item.quantity,
              ifAbsent: () => item.quantity);
        }
        for (final entry in quantities.entries) {
          final productRef = _db.collection('products').doc(entry.key);
          final productSnap = await tx.get(productRef);
          if (!productSnap.exists || productSnap.data() == null) {
            throw const AppException('A product is no longer available. Refresh your cart.');
          }
          final data = productSnap.data()!;
          final name = (data['name'] ?? 'Product').toString();
          final isActive = data['active'] as bool? ?? true;
          final currentStock = (data['stock'] as num? ?? 0).toInt();
          if (!isActive || currentStock < entry.value) {
            throw AppException('$name is unavailable or has only $currentStock pair(s) left.');
          }
          productUpdates[productRef] = currentStock - entry.value;
        }

        // 2. Read customer document before writes (Firestore transaction rule).
        final userRef = _db.collection('users').doc(order.userId);
        final userSnap = await tx.get(userRef);

        final nowIso = DateTime.now().toUtc().toIso8601String();
        for (final entry in productUpdates.entries) {
          tx.update(entry.key, {
            'stock': entry.value,
            'updatedAt': nowIso,
          });
        }

        if (userSnap.exists && userSnap.data() != null) {
          final currentOrders =
              (userSnap.data()!['totalOrders'] as num? ?? 0).toInt();
          tx.update(userRef, {'totalOrders': currentOrders + 1});
        }

        // 3. Create order document + synchronized initial delivery document.
        final orderRef = _db.collection('orders').doc(order.id);
        tx.set(orderRef, order.toMap());

        final deliveryRef = _db.collection('deliveries').doc(order.id);
        final initialDelivery = DeliveryRecord(
          orderId: order.id,
          customerId: order.userId,
          deliveryAddress: order.address,
          deliveryLatitude: order.deliveryLatitude,
          deliveryLongitude: order.deliveryLongitude,
          deliveryFee: order.deliveryFee,
          deliveryStatus: order.effectiveDeliveryStatus,
          paymentMethod: order.paymentMethod,
          paymentStatus: order.paymentStatus,
          codAmountToCollect: order.codAmountToCollect,
          deliveryNotes: order.deliveryNotes,
          statusHistory: order.statusHistory,
        );
        tx.set(deliveryRef, initialDelivery.toMap());
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Role-scoped listeners use the same Firestore rules as one-shot reads.
  Stream<List<StoreOrder>> watchOrdersForUser(String userId) =>
      _db.collection('orders').where('userId', isEqualTo: userId)
          .snapshots().map((snap) => _sortedOrders(snap.docs));

  Stream<List<StoreOrder>> watchAllOrders() =>
      _db.collection('orders').snapshots().map((snap) => _sortedOrders(snap.docs));

  List<StoreOrder> _sortedOrders(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) =>
      docs.map((d) => StoreOrder.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<List<StoreOrder>> fetchOrdersForUser(String userId) async {
    try {
      final snap = await _db
          .collection('orders')
          .where('userId', isEqualTo: userId)
          .get();
      final orders = snap.docs
          .map((d) => StoreOrder.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<StoreOrder>> fetchAllOrders() async {
    try {
      final snap = await _db.collection('orders').get();
      final orders = snap.docs
          .map((d) => StoreOrder.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Archive only the admin dispatch entry; keep the order, payment and audit data.
  Future<void> setDeliveryArchived(String orderId, bool archived, {
    required String adminUid,
  }) async {
    try {
      await _db.runTransaction((tx) async {
        final orderRef = _db.collection('orders').doc(orderId);
        final deliveryRef = _db.collection('deliveries').doc(orderId);
        final orderSnap = await tx.get(orderRef);
        final deliverySnap = await tx.get(deliveryRef);
        if (!orderSnap.exists || orderSnap.data() == null) {
          throw const AppException('Order not found.');
        }
        final order = StoreOrder.fromMap(orderId, orderSnap.data()!);
        final delivery = deliverySnap.data();
        if (archived && (!order.canArchiveDelivery ||
            delivery?['trackingActive'] == true ||
            (delivery != null &&
                (delivery['codCollectedAmount'] as num? ?? 0) > 0 &&
                delivery['codSettled'] != true))) {
          throw const AppException(
            'Only finished deliveries with no active tracking or outstanding cash/payment verification can be archived.',
          );
        }
        if (order.deliveryArchived == archived) return;
        tx.update(orderRef, {
          'deliveryArchived': archived,
          'deliveryArchiveHistory': FieldValue.arrayUnion([{
            'archived': archived,
            'updatedBy': adminUid,
            'updatedAt': DateTime.now().toUtc().toIso8601String(),
          }]),
        });
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> updateOrderStatus(
    String orderId,
    String status, {
    StatusHistoryEntry? historyEntry,
  }) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final normalized = DeliveryConstants.normalizeStatus(status);
      final orderUpdates = <String, dynamic>{
        'status': status,
        'deliveryStatus': normalized,
        'updatedAt': nowIso,
      };
      if (historyEntry != null) {
        orderUpdates['statusHistory'] = FieldValue.arrayUnion([
          historyEntry.toMap(),
        ]);
      }
      await _db.collection('orders').doc(orderId).update(orderUpdates);

      final deliveryRef = _db.collection('deliveries').doc(orderId);
      final deliverySnap = await deliveryRef.get();
      if (deliverySnap.exists) {
        final deliveryUpdates = <String, dynamic>{
          'deliveryStatus': normalized,
          if (!DeliveryConstants.gpsTrackableStatuses.contains(normalized))
            'trackingActive': false,
          'updatedAt': nowIso,
        };
        if (historyEntry != null) {
          deliveryUpdates['statusHistory'] = FieldValue.arrayUnion([
            historyEntry.toMap(),
          ]);
        }
        await deliveryRef.update(deliveryUpdates);
      }
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Atomically cancels a valid order, restores stock once, and stops delivery tracking.
  Future<void> cancelOrder(
    StoreOrder order, {
    bool byAdmin = false,
  }) async {
    try {
      await _db.runTransaction((tx) async {
        final orderRef = _db.collection('orders').doc(order.id);
        final orderSnap = await tx.get(orderRef);
        if (!orderSnap.exists || orderSnap.data() == null) {
          throw const AppException('Order not found.');
        }

        final orderData = orderSnap.data()!;
        final currentStatus = (orderData['status'] ?? '').toString();
        if (currentStatus == 'Cancelled') {
          throw const AppException('This order has already been cancelled.');
        }
        final canCancel = currentStatus == 'Pending' ||
            (byAdmin &&
                DeliveryConstants.canTransition(
                  fromStatus: currentStatus,
                  toStatus: 'Cancelled',
                  role: 'admin',
                ));
        if (!canCancel) {
          throw AppException(
            byAdmin
                ? 'Orders in status "$currentStatus" cannot be cancelled.'
                : 'Only Pending orders can be cancelled.',
          );
        }

        // Read all snapshots before writes (Firestore transaction rule).
        final deliveryRef = _db.collection('deliveries').doc(order.id);
        final deliverySnap = await tx.get(deliveryRef);

        final assignedDriverId = (orderData['driverId'] ?? '').toString();
        DocumentReference<Map<String, dynamic>>? driverRef;
        DocumentSnapshot<Map<String, dynamic>>? driverSnap;
        if (assignedDriverId.isNotEmpty) {
          driverRef = _db.collection('drivers').doc(assignedDriverId);
          driverSnap = await tx.get(driverRef);
        }

        final stockRestores = <DocumentReference<Map<String, dynamic>>, int>{};
        final quantities = <String, int>{};
        for (final item in StoreOrder.fromMap(order.id, orderData).items) {
          if (item.quantity <= 0) continue;
          quantities.update(item.productId, (q) => q + item.quantity,
              ifAbsent: () => item.quantity);
        }
        for (final entry in quantities.entries) {
          final productRef = _db.collection('products').doc(entry.key);
          final productSnap = await tx.get(productRef);
          if (productSnap.exists && productSnap.data() != null) {
            final currentStock = (productSnap.data()!['stock'] as num? ?? 0).toInt();
            stockRestores[productRef] = currentStock + entry.value;
          }
        }

        final nowIso = DateTime.now().toUtc().toIso8601String();
        final cancelEntry = StatusHistoryEntry(
          previousStatus: currentStatus,
          newStatus: 'Cancelled',
          updatedBy: byAdmin ? 'admin' : order.userId,
          updatedByRole: byAdmin ? 'admin' : 'customer',
          updatedAt: DateTime.now(),
          notes:
              byAdmin ? 'Cancelled by administrator' : 'Cancelled by customer',
        ).toMap();

        for (final entry in stockRestores.entries) {
          tx.update(entry.key, {
            'stock': entry.value,
            'updatedAt': nowIso,
          });
        }

        tx.update(orderRef, {
          'status': 'Cancelled',
          'deliveryStatus': 'Cancelled',
          'statusHistory': FieldValue.arrayUnion([cancelEntry]),
          'updatedAt': nowIso,
        });

        if (deliverySnap.exists) {
          tx.update(deliveryRef, {
            'deliveryStatus': 'Cancelled',
            'trackingActive': false,
            'driverLatitude': FieldValue.delete(),
            'driverLongitude': FieldValue.delete(),
            'driverLocationUpdatedAt': FieldValue.delete(),
            'statusHistory': FieldValue.arrayUnion([cancelEntry]),
            'updatedAt': nowIso,
          });
        }

        if (driverRef != null && driverSnap != null && driverSnap.exists) {
          final activeIds = List<String>.from(
            driverSnap.data()?['activeOrderIds'] ?? const [],
          )..remove(order.id);
          final online = driverSnap.data()?['isOnline'] as bool? ?? false;
          tx.update(driverRef, {
            'activeOrderIds': activeIds,
            'availabilityStatus': !online
                ? 'Offline'
                : (activeIds.isNotEmpty ? 'On Delivery' : 'Available'),
            'updatedAt': nowIso,
          });
        }
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> updatePaymentStatus(String orderId, String paymentStatus) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _db.collection('orders').doc(orderId).update({
        'paymentStatus': paymentStatus,
        'updatedAt': nowIso,
      });
      final deliveryRef = _db.collection('deliveries').doc(orderId);
      final deliverySnap = await deliveryRef.get();
      if (deliverySnap.exists) {
        await deliveryRef.update({
          'paymentStatus': paymentStatus,
          if (paymentStatus == 'Paid') 'codAmountToCollect': 0.0,
          'updatedAt': nowIso,
        });
      }
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Store Payment Settings (ABA / ACLEDA)
  // ---------------------------------------------------------------------------

  Future<BankPaymentSettings> fetchBankPaymentSettings() async {
    try {
      final snap = await _db.collection('settings').doc('payments').get();
      if (!snap.exists || snap.data() == null) {
        return const BankPaymentSettings();
      }
      return BankPaymentSettings.fromMap(snap.data()!);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> saveBankPaymentSettings(BankPaymentSettings settings) async {
    try {
      await _db.collection('settings').doc('payments').set({
        ...settings.toMap(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Customers (Admin)
  // ---------------------------------------------------------------------------

  Future<List<AppUser>> fetchCustomers() async {
    try {
      final snap = await _db.collection('users').get();
      final users = snap.docs
          .map((d) => AppUser.fromMap(d.id, d.data()))
          .where((u) => !u.isAdmin)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return users;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
