import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/delivery_constants.dart';
import '../core/constants/payment_methods.dart';
import '../core/errors/app_exception.dart';
import '../models/cart_item.dart';
import '../models/delivery_record.dart';
import '../models/store_order.dart';
import '../services/firestore_service.dart';
import 'cart_provider.dart';

class MonthlyOrderStat {
  final String label;
  final int orderCount;
  final double revenue;

  const MonthlyOrderStat({
    required this.label,
    required this.orderCount,
    required this.revenue,
  });
}

/// Manages customer order placement, history, admin fulfillment, and analytics.
class OrderProvider extends ChangeNotifier {
  final FirestoreService? _firestore;

  List<StoreOrder> orders = [];
  BankPaymentSettings paymentSettings = const BankPaymentSettings();
  bool loading = false;
  String? errorMessage;
  StreamSubscription<List<StoreOrder>>? _orderFeed;
  String? _feedScope;
  int _feedGeneration = 0;
  int _feedRevision = 0;
  final Set<String> _archivingDeliveries = {};
  bool isArchivingDelivery(String orderId) => _archivingDeliveries.contains(orderId);

  bool get hasLiveOrderFeed => _orderFeed != null;

  void bindAdminOrders() => _bindOrders('admin', null);
  void bindCustomerOrders(String userId) => _bindOrders('customer:$userId', userId);

  void _bindOrders(String scope, String? userId) {
    if (_firestore == null || _feedScope == scope) return;
    stopOrderFeed();
    _feedScope = scope;
    final generation = _feedGeneration;
    orders = [];
    loading = true;
    errorMessage = null;
    notifyListeners();
    final stream = userId == null ? _firestore.watchAllOrders() : _firestore.watchOrdersForUser(userId);
    _orderFeed = stream.listen((value) {
      if (generation != _feedGeneration) return;
      _feedRevision++;
      orders = userId == null ? value : value.where((o) => o.userId == userId).toList();
      loading = false;
      errorMessage = null;
      notifyListeners();
    }, onError: (Object error) {
      if (generation != _feedGeneration) return;
      loading = false;
      errorMessage = AppException.fromError(error).message;
      notifyListeners();
    });
  }

  void stopOrderFeed({String? scope}) {
    if (scope != null && _feedScope != scope) return;
    _feedGeneration++;
    _orderFeed?.cancel();
    _orderFeed = null;
    _feedScope = null;
  }

  @override
  void dispose() {
    stopOrderFeed();
    super.dispose();
  }


  OrderProvider(
      {FirestoreService? firestoreService, bool enableFirebase = true})
      : _firestore = enableFirebase
            ? (firestoreService ?? FirestoreService())
            : firestoreService;

  double get totalRevenue => orders
      .where((o) => o.status != 'Cancelled')
      .fold<double>(0, (sum, o) => sum + o.total);

  int countByStatus(String status) =>
      orders.where((o) => o.status == status).length;

  int get pendingPaymentVerificationCount => orders
      .where(
        (o) =>
            o.paymentStatus == 'Awaiting Verification' &&
            o.status != 'Cancelled',
      )
      .length;

  int orderCountForUser(String userId) =>
      orders.where((o) => o.userId == userId).length;

  Future<String> placeOrder({
    required String userId,
    required String name,
    required String phone,
    required String address,
    required CartProvider cart,
    List<CartItem>? directItems,
    String paymentMethod = 'Cash On Delivery',
    String paymentStatus = 'Unpaid',
    String? paymentReference,
    String? promoCode,
    String deliveryZoneId = '',
    double? deliveryFeeOverride,
    double? freeShippingThreshold,
    double? deliveryLatitude,
    double? deliveryLongitude,
    String deliveryNotes = '',
  }) async {
    final sourceItems = directItems ?? cart.items;
    if (sourceItems.isEmpty) {
      throw const AppException('Your cart is empty.');
    }

    final quantities = <String, int>{};
    for (final item in sourceItems) {
      if (item.quantity <= 0 || !item.product.active) {
        throw const AppException('Your cart contains an unavailable product.');
      }
      quantities.update(item.product.id, (q) => q + item.quantity,
          ifAbsent: () => item.quantity);
    }
    for (final item in sourceItems) {
      if (item.product.stock < quantities[item.product.id]!) {
        throw AppException('Only ${item.product.stock} left in stock for ${item.product.name}.');
      }
    }

    final totals = CartTotals.fromItems(
      sourceItems,
      promoCode: promoCode,
      deliveryFeeOverride: deliveryFeeOverride,
      freeShippingThreshold: freeShippingThreshold,
    );
    final id = 'SSS-${const Uuid().v4().substring(0, 6).toUpperCase()}';
    final orderItems = sourceItems
        .map(
          (i) => OrderItem(
            productId: i.product.id,
            name: i.product.name,
            image: i.product.images.isNotEmpty ? i.product.images.first : '',
            price: i.product.price,
            size: i.size,
            color: i.color,
            quantity: i.quantity,
          ),
        )
        .toList();

    final trimmedRef = paymentReference?.trim();
    final now = DateTime.now();
    final initialHistory = [
      StatusHistoryEntry(
        previousStatus: '',
        newStatus: 'Pending',
        updatedBy: userId,
        updatedByRole: 'customer',
        updatedAt: now,
        notes: 'Order placed by customer',
      ),
    ];

    final order = StoreOrder(
      id: id,
      userId: userId,
      customerName: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      items: orderItems,
      subtotal: totals.subtotal,
      deliveryFee: totals.deliveryFee,
      discount: totals.discount,
      total: totals.total,
      status: 'Pending',
      deliveryStatus: 'Pending',
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      paymentReference:
          (trimmedRef == null || trimmedRef.isEmpty) ? null : trimmedRef,
      createdAt: now,
      deliveryZoneId: deliveryZoneId.trim(),
      deliveryLatitude: deliveryLatitude,
      deliveryLongitude: deliveryLongitude,
      deliveryNotes: deliveryNotes.trim(),
      statusHistory: initialHistory,
    );

    if (_firestore != null) {
      await _firestore.createOrder(order);
    }
    if (!hasLiveOrderFeed) {
      orders = [order, ...orders.where((existing) => existing.id != id)];
    }
    if (directItems == null) {
      cart.clear();
    }
    notifyListeners();
    return id;
  }

  Future<StoreOrder?> cancelOrder(
    String orderId, {
    bool byAdmin = false,
  }) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) {
      throw const AppException('Order not found.');
    }
    final target = orders[index];
    final canCancel = target.status == 'Pending' ||
        (byAdmin &&
            DeliveryConstants.canTransition(
              fromStatus: target.status,
              toStatus: 'Cancelled',
              role: 'admin',
            ));
    if (!canCancel) {
      throw AppException(
        byAdmin
            ? 'This order cannot be cancelled in status "${target.status}".'
            : 'Only Pending orders can be cancelled.',
      );
    }

    if (_firestore != null) {
      await _firestore.cancelOrder(target, byAdmin: byAdmin);
    }
    final nextHistory = [
      ...target.statusHistory,
      StatusHistoryEntry(
        previousStatus: target.status,
        newStatus: 'Cancelled',
        updatedBy: byAdmin ? 'admin' : target.userId,
        updatedByRole: byAdmin ? 'admin' : 'customer',
        updatedAt: DateTime.now(),
        notes: byAdmin ? 'Cancelled by administrator' : 'Cancelled by customer',
      ),
    ];
    final cancelled = target.copyWith(
      status: 'Cancelled',
      deliveryStatus: 'Cancelled',
      statusHistory: nextHistory,
    );
    if (!hasLiveOrderFeed) {
      final currentIndex = orders.indexWhere((o) => o.id == orderId);
      if (currentIndex != -1) orders[currentIndex] = cancelled;
      notifyListeners();
    }
    return cancelled;
  }

  Future<void> loadForUser(String userId) async {
    if (_firestore == null) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    final generation = _feedGeneration;
    final revision = _feedRevision;
    try {
      final result = await _firestore.fetchOrdersForUser(userId);
      if (generation == _feedGeneration && revision == _feedRevision) orders = result;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadAll() async {
    if (_firestore == null) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    final generation = _feedGeneration;
    final revision = _feedRevision;
    try {
      final result = await _firestore.fetchAllOrders();
      if (generation == _feedGeneration && revision == _feedRevision) orders = result;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> setDeliveryArchived(String orderId, bool archived, {
    required String adminUid,
  }) async {
    if (_firestore == null) {
      throw const AppException('Database is unavailable. Delivery was not changed.');
    }
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) throw const AppException('Order not found.');
    if (archived && !orders[index].canArchiveDelivery) {
      throw const AppException('Finish the delivery and settle outstanding payments first.');
    }
    if (!_archivingDeliveries.add(orderId)) {
      throw const AppException('This delivery is already being updated.');
    }
    final generation = _feedGeneration;
    notifyListeners();
    try {
      await _firestore.setDeliveryArchived(orderId, archived, adminUid: adminUid);
      if (generation == _feedGeneration) {
        final currentIndex = orders.indexWhere((o) => o.id == orderId);
        if (currentIndex != -1) {
          orders[currentIndex] = orders[currentIndex].copyWith(deliveryArchived: archived);
          _feedRevision++;
          notifyListeners();
        }
      }
    } catch (e) {
      throw AppException.fromError(e);
    } finally {
      _archivingDeliveries.remove(orderId);
      notifyListeners();
    }
  }

  Future<void> updateStatus(
    String orderId,
    String status, {
    String updatedBy = 'admin',
    String role = 'admin',
    String notes = '',
  }) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    final previous = index != -1 ? orders[index].status : '';
    final entry = StatusHistoryEntry(
      previousStatus: previous,
      newStatus: status,
      updatedBy: updatedBy,
      updatedByRole: role,
      updatedAt: DateTime.now(),
      notes: notes,
    );
    if (_firestore != null) {
      await _firestore.updateOrderStatus(
        orderId,
        status,
        historyEntry: entry,
      );
    }
    if (!hasLiveOrderFeed && index != -1) {
      orders[index] = orders[index].copyWith(
        status: status,
        deliveryStatus: DeliveryConstants.normalizeStatus(status),
        statusHistory: [...orders[index].statusHistory, entry],
      );
      notifyListeners();
    }
  }

  void upsertOrderLocally(StoreOrder updated) {
    final index = orders.indexWhere((o) => o.id == updated.id);
    if (index != -1) {
      orders[index] = updated;
    } else {
      orders = [updated, ...orders];
    }
    notifyListeners();
  }

  Future<void> updatePaymentStatus(
    String orderId,
    String paymentStatus,
  ) async {
    if (_firestore != null) {
      await _firestore.updatePaymentStatus(orderId, paymentStatus);
    }
    final index = orders.indexWhere((o) => o.id == orderId);
    if (!hasLiveOrderFeed && index != -1) {
      orders[index] = orders[index].copyWith(paymentStatus: paymentStatus);
      notifyListeners();
    }
  }

  Future<void> loadPaymentSettings() async {
    if (_firestore == null) return;
    try {
      paymentSettings = await _firestore.fetchBankPaymentSettings();
      notifyListeners();
    } catch (_) {
      // Keep default merchant configuration if settings doc cannot be loaded.
    }
  }

  Future<void> savePaymentSettings(BankPaymentSettings settings) async {
    if (_firestore != null) {
      await _firestore.saveBankPaymentSettings(settings);
    }
    paymentSettings = settings;
    notifyListeners();
  }

  /// Generates last 6 months analytics for Sales & Monthly Orders charts.
  List<MonthlyOrderStat> monthlyStats({int months = 6}) {
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    final buckets = <MonthlyOrderStat>[];

    for (int offset = months - 1; offset >= 0; offset--) {
      final target = DateTime(now.year, now.month - offset, 1);
      final matching = orders.where((o) =>
          o.createdAt.year == target.year &&
          o.createdAt.month == target.month &&
          o.status != 'Cancelled');
      final revenue = matching.fold<double>(0, (s, o) => s + o.total);
      buckets.add(
        MonthlyOrderStat(
          label: monthNames[target.month - 1],
          orderCount: matching.length,
          revenue: revenue,
        ),
      );
    }
    return buckets;
  }
}
