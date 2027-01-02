import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_shoe_store/core/constants/delivery_constants.dart';
import 'package:smart_shoe_store/models/cart_item.dart';
import 'package:smart_shoe_store/models/delivery_record.dart';
import 'package:smart_shoe_store/models/driver_profile.dart';
import 'package:smart_shoe_store/models/product.dart';
import 'package:smart_shoe_store/models/store_order.dart';
import 'package:smart_shoe_store/providers/cart_provider.dart';
import 'package:smart_shoe_store/providers/delivery_provider.dart';
import 'package:smart_shoe_store/providers/order_provider.dart';
import 'package:smart_shoe_store/services/delivery_service.dart';
import 'package:smart_shoe_store/services/firestore_service.dart';
import 'package:smart_shoe_store/widgets/delivery_map_panel.dart';

final _now = DateTime(2027, 1, 2, 12);
StoreOrder _order({String status = 'Out for Delivery', String driver = 'driver1',
    double? lat = 11.54, double? lng = 104.91, String customer = 'customer1'}) => StoreOrder(
  id: 'order1', userId: customer, customerName: 'QA', phone: '',
  address: 'QA written address', items: const [], subtotal: 10, deliveryFee: 1,
  discount: 0, total: 11, status: status, deliveryStatus: status,
  createdAt: _now, driverId: driver, deliveryLatitude: lat, deliveryLongitude: lng,
);

DeliveryRecord _record({String driver = 'driver1', String customer = 'customer1',
    bool tracking = true, DateTime? updatedAt, String status = 'Out for Delivery'}) =>
    DeliveryRecord(
      orderId: 'order1', customerId: customer, driverId: driver,
      deliveryStatus: status, trackingActive: tracking,
      driverLatitude: 11.56, driverLongitude: 104.92,
      driverLocationUpdatedAt: updatedAt ?? _now,
    );

class _OrdersSource implements FirestoreService {
  final admin = StreamController<List<StoreOrder>>.broadcast();
  final customer = StreamController<List<StoreOrder>>.broadcast();
  String? queriedUser;
  @override
  Stream<List<StoreOrder>> watchAllOrders() => admin.stream;
  @override
  Stream<List<StoreOrder>> watchOrdersForUser(String userId) {
    queriedUser = userId;
    return customer.stream;
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DeliveriesSource implements DeliveryService {
  final records = StreamController<List<DeliveryRecord>>.broadcast();
  final drivers = StreamController<List<DriverProfile>>.broadcast();
  @override
  Stream<List<DeliveryRecord>> watchAllDeliveries() => records.stream;
  @override
  Stream<List<DriverProfile>> watchAllDrivers() => drivers.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('Default map tiles do not require a CARTO API key and include attribution', () {
    expect(DeliveryConstants.mapTileUrl,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(DeliveryConstants.mapAttribution, '© OpenStreetMap contributors');
    expect(Uri.parse(DeliveryConstants.mapAttributionUrl).host,
        'www.openstreetmap.org');
  });

  test('Map never invents a destination or accepts invalid coordinate pairs', () {
    final data = DeliveryMapData.fromOrder(_order(lat: null, lng: null), null, now: _now);
    expect(data.destination, isNull);
    expect(data.driver, isNull);
    expect(deliveryPoint(91, 104), isNull);
    expect(deliveryPoint(double.nan, 104), isNull);
    expect(deliveryPoint(11, null), isNull);
    expect(deliveryPoint(11.54, 104.91), isNotNull);
  });

  test('Live, stale, disconnected and ended deliveries are distinct', () {
    final record = _record();
    final live = DeliveryMapData.fromOrder(_order(), record, now: _now);
    expect(live.driver, isNotNull);
    expect(live.statusLabel, 'Live GPS');
    expect(live.destination!.latitude, 11.54);
    final stale = DeliveryMapData.fromOrder(_order(), record,
        now: _now.add(const Duration(minutes: 3)));
    expect(stale.statusLabel, 'Last known GPS');
    expect(stale.stale, isTrue);
    final offline = DeliveryMapData.fromOrder(_order(), record,
        now: _now, disconnected: true);
    expect(offline.statusLabel, 'Connection interrupted');
    expect(offline.stale, isTrue);
    expect(DeliveryMapData.fromOrder(_order(status: 'Delivered'), record).driver, isNull);
    expect(DeliveryMapData.fromOrder(_order(status: 'Cancelled'), record).driver, isNull);
    expect(DeliveryMapData.fromOrder(_order(), _record(driver: 'old-driver')).driver, isNull);
    expect(DeliveryMapData.fromOrder(_order(), _record(customer: 'other')).driver, isNull);
    expect(DeliveryMapData.fromOrder(_order(), _record(tracking: false)).driver, isNull);
  });

  test('Road directions use the genuine pin or explicit written address', () {
    final order = _order();
    final uri = deliveryDirectionsUri(order, deliveryPoint(11.54, 104.91));
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/dir/');
    expect(uri.queryParameters['destination'], '11.54,104.91');
    expect(deliveryDirectionsUri(order, null).queryParameters['destination'], order.address);
  });

  testWidgets('Missing pin displays an honest empty state instead of a map marker', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DeliveryMapPanel(
      order: _order(lat: null, lng: null), showDirections: true,
    ))));
    expect(find.text('No verified map location yet.'), findsOneWidget);
    expect(find.text('Waiting for driver GPS'), findsOneWidget);
    expect(find.text('Find written address in Maps'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Admin and customer order feeds update without refresh and remain scoped', () async {
    final source = _OrdersSource();
    final provider = OrderProvider(firestoreService: source, enableFirebase: false);
    addTearDown(() async {
      provider.dispose();
      await source.admin.close();
      await source.customer.close();
    });
    provider.bindAdminOrders();
    source.admin.add([_order(status: 'Pending')]);
    await _flush();
    expect(provider.orders.single.status, 'Pending');
    source.admin.add([_order(status: 'Delivered')]);
    await _flush();
    expect(provider.orders.single.status, 'Delivered');
    provider.bindCustomerOrders('customer1');
    expect(source.queriedUser, 'customer1');
    source.customer.add([_order(), _order(customer: 'other')]);
    await _flush();
    expect(provider.orders.single.userId, 'customer1');
    provider.stopOrderFeed(scope: 'customer:customer1');
    source.customer.add([]);
    await _flush();
    expect(provider.orders.length, 1);
  });

  test('Admin delivery records and driver availability update from scoped feeds', () async {
    final source = _DeliveriesSource();
    final provider = DeliveryProvider(deliveryService: source, enableFirebase: false);
    addTearDown(() async {
      provider.dispose();
      await source.records.close();
      await source.drivers.close();
    });
    provider.bindAdminDeliveryFeed();
    source.records.add([_record()]);
    await _flush();
    expect(provider.allDeliveries.single.driverLatitude, 11.56);
    source.records.add([_record(status: 'Delivered', tracking: false)]);
    await _flush();
    expect(provider.allDeliveries.single.deliveryStatus, 'Delivered');
    provider.stopAdminDeliveryFeed();
    source.records.add([]);
    await _flush();
    expect(provider.allDeliveries.length, 1);
  });

  test('Different sizes of the same shoe cannot exceed actual combined stock', () async {
    final shoe = ShoeProduct(id: 'shoe1', name: 'QA Shoe', description: '',
      brand: 'QA', categoryId: 'qa', price: 10, stock: 2);
    final orderProvider = OrderProvider(enableFirebase: false);
    final cart = CartProvider(enableFirebase: false);
    addTearDown(orderProvider.dispose);
    addTearDown(cart.dispose);
    await expectLater(orderProvider.placeOrder(
      userId: 'customer1', name: 'QA', phone: '012345678', address: 'QA',
      cart: cart, directItems: [
        CartItem(product: shoe, size: '40', color: 'Black', quantity: 2),
        CartItem(product: shoe, size: '41', color: 'Black', quantity: 1),
      ],
    ), throwsA(isA<Exception>()));
    expect(orderProvider.orders, isEmpty);
  });
}
