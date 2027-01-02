import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_shoe_store/admin/admin_dashboard_screen.dart';
import 'package:smart_shoe_store/admin/admin_products_screen.dart';
import 'package:smart_shoe_store/admin/admin_categories_screen.dart';
import 'package:smart_shoe_store/admin/admin_delivery_screen.dart';
import 'package:smart_shoe_store/admin/admin_shell.dart';
import 'package:smart_shoe_store/config/theme.dart';
import 'package:smart_shoe_store/models/app_user.dart';
import 'package:smart_shoe_store/models/product.dart';
import 'package:smart_shoe_store/models/category.dart';
import 'package:smart_shoe_store/core/errors/app_exception.dart';
import 'package:smart_shoe_store/services/firestore_service.dart';
import 'package:smart_shoe_store/services/storage_service.dart';
import 'package:smart_shoe_store/models/store_order.dart';
import 'package:smart_shoe_store/providers/auth_provider.dart';
import 'package:smart_shoe_store/providers/category_provider.dart';
import 'package:smart_shoe_store/providers/delivery_provider.dart';
import 'package:smart_shoe_store/providers/order_provider.dart';
import 'package:smart_shoe_store/providers/product_provider.dart';
import 'package:smart_shoe_store/providers/theme_provider.dart';

ShoeProduct _shoe(String id, {bool active = true}) => ShoeProduct(
  id: id,
  name: active ? 'Active test shoe' : 'Archived test shoe',
  description: '',
  brand: 'QA',
  categoryId: 'test',
  price: 20,
  stock: 30,
  active: active,
);

StoreOrder _order(String id, DateTime date, double total,
    {String status = 'Delivered', String paymentStatus = 'Paid'}) => StoreOrder(
  id: id,
  userId: 'qa-customer',
  customerName: 'Test Customer',
  phone: '',
  address: '',
  items: const [],
  subtotal: total,
  deliveryFee: 0,
  discount: 0,
  total: total,
  status: status,
  paymentStatus: paymentStatus,
  createdAt: date,
);

Widget _app(Widget child, {bool dark = false, OrderProvider? orders,
    ProductProvider? products, CategoryProvider? categories}) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(listenToAuth: false)
          ..profile = AppUser(
            id: 'qa-admin', name: 'Test Admin', email: 'qa@example.test',
            phone: '', role: 'admin', createdAt: DateTime(2026),
          )),
        ChangeNotifierProvider(create: (_) => categories ?? CategoryProvider(enableFirebase: false)),
        ChangeNotifierProvider(create: (_) => DeliveryProvider(enableFirebase: false)),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => orders ?? OrderProvider(enableFirebase: false)),
        ChangeNotifierProvider(create: (_) => products ?? ProductProvider(enableFirebase: false)),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: child,
      ),
    );

void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}

class _DeletionFirestore implements FirestoreService {
  List<ShoeProduct> products = [];
  List<ShoeCategory> categories = [];
  List<StoreOrder> orders = [];
  Completer<List<ShoeProduct>>? productRead;
  bool failProduct = false;
  bool failCategory = false;
  bool failArchive = false;
  int productDeletes = 0;
  int categoryDeletes = 0;
  final List<bool> archiveWrites = [];

  @override
  Future<List<ShoeProduct>> fetchProducts({bool activeOnly = true}) async {
    if (productRead != null) return productRead!.future;
    return products.where((p) => !activeOnly || p.active).toList();
  }

  @override
  Future<void> deleteProduct(String id) async {
    productDeletes++;
    if (failProduct) throw const AppException('Product has an open order.');
    products = products.map((p) => p.id == id ? p.copyWith(active: false) : p).toList();
  }

  @override
  Future<List<ShoeCategory>> fetchCategories({bool activeOnly = true}) async =>
      categories.where((c) => !activeOnly || c.active).toList();

  @override
  Future<void> deleteCategory(String id) async {
    categoryDeletes++;
    if (failCategory || products.any((p) => p.active && p.categoryId == id)) {
      throw const AppException('Category still has active products.');
    }
    categories = categories.where((c) => c.id != id).toList();
  }

  @override
  Future<List<StoreOrder>> fetchAllOrders() async => List.of(orders);

  @override
  Future<void> setDeliveryArchived(String orderId, bool archived, {
    required String adminUid,
  }) async {
    if (failArchive) throw const AppException('Permission denied.');
    archiveWrites.add(archived);
    orders = orders.map((o) => o.id == orderId
        ? o.copyWith(deliveryArchived: archived) : o).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DeletionStorage implements StorageService {
  final List<String> deleted = [];
  bool fail = false;
  @override
  Future<void> deleteImage({
    required String imageUrl,
    String? publicId,
    required String target,
    required String entityId,
  }) async {
    deleted.add(imageUrl);
    if (fail) throw const AppException('Media cleanup unavailable.');
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Dashboard uses real totals and clean month ticks; range and payment actions work',
      (tester) async {
    _size(tester, 1440, 1000);
    final now = DateTime.now();
    final orders = OrderProvider(enableFirebase: false)..orders = [
      _order('valid', now, 100, paymentStatus: 'Awaiting Verification'),
      _order('cancelled', now, 999, status: 'Cancelled'),
      _order('older', DateTime(now.year, now.month - 4, 15), 50),
    ];
    final products = ProductProvider(enableFirebase: false)..products = [
      _shoe('active'), _shoe('inactive', active: false),
    ];
    int? selected;
    await tester.pumpWidget(_app(
      Scaffold(body: AdminDashboardScreen(onNavigateTab: (i) => selected = i)),
      orders: orders, products: products,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Total Products'), findsOneWidget);
    expect(find.text('Store Analytics Overview'), findsOneWidget);
    final revenue = tester.widget<LineChart>(find.byType(LineChart)).data;
    final bars = tester.widget<BarChart>(find.byType(BarChart)).data;
    expect(revenue.minY, 0);
    expect(revenue.lineBarsData.single.isCurved, isFalse);
    expect(revenue.titlesData.bottomTitles.sideTitles.interval, 1);
    expect(revenue.lineBarsData.single.spots.length, 6);
    expect(revenue.lineBarsData.single.spots.last.y, 100);
    expect(revenue.lineBarsData.single.spots[1].y, 50);
    expect(bars.barGroups.last.barRods.single.toY, 1);
    expect(find.textContaining('awaiting verification'), findsOneWidget);
    await tester.tap(find.text('Review Payments'));
    await tester.pumpAndSettle();
    expect(selected, 5);
    await tester.tap(find.text('Last 3 months'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.widget<LineChart>(find.byType(LineChart))
        .data.lineBarsData.single.spots.length, 3);
    expect(tester.widget<BarChart>(find.byType(BarChart)).data.barGroups.length, 3);
    await tester.tap(find.text('View reports'));
    expect(selected, 8);
  });

  testWidgets('Desktop navigation collapses, expands and opens product management',
      (tester) async {
    _size(tester, 1440, 900);
    await tester.pumpWidget(_app(const AdminShell()));
    await tester.pumpAndSettle();
    expect(find.text('M3 Shoes Store'), findsOneWidget);
    await tester.tap(find.byTooltip('Collapse navigation'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Products'), findsOneWidget);
    await tester.tap(find.byTooltip('Expand navigation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();
    expect(find.text('Product Management'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile drawer and dark dashboard work without layout exceptions',
      (tester) async {
    _size(tester, 390, 844);
    await tester.pumpWidget(_app(const AdminShell(), dark: true));
    await tester.pumpAndSettle();
    expect(find.text('Store Analytics Overview'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('M3 Shoes Store'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(Drawer),
        matching: find.text('Dashboard')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(LineChart), 400);
    await tester.pumpAndSettle();
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Soft-deleted products stay out of the active admin list',
      (tester) async {
    _size(tester, 1100, 850);
    final products = ProductProvider(enableFirebase: false)..products = [
      _shoe('active'), _shoe('inactive', active: false),
    ];
    await tester.pumpWidget(_app(const AdminProductsScreen(), products: products));
    await tester.pumpAndSettle();
    expect(find.text('Active test shoe'), findsOneWidget);
    expect(find.text('Archived test shoe'), findsNothing);
    expect(products.products.length, 2);
    expect(tester.takeException(), isNull);
  });

  test('Product deletion preserves historical images and defeats a stale refresh', () async {
    final product = _shoe('p1').copyWith(images: ['https://example.test/shoe.jpg']);
    final db = _DeletionFirestore()..products = [product];
    final media = _DeletionStorage();
    final provider = ProductProvider(enableFirebase: false, firestoreService: db, storageService: media)
      ..products = [product];
    db.productRead = Completer<List<ShoeProduct>>();
    final stale = provider.load(activeOnly: false);
    await provider.delete(product.id);
    expect(provider.products, isEmpty);
    expect(db.products.single.active, isFalse);
    expect(media.deleted, isEmpty);
    db.productRead!.complete([product]);
    await stale;
    expect(provider.products, isEmpty);
    expect(provider.isDeleting(product.id), isFalse);
  });

  test('Failed product deletion leaves product visible and unlocks the action', () async {
    final product = _shoe('p1');
    final db = _DeletionFirestore()..products = [product]..failProduct = true;
    final provider = ProductProvider(enableFirebase: false, firestoreService: db)..products = [product];
    await expectLater(provider.delete(product.id), throwsA(isA<AppException>()));
    expect(provider.products.single.id, product.id);
    expect(provider.isDeleting(product.id), isFalse);
  });

  testWidgets('Admin can confirm product deletion and see the successful removal', (tester) async {
    _size(tester, 1100, 850);
    final product = _shoe('p1');
    final db = _DeletionFirestore()..products = [product];
    final provider = ProductProvider(enableFirebase: false, firestoreService: db)..products = [product];
    await tester.pumpWidget(_app(const AdminProductsScreen(), products: provider));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(db.productDeletes, 1);
    expect(find.text(product.name), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Category deletion does not orphan products and reports a media cleanup error', () async {
    final category = const ShoeCategory(id: 'test', name: 'Test Category',
        imageUrl: 'https://example.test/category.png');
    final product = _shoe('p1');
    final db = _DeletionFirestore()..categories = [category]..products = [product];
    final storage = _DeletionStorage()..fail = true;
    final provider = CategoryProvider(enableFirebase: false, firestoreService: db, storageService: storage)
      ..categories = [category];
    await expectLater(provider.delete(category.id), throwsA(isA<AppException>()));
    expect(provider.categories.single.id, category.id);
    expect(storage.deleted, isEmpty);
    db.products = [];
    expect(await provider.delete(category.id), isFalse);
    expect(provider.categories, isEmpty);
    expect(db.categories, isEmpty);
    expect(storage.deleted, [category.imageUrl]);
    expect(provider.isDeleting(category.id), isFalse);
  });

  testWidgets('Admin can delete an empty category but not one containing products', (tester) async {
    _size(tester, 1100, 850);
    const category = ShoeCategory(id: 'test', name: 'Test Category');
    final product = _shoe('p1');
    final db = _DeletionFirestore()..categories = [category]..products = [product];
    final categories = CategoryProvider(enableFirebase: false, firestoreService: db)..categories = [category];
    final products = ProductProvider(enableFirebase: false, firestoreService: db)..products = [product];
    await tester.pumpWidget(_app(const AdminCategoriesScreen(), products: products, categories: categories));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(db.categoryDeletes, 0);
    expect(find.textContaining('Move or delete the 1 active product'), findsOneWidget);
    await products.delete(product.id);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(db.categoryDeletes, 1);
    expect(find.text(category.name), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Only terminal, settled deliveries can be archived and orders survive archive/restore', () async {
    final delivered = _order('done', DateTime(2027), 50);
    final active = _order('active', DateTime(2027), 30, status: 'Out for Delivery');
    final unpaid = _order('cash', DateTime(2027), 50).copyWith(codCollectedAmount: 50, codSettled: false);
    final verifying = _order('verify', DateTime(2027), 20, paymentStatus: 'Awaiting Verification');
    final db = _DeletionFirestore()..orders = [delivered, active, unpaid, verifying];
    final provider = OrderProvider(enableFirebase: false, firestoreService: db)..orders = List.of(db.orders);
    expect(active.copyWith(deliveryArchived: true).isDeliveryArchived, isFalse);
    for (final blocked in [active, unpaid, verifying]) {
      await expectLater(provider.setDeliveryArchived(blocked.id, true, adminUid: 'admin'),
          throwsA(isA<AppException>()));
    }
    expect(db.archiveWrites, isEmpty);
    db.failArchive = true;
    await expectLater(provider.setDeliveryArchived(delivered.id, true, adminUid: 'admin'),
        throwsA(isA<AppException>()));
    expect(provider.orders.first.isDeliveryArchived, isFalse);
    db.failArchive = false;
    await provider.setDeliveryArchived(delivered.id, true, adminUid: 'admin');
    final archived = provider.orders.first;
    expect(archived.isDeliveryArchived, isTrue);
    expect(StoreOrder.fromMap(archived.id, archived.toMap()).isDeliveryArchived, isTrue);
    expect(archived.total, delivered.total);
    expect(archived.paymentStatus, delivered.paymentStatus);
    expect(provider.orders.length, 4);
    await provider.setDeliveryArchived(delivered.id, false, adminUid: 'admin');
    expect(provider.orders.first.isDeliveryArchived, isFalse);
    expect(db.archiveWrites, [true, false]);
  });

  testWidgets('Delivery archive hides the dispatch entry and restores it from archived view', (tester) async {
    _size(tester, 1200, 950);
    final delivered = _order('done', DateTime(2027), 50);
    final db = _DeletionFirestore()..orders = [delivered];
    final provider = OrderProvider(enableFirebase: false, firestoreService: db)..orders = [delivered];
    await tester.pumpWidget(_app(const AdminDeliveryScreen(), orders: provider));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive delivery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Order #done'), findsNothing);
    await tester.tap(find.text('Archived deliveries (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Order #done'), findsOneWidget);
    await tester.tap(find.text('Restore delivery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Order #done'), findsNothing);
    await tester.tap(find.text('Archived deliveries (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Order #done'), findsOneWidget);
    expect(provider.orders.single.status, 'Delivered');
    expect(tester.takeException(), isNull);
  });

}
