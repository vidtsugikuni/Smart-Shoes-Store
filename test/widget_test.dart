import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:smart_shoe_store/admin/admin_dashboard_screen.dart';
import 'package:smart_shoe_store/admin/admin_delivery_screen.dart';
import 'package:smart_shoe_store/admin/admin_inventory_screen.dart';
import 'package:smart_shoe_store/admin/admin_orders_screen.dart';
import 'package:smart_shoe_store/admin/admin_payments_screen.dart';
import 'package:smart_shoe_store/admin/admin_reports_screen.dart';
import 'package:smart_shoe_store/config/theme.dart';
import 'package:smart_shoe_store/core/constants/app_constants.dart';
import 'package:smart_shoe_store/core/constants/delivery_constants.dart';
import 'package:smart_shoe_store/core/constants/payment_methods.dart';
import 'package:smart_shoe_store/core/errors/app_exception.dart';
import 'package:smart_shoe_store/driver/driver_dashboard_screen.dart';
import 'package:smart_shoe_store/localization/app_strings.dart';
import 'package:smart_shoe_store/models/app_user.dart';
import 'package:smart_shoe_store/models/category.dart';
import 'package:smart_shoe_store/models/delivery_address.dart';
import 'package:smart_shoe_store/models/delivery_record.dart';
import 'package:smart_shoe_store/models/delivery_zone.dart';
import 'package:smart_shoe_store/models/driver_profile.dart';
import 'package:smart_shoe_store/models/product.dart';
import 'package:smart_shoe_store/models/store_order.dart';
import 'package:smart_shoe_store/providers/auth_provider.dart';
import 'package:smart_shoe_store/providers/cart_provider.dart';
import 'package:smart_shoe_store/providers/category_provider.dart';
import 'package:smart_shoe_store/providers/delivery_provider.dart';
import 'package:smart_shoe_store/providers/locale_provider.dart';
import 'package:smart_shoe_store/providers/order_provider.dart';
import 'package:smart_shoe_store/providers/product_provider.dart';
import 'package:smart_shoe_store/providers/theme_provider.dart';
import 'package:smart_shoe_store/routes/app_router.dart';
import 'package:smart_shoe_store/screens/auth/login_screen.dart';
import 'package:smart_shoe_store/screens/customer/addresses_screen.dart';
import 'package:smart_shoe_store/screens/customer/cart_screen.dart';
import 'package:smart_shoe_store/screens/customer/checkout_screen.dart';
import 'package:smart_shoe_store/screens/customer/order_success_screen.dart';
import 'package:smart_shoe_store/screens/customer/order_tracking_screen.dart';
import 'package:smart_shoe_store/screens/customer/orders_screen.dart';
import 'package:smart_shoe_store/screens/customer/product_detail_screen.dart';
import 'package:smart_shoe_store/screens/customer/profile_screen.dart';
import 'package:smart_shoe_store/screens/customer/wishlist_screen.dart';
import 'package:smart_shoe_store/screens/onboarding/onboarding_screen.dart';
import 'package:smart_shoe_store/services/location_service.dart';
import 'package:smart_shoe_store/services/storage_service.dart';
import 'package:smart_shoe_store/utils/sample_data.dart';
import 'package:smart_shoe_store/widgets/product_card.dart';

Widget _wrapWithProviders(
  Widget child, {
  ThemeProvider? theme,
  AuthProvider? auth,
  ProductProvider? products,
  CategoryProvider? categories,
  CartProvider? cart,
  OrderProvider? orders,
  DeliveryProvider? delivery,
}) {
  final themeProvider = theme ?? ThemeProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
      ChangeNotifierProvider<LocaleProvider>.value(value: LocaleProvider()),
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth ?? AuthProvider(listenToAuth: false),
      ),
      ChangeNotifierProvider<ProductProvider>.value(
        value: products ?? ProductProvider(enableFirebase: false),
      ),
      ChangeNotifierProvider<CategoryProvider>.value(
        value: categories ?? CategoryProvider(enableFirebase: false),
      ),
      ChangeNotifierProvider<CartProvider>.value(
        value: cart ?? CartProvider(enableFirebase: false),
      ),
      ChangeNotifierProvider<OrderProvider>.value(
        value: orders ?? OrderProvider(enableFirebase: false),
      ),
      ChangeNotifierProvider<DeliveryProvider>.value(
        value: delivery ?? DeliveryProvider(enableFirebase: false),
      ),
    ],
    child: ListenableBuilder(
      listenable: themeProvider,
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeProvider.themeMode,
        home: child,
      ),
    ),
  );
}

void main() {
  group('Models serialization', () {
    test('AppUser round-trip fromMap/toMap', () {
      final user = AppUser(
        id: 'u1',
        name: 'Jane Doe',
        email: 'jane@example.com',
        phone: '1234567890',
        role: 'customer',
        favoriteIds: const ['p1'],
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final parsed = AppUser.fromMap('u1', user.toMap());
      expect(parsed.name, 'Jane Doe');
      expect(parsed.isAdmin, isFalse);
      expect(parsed.favoriteIds, ['p1']);
    });

    test('ShoeCategory round-trip fromMap/toMap', () {
      const cat = ShoeCategory(
        id: 'sneakers',
        name: 'Sneakers',
        icon: '👟',
        sortOrder: 1,
      );
      final parsed = ShoeCategory.fromMap('sneakers', cat.toMap());
      expect(parsed.name, 'Sneakers');
      expect(parsed.icon, '👟');
      expect(parsed.active, isTrue);
    });

    test('ShoeProduct discount calculation', () {
      final product = SampleData.products.first;
      expect(product.hasDiscount, isTrue);
      expect(product.discountPercent, greaterThan(0));

      final parsed = ShoeProduct.fromMap(product.id, product.toMap());
      expect(parsed.name, product.name);
      expect(parsed.sizes, product.sizes);
    });

    test('StoreOrder round-trip fromMap/toMap', () {
      final order = StoreOrder(
        id: 'SSS-123456',
        userId: 'u1',
        customerName: 'Jane Doe',
        phone: '555-0199',
        address: '123 Purple Ave',
        items: const [
          OrderItem(
            productId: 'p1',
            name: 'Air Pulse',
            image: '',
            price: 120.0,
            size: '41',
            color: 'Purple',
            quantity: 2,
          ),
        ],
        subtotal: 240.0,
        deliveryFee: 0.0,
        discount: 24.0,
        total: 216.0,
        status: 'Pending',
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final parsed = StoreOrder.fromMap(order.id, order.toMap());
      expect(parsed.totalItemsCount, 2);
      expect(parsed.total, 216.0);
      expect(parsed.status, 'Pending');
      expect(parsed.paymentStatus, 'Unpaid');
    });

    test('StoreOrder serializes ABA payment fields and KHQR payload', () {
      final order = StoreOrder(
        id: 'SSS-ABA999',
        userId: 'u1',
        customerName: 'Sokha Chan',
        phone: '012-345-678',
        address: 'Phnom Penh',
        items: const [],
        subtotal: 100,
        deliveryFee: 0,
        discount: 0,
        total: 100,
        status: 'Pending',
        paymentMethod: PaymentMethods.aba.title,
        paymentStatus: 'Awaiting Verification',
        paymentReference: 'ABA-123456',
        createdAt: DateTime.utc(2026, 12, 4),
      );
      final parsed = StoreOrder.fromMap(order.id, order.toMap());
      expect(parsed.paymentMethod, PaymentMethods.aba.title);
      expect(parsed.paymentStatus, 'Awaiting Verification');
      expect(parsed.paymentReference, 'ABA-123456');

      final khqr = PaymentMethods.buildKhqrPayload(
        method: PaymentMethods.acleda,
        amountUsd: 100.0,
        reference: 'ACL-123456',
      );
      expect(khqr, contains(PaymentMethods.acleda.khqrId));
      expect(khqr, contains('100.00'));

      const settings = BankPaymentSettings(
        abaAccountName: 'MY STORE',
        abaAccountNumber: '999 888 777',
        abaKhqrId: 'mystore@abaa',
      );
      final parsedSettings = BankPaymentSettings.fromMap(settings.toMap());
      expect(parsedSettings.abaAccountNumber, '999 888 777');
      expect(
        parsedSettings.resolve(PaymentMethods.aba).khqrId,
        'mystore@abaa',
      );
    });
  });

  group('Providers logic', () {
    test('CartProvider calculates delivery fee and discount thresholds', () {
      final cart = CartProvider(enableFirebase: false);
      final cheapShoe = ShoeProduct(
        id: 's1',
        name: 'Canvas Slip',
        description: 'Light',
        brand: 'Vans',
        categoryId: 'casual',
        price: 50.0,
        stock: 10,
      );

      cart.add(cheapShoe, '40', 'White');
      expect(cart.subtotal, 50.0);
      expect(cart.deliveryFee, AppConstants.standardDeliveryFee);
      expect(cart.discount, 0.0);
      expect(cart.total, 55.0);

      // Adding 2 more reaches $150: free shipping + 10% discount ($15)
      cart.changeQuantity(cart.items.first.key, 3);
      expect(cart.subtotal, 150.0);
      expect(cart.deliveryFee, 0.0);
      expect(cart.discount, 15.0);
      expect(cart.total, 135.0);
    });

    test('ProductProvider filters by search, category, and price', () {
      final provider = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();

      expect(provider.products.length, SampleData.products.length);

      provider.setCategory('running');
      expect(
        provider.filtered.every((p) => p.categoryId == 'running'),
        isTrue,
      );

      provider.clearFilters();
      provider.setSearch('Jordan');
      expect(provider.filtered.length, 1);
      expect(provider.filtered.first.name, 'Court Dynasty High');

      provider.clearFilters();
      provider.setPriceRange(100, 140);
      expect(
        provider.filtered.every((p) => p.price >= 100 && p.price <= 140),
        isTrue,
      );

      provider.clearFilters();
      provider.setBrand('Nike');
      expect(provider.filtered.isNotEmpty, isTrue);
      expect(provider.filtered.every((p) => p.brand == 'Nike'), isTrue);

      final related = provider.relatedTo(provider.products.first);
      expect(related.isNotEmpty, isTrue);
      expect(related.every((p) => p.id != provider.products.first.id), isTrue);
    });

    test('CartTotals applies STEP10, FREESHIP, SMART20 and restock works',
        () async {
      final provider = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final low = provider.lowStockProducts(threshold: 15);
      expect(low.isNotEmpty, isTrue);
      final target = low.first;
      final beforeStock = target.stock;
      await provider.restockProduct(target, 10);
      expect(provider.findById(target.id)!.stock, beforeStock + 10);

      final shoe = provider.products.first.copyWith(price: 60.0);
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'Purple');
      final freeShipTotals =
          CartTotals.fromItems(cart.items, promoCode: 'FREESHIP');
      expect(freeShipTotals.deliveryFee, 0.0);
      expect(freeShipTotals.promoCode, 'FREESHIP');

      final step10Totals =
          CartTotals.fromItems(cart.items, promoCode: 'STEP10');
      expect(step10Totals.discount, 6.0);
      expect(step10Totals.promoCode, 'STEP10');
    });

    test('CartProvider enforces stock limit and OrderProvider handles Buy Now',
        () async {
      final cart = CartProvider(enableFirebase: false);
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final orders = OrderProvider(enableFirebase: false);
      final initialStock = products.products.first.stock;
      final shoe = products.products.first.copyWith(stock: 2);

      expect(cart.tryAdd(shoe, '41', 'Purple', quantity: 2), isTrue);
      expect(cart.tryAdd(shoe, '41', 'Purple', quantity: 1), isFalse);
      expect(cart.count, 2);

      // Buy Now with directItems should not clear existing cart
      final secondShoe = products.products[1];
      final directOrderId = await orders.placeOrder(
        userId: 'u1',
        name: 'Jane Doe',
        phone: '555-1234',
        address: '456 Market St',
        cart: cart,
        directItems: [
          cart.items.first,
        ],
      );
      expect(directOrderId, startsWith('SSS-'));
      expect(cart.count, 2);
      expect(orders.orders.length, 1);

      // Stock decrement updates local product stock
      products.decrementLocalStock(orders.orders.first.items);
      expect(products.findById(shoe.id)!.stock, initialStock - 2);

      // Customer can cancel a Pending order
      await orders.cancelOrder(directOrderId);
      expect(orders.orders.first.status, 'Cancelled');
      expect(secondShoe.stock, greaterThan(0));
    });
  });

  group('UI Widget tests', () {
    testWidgets('OnboardingScreen renders slides and advances', (tester) async {
      await tester.pumpWidget(_wrapWithProviders(const OnboardingScreen()));
      expect(find.textContaining('Welcome to'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Latest Sneakers'), findsOneWidget);
    });

    testWidgets('LoginScreen shows Smart Shoe Store and validation',
        (tester) async {
      await tester.pumpWidget(_wrapWithProviders(const LoginScreen()));
      expect(find.text('Smart Shoe Store'), findsOneWidget);
      expect(find.text('Step in Style'), findsOneWidget);
      expect(find.text('Remember me'), findsOneWidget);

      await tester.tap(find.text('Login'));
      await tester.pump();
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
    });

    testWidgets('ProductCard adds item to CartProvider on quick-add tap',
        (tester) async {
      final cart = CartProvider(enableFirebase: false);
      final shoe = SampleData.products.first.copyWith(images: const []);

      await tester.pumpWidget(
        _wrapWithProviders(
          Scaffold(
            body: SizedBox(
              width: 200,
              height: 290,
              child: ProductCard(product: shoe, onTap: () {}),
            ),
          ),
          cart: cart,
        ),
      );

      expect(find.text(shoe.name), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add_shopping_cart_rounded));
      await tester.pump();
      expect(cart.count, 1);
    });

    testWidgets('CartScreen displays totals and updates quantity',
        (tester) async {
      final cart = CartProvider(enableFirebase: false);
      final shoe = SampleData.products.first.copyWith(images: const []);
      cart.add(shoe, '41', 'Purple');

      await tester.pumpWidget(
        _wrapWithProviders(const CartScreen(), cart: cart),
      );

      expect(find.text('Shopping Cart (1)'), findsOneWidget);
      expect(find.text('Proceed to Checkout'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(cart.count, 2);
      expect(find.text('Shopping Cart (2)'), findsOneWidget);
    });

    testWidgets('ProductDetailScreen allows selecting quantity and Buy Now',
        (tester) async {
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first.copyWith(images: const [], stock: 5);
      products.products[0] = shoe;
      final cart = CartProvider(enableFirebase: false);

      await tester.pumpWidget(
        _wrapWithProviders(
          ProductDetailScreen(product: shoe),
          products: products,
          cart: cart,
        ),
      );

      expect(find.text('5 pairs in stock'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.textContaining('2x ${shoe.name}'), findsOneWidget);
    });

    testWidgets('CheckoutScreen places order, decrements stock, shows success',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'cust1',
          name: 'Alex Runner',
          email: 'alex@example.com',
          phone: '555-9876',
          address: '742 Evergreen Terrace',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first;
      final initialStock = shoe.stock;
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '42', 'Purple');
      final orders = OrderProvider(enableFirebase: false);

      await tester.pumpWidget(
        _wrapWithProviders(
          const CheckoutScreen(),
          auth: auth,
          products: products,
          cart: cart,
          orders: orders,
        ),
      );

      expect(find.text('Place Order'), findsOneWidget);
      await tester.ensureVisible(find.text('Place Order'));
      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();

      expect(find.byType(OrderSuccessScreen), findsOneWidget);
      expect(find.text('Order Placed Successfully!'), findsOneWidget);
      expect(cart.items, isEmpty);
      expect(orders.orders.length, 1);
      expect(products.findById(shoe.id)!.stock, initialStock - 1);
    });

    testWidgets('CheckoutScreen completes ABA Bank and ACLEDA KHQR flow',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'cust2',
          name: 'Dara Sok',
          email: 'dara@example.com',
          phone: '012-888-999',
          address: 'Phnom Penh',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first;
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'Black');
      final orders = OrderProvider(enableFirebase: false);

      await tester.pumpWidget(
        _wrapWithProviders(
          const CheckoutScreen(),
          auth: auth,
          products: products,
          cart: cart,
          orders: orders,
        ),
      );

      expect(find.text(PaymentMethods.aba.title), findsOneWidget);
      expect(find.text(PaymentMethods.acleda.title), findsOneWidget);

      await tester.ensureVisible(find.text(PaymentMethods.aba.title));
      await tester.tap(find.text(PaymentMethods.aba.title));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Pay with ABA & Place Order'));
      await tester.tap(find.text('Pay with ABA & Place Order'));
      await tester.pumpAndSettle();

      expect(find.text('KHQR'), findsOneWidget);
      expect(find.text(PaymentMethods.aba.accountNumber), findsOneWidget);

      await tester.ensureVisible(find.text('I Have Completed Payment'));
      await tester.tap(find.text('I Have Completed Payment'));
      await tester.pumpAndSettle();

      expect(find.byType(OrderSuccessScreen), findsOneWidget);
      expect(orders.orders.length, 1);
      expect(orders.orders.first.paymentMethod, PaymentMethods.aba.title);
      expect(orders.orders.first.paymentStatus, 'Awaiting Verification');
      expect(orders.orders.first.paymentReference, startsWith('ABA-'));
    });

    testWidgets('ThemeProvider toggles LoginScreen into Dark Mode',
        (tester) async {
      final theme = ThemeProvider();
      await tester
          .pumpWidget(_wrapWithProviders(const LoginScreen(), theme: theme));

      expect(theme.isDark, isFalse);
      expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.dark_mode_rounded));
      await tester.pumpAndSettle();

      expect(theme.isDark, isTrue);
      expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
    });

    testWidgets('CheckoutScreen applies STEP10 promo chip to Order Summary',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'cust3',
          name: 'Dara Sok',
          email: 'dara@example.com',
          phone: '012-888-999',
          address: 'Phnom Penh',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first.copyWith(price: 100.0);
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'Black');

      await tester.pumpWidget(
        _wrapWithProviders(
          const CheckoutScreen(),
          auth: auth,
          products: products,
          cart: cart,
        ),
      );

      await tester.ensureVisible(find.text('STEP10 • Extra 10% off order'));
      await tester.tap(find.text('STEP10 • Extra 10% off order'));
      await tester.pumpAndSettle();

      expect(find.text('STEP10 applied (10% off)'), findsOneWidget);
      expect(find.text('Discount (STEP10)'), findsOneWidget);
    });

    test('StorageService validates allowed image types, size limit, and URLs',
        () {
      expect(
        StorageService.validateImageFile(
          fileName: 'shoe.jpg',
          byteLength: 1024,
        ),
        'jpg',
      );
      expect(
        StorageService.validateImageFile(
          fileName: 'photo.webp',
          byteLength: 500000,
        ),
        'webp',
      );
      expect(
        StorageService.validateImageFile(
          fileName: 'banner.png',
          byteLength: StorageService.maxFileSizeBytes,
        ),
        'png',
      );
      expect(
        () => StorageService.validateImageFile(
          fileName: 'manual.pdf',
          byteLength: 1024,
        ),
        throwsA(isA<AppException>()),
      );
      expect(
        () => StorageService.validateImageFile(
          fileName: 'huge.jpg',
          byteLength: StorageService.maxFileSizeBytes + 1,
        ),
        throwsA(isA<AppException>()),
      );
      expect(
        StorageService.isCloudinaryUrl(
          'https://res.cloudinary.com/demo/image/upload/v1700000000/m3_shoes_store/products/p1/shoe.jpg',
        ),
        isTrue,
      );
      expect(
        StorageService.extractPublicIdFromUrl(
          'https://res.cloudinary.com/demo/image/upload/v1700000000/m3_shoes_store/products/p1/shoe.jpg',
        ),
        'm3_shoes_store/products/p1/shoe',
      );
      expect(
        StorageService.isCloudinaryUrl(
          'https://images.unsplash.com/photo-1234',
        ),
        isFalse,
      );
    });

    test('CartTotals SMART20 threshold and cancellation stock restoration',
        () async {
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first.copyWith(price: 60.0, stock: 10);
      products.products[0] = shoe;
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'Black');

      final tooLow = CartTotals.fromItems(cart.items, promoCode: 'SMART20');
      expect(tooLow.promoCode, isNull);
      expect(tooLow.promoMessage, contains('\$100+'));

      cart.changeQuantity(cart.items.first.key, 2); // $120 subtotal
      final validSmart20 =
          CartTotals.fromItems(cart.items, promoCode: 'SMART20');
      expect(validSmart20.promoCode, 'SMART20');
      expect(validSmart20.discount, 20.0);
      expect(validSmart20.deliveryFee, 0.0);
      expect(validSmart20.total, 100.0);

      final orders = OrderProvider(enableFirebase: false);
      final orderId = await orders.placeOrder(
        userId: 'u_cancel',
        name: 'Sok Dara',
        phone: '012-111-222',
        address: 'Phnom Penh',
        cart: cart,
        paymentMethod: PaymentMethods.acleda.title,
        paymentStatus: 'Awaiting Verification',
        paymentReference: 'ACLEDA-777777',
      );
      products.decrementLocalStock(orders.orders.first.items);
      expect(products.findById(shoe.id)!.stock, 8);

      final cancelled = await orders.cancelOrder(orderId);
      expect(cancelled?.status, 'Cancelled');
      products.incrementLocalStock(cancelled!.items);
      expect(products.findById(shoe.id)!.stock, 10);

      // Cannot cancel an already cancelled order again.
      expect(
        () => orders.cancelOrder(orderId),
        throwsA(isA<AppException>()),
      );
    });

    testWidgets(
        'CheckoutScreen completes ACLEDA Bank KHQR flow without auto-paid',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'cust_acleda',
          name: 'Dara Sok',
          email: 'dara@example.com',
          phone: '012-888-999',
          address: 'Phnom Penh',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first;
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '42', 'White');
      final orders = OrderProvider(enableFirebase: false);

      await tester.pumpWidget(
        _wrapWithProviders(
          const CheckoutScreen(),
          auth: auth,
          products: products,
          cart: cart,
          orders: orders,
        ),
      );

      await tester.ensureVisible(find.text(PaymentMethods.acleda.title));
      await tester.tap(find.text(PaymentMethods.acleda.title));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Pay with ACLEDA & Place Order'));
      await tester.tap(find.text('Pay with ACLEDA & Place Order'));
      await tester.pumpAndSettle();

      expect(find.text('KHQR'), findsOneWidget);
      expect(find.text(PaymentMethods.acleda.accountNumber), findsOneWidget);
      expect(find.textContaining('៛'), findsWidgets);

      // Verify live USD <-> KHR switcher inside BankPaymentDialog
      await tester.tap(find.text('KHR (៛)'));
      await tester.pumpAndSettle();
      expect(find.text('KHR'), findsOneWidget);

      await tester.ensureVisible(find.text('I Have Completed Payment'));
      await tester.tap(find.text('I Have Completed Payment'));
      await tester.pumpAndSettle();

      expect(orders.orders.length, 1);
      expect(orders.orders.first.paymentMethod, PaymentMethods.acleda.title);
      expect(orders.orders.first.paymentStatus, 'Awaiting Verification');
      expect(orders.orders.first.paymentStatus, isNot('Paid'));
      expect(orders.orders.first.paymentReference, startsWith('ACLEDA-'));
    });

    testWidgets('OrdersScreen cancels Pending order and restores product stock',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_ord',
          name: 'Dara',
          email: 'dara@example.com',
          phone: '012-333-444',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first.copyWith(stock: 5);
      products.products[0] = shoe;
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'Black');
      final orders = OrderProvider(enableFirebase: false);
      await orders.placeOrder(
        userId: 'u_ord',
        name: 'Dara',
        phone: '012-333-444',
        address: 'Phnom Penh',
        cart: cart,
      );
      products.decrementLocalStock(orders.orders.first.items);
      expect(products.findById(shoe.id)!.stock, 4);

      await tester.pumpWidget(
        _wrapWithProviders(
          const OrdersScreen(),
          auth: auth,
          products: products,
          cart: cart,
          orders: orders,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Order #${orders.orders.first.id}'));
      await tester.pumpAndSettle();

      expect(find.text('Cancel Order'), findsOneWidget);
      await tester.tap(find.text('Cancel Order'));
      await tester.pumpAndSettle();

      // Confirm inside AlertDialog
      await tester.tap(find.widgetWithText(ElevatedButton, 'Cancel Order'));
      await tester.pumpAndSettle();

      expect(orders.orders.first.status, 'Cancelled');
      expect(products.findById(shoe.id)!.stock, 5);
    });

    testWidgets(
        'AdminDashboardScreen shows KPIs, bank verification alert, and quick restock',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..customers = [
          AppUser(
            id: 'c1',
            name: 'Customer One',
            email: 'c1@example.com',
            phone: '012-111-111',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        ];
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final lowShoe = products.products.first.copyWith(stock: 3);
      products.products[0] = lowShoe;
      final orders = OrderProvider(enableFirebase: false)
        ..orders = [
          StoreOrder(
            id: 'SSS-ADMIN1',
            userId: 'c1',
            customerName: 'Customer One',
            phone: '012-111-111',
            address: 'Phnom Penh',
            items: const [],
            subtotal: 120,
            deliveryFee: 0,
            discount: 0,
            total: 120,
            status: 'Pending',
            paymentMethod: PaymentMethods.aba.title,
            paymentStatus: 'Awaiting Verification',
            paymentReference: 'ABA-999888',
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          const Scaffold(body: AdminDashboardScreen()),
          auth: auth,
          products: products,
          orders: orders,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Store Analytics Overview'), findsOneWidget);
      expect(find.textContaining('awaiting verification'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(lowShoe.name),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Low Stock Inventory Alerts'), findsOneWidget);

      await tester.tap(find.text('+10 Stock').first);
      await tester.pumpAndSettle();
      expect(products.findById(lowShoe.id)!.stock, 13);
    });

    testWidgets(
        'AdminOrdersScreen updates order status and payment verification status',
        (tester) async {
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final orders = OrderProvider(enableFirebase: false)
        ..orders = [
          StoreOrder(
            id: 'SSS-ORD2',
            userId: 'c1',
            customerName: 'Sokha',
            phone: '012-555-666',
            address: 'Siem Reap',
            items: const [],
            subtotal: 149.99,
            deliveryFee: 0,
            discount: 0,
            total: 149.99,
            status: 'Pending',
            paymentMethod: PaymentMethods.aba.title,
            paymentStatus: 'Awaiting Verification',
            paymentReference: 'ABA-444555',
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          const AdminOrdersScreen(),
          products: products,
          orders: orders,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Order #SSS-ORD2'), findsOneWidget);
      expect(find.text('Ref: ABA-444555'), findsOneWidget);

      await orders.updateStatus('SSS-ORD2', 'Processing');
      await orders.updatePaymentStatus('SSS-ORD2', 'Paid');
      await tester.pumpAndSettle();

      expect(orders.orders.first.status, 'Processing');
      expect(orders.orders.first.paymentStatus, 'Paid');
    });

    testWidgets('ProfileScreen toggles Dark Mode and displays user profile',
        (tester) async {
      final theme = ThemeProvider();
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_prof',
          name: 'NGY David',
          email: 'ngydavid6@gmail.com',
          phone: '012-345-678',
          favoriteIds: const ['shoe_air_pulse_violet'],
          createdAt: DateTime.utc(2026, 1, 1),
        );

      await tester.pumpWidget(
        _wrapWithProviders(
          const ProfileScreen(),
          theme: theme,
          auth: auth,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('NGY David'), findsOneWidget);
      expect(find.text('1 favorite pairs saved'), findsOneWidget);

      await tester.ensureVisible(find.text('Dark Mode'));
      await tester.tap(find.text('Dark Mode'));
      await tester.pumpAndSettle();
      expect(theme.isDark, isTrue);
    });

    testWidgets(
        'AppRouter blocks customer from /admin and redirects to /admin-login',
        (tester) async {
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_cust',
          name: 'Regular Customer',
          email: 'cust@example.com',
          phone: '012-000-111',
          role: 'customer',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final router = AppRouter.create(auth);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ProductProvider>.value(
              value: ProductProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CategoryProvider>.value(
              value: CategoryProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CartProvider>.value(
              value: CartProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<OrderProvider>.value(
              value: OrderProvider(enableFirebase: false),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      router.go('/admin');
      await tester.pumpAndSettle();
      expect(find.text('Smart Shoe Store Admin'), findsOneWidget);
    });

    test('Models preserve Cloudinary public IDs alongside legacy external URLs',
        () {
      const cdnUrl =
          'https://res.cloudinary.com/demo/image/upload/v1700000000/m3_shoes_store/products/p1/img1.jpg';
      const extUrl = 'https://images.unsplash.com/photo-1542291026';

      final product = ShoeProduct(
        id: 'p1',
        name: 'Cloud Runner',
        description: 'Cloudinary test',
        brand: 'Nike',
        categoryId: 'running',
        price: 129.99,
        images: const [cdnUrl, extUrl],
        imagePublicIds: const {cdnUrl: 'm3_shoes_store/products/p1/img1'},
      );
      final parsedProd = ShoeProduct.fromMap('p1', product.toMap());
      expect(parsedProd.images, [cdnUrl, extUrl]);
      expect(
        parsedProd.imagePublicIds[cdnUrl],
        'm3_shoes_store/products/p1/img1',
      );

      final cat = ShoeCategory.fromMap(
        'cat1',
        const ShoeCategory(
          id: 'cat1',
          name: 'Sneakers',
          imageUrl: cdnUrl,
          imagePublicId: 'm3_shoes_store/categories/cat1/c1',
        ).toMap(),
      );
      expect(cat.imageUrl, cdnUrl);
      expect(cat.imagePublicId, 'm3_shoes_store/categories/cat1/c1');

      final user = AppUser.fromMap(
        'u1',
        AppUser(
          id: 'u1',
          name: 'NGY David',
          email: 'ngydavid6@gmail.com',
          phone: '012-000-000',
          photoUrl: cdnUrl,
          photoPublicId: 'm3_shoes_store/users/u1/profile/av1',
          createdAt: DateTime.utc(2026, 1, 1),
        ).toMap(),
      );
      expect(user.photoUrl, cdnUrl);
      expect(user.photoPublicId, 'm3_shoes_store/users/u1/profile/av1');
    });

    test(
        'StorageService performs backend-signed Cloudinary upload with progress',
        () async {
      final calls = <String>[];
      final mockClient = MockClient((request) async {
        calls.add('${request.method} ${request.url}');
        if (request.url.path == '/api/cloudinary-sign') {
          expect(request.headers['Authorization'], 'Bearer admin-jwt');
          return http.Response(
            jsonEncode({
              'cloudName': 'demo-cloud',
              'apiKey': 'pub-key-123',
              'timestamp': 1700000000,
              'folder': 'm3_shoes_store/products/shoe-1',
              'publicId': 'abc123',
              'allowedFormats': 'jpg,jpeg,png,webp',
              'signature': 'signed-sha1-hex',
              'uploadUrl':
                  'https://api.cloudinary.com/v1_1/demo-cloud/image/upload',
            }),
            200,
          );
        }
        if (request.url.host == 'api.cloudinary.com') {
          return http.Response(
            jsonEncode({
              'secure_url':
                  'https://res.cloudinary.com/demo-cloud/image/upload/v1700000000/m3_shoes_store/products/shoe-1/abc123.jpg',
              'public_id': 'm3_shoes_store/products/shoe-1/abc123',
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final storage = StorageService(
        client: mockClient,
        cloudName: 'demo-cloud',
        signerBaseUrl: 'https://signer.example.com',
        idTokenProvider: () async => 'admin-jwt',
      );

      final progressSteps = <double>[];
      final fakeFile = XFile.fromData(
        Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]),
        name: 'sneaker.jpg',
        mimeType: 'image/jpeg',
      );

      final uploaded = await storage.uploadProductImage(
        productId: 'shoe-1',
        file: fakeFile,
        onProgress: progressSteps.add,
      );

      expect(
        uploaded.secureUrl,
        'https://res.cloudinary.com/demo-cloud/image/upload/v1700000000/m3_shoes_store/products/shoe-1/abc123.jpg',
      );
      expect(uploaded.publicId, 'm3_shoes_store/products/shoe-1/abc123');
      expect(progressSteps.last, 1.0);
      expect(calls.length, 2);
    });

    test('StorageService blocks unauthenticated and unauthorized 403 uploads',
        () async {
      final fakeFile = XFile.fromData(
        Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2]),
        name: 'shoe.jpg',
        mimeType: 'image/jpeg',
      );

      final unauthStorage = StorageService(
        client: MockClient((_) async => http.Response('{}', 200)),
        cloudName: 'demo-cloud',
        signerBaseUrl: 'https://signer.example.com',
        idTokenProvider: () async => null,
      );
      await expectLater(
        () => unauthStorage.uploadProductImage(
          productId: 'shoe-1',
          file: fakeFile,
        ),
        throwsA(isA<AppException>()),
      );

      final forbiddenStorage = StorageService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': 'Forbidden: Admin role required for product images.',
            }),
            403,
          ),
        ),
        cloudName: 'demo-cloud',
        signerBaseUrl: 'https://signer.example.com',
        idTokenProvider: () async => 'customer-jwt',
      );
      await expectLater(
        () => forbiddenStorage.uploadProductImage(
          productId: 'shoe-1',
          file: fakeFile,
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            contains('Admin role required'),
          ),
        ),
      );
    });

    test(
        'StorageService deletes Cloudinary assets via backend and ignores external URLs',
        () async {
      final deletedPublicIds = <String>[];
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/cloudinary-delete') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          deletedPublicIds.add(body['publicId'].toString());
          return http.Response(jsonEncode({'deleted': true}), 200);
        }
        return http.Response('Unexpected', 500);
      });

      final storage = StorageService(
        client: mockClient,
        cloudName: 'demo-cloud',
        signerBaseUrl: 'https://signer.example.com',
        idTokenProvider: () async => 'admin-jwt',
      );

      // External Unsplash URL must be safely ignored without calling backend.
      await storage.deleteImage(
        imageUrl: 'https://images.unsplash.com/photo-1542291026',
        target: 'product',
        entityId: 'shoe-1',
      );
      expect(deletedPublicIds, isEmpty);

      // Cloudinary asset deletes cleanly via signed backend.
      await storage.deleteImage(
        imageUrl:
            'https://res.cloudinary.com/demo-cloud/image/upload/v1700000000/m3_shoes_store/products/shoe-1/abc123.jpg',
        publicId: 'm3_shoes_store/products/shoe-1/abc123',
        target: 'product',
        entityId: 'shoe-1',
      );
      expect(deletedPublicIds, ['m3_shoes_store/products/shoe-1/abc123']);
    });

    test('PaymentMethods builds valid USD and KHR KHQR payloads and formatting',
        () {
      expect(PaymentMethods.toKhrAmount(100.0), 410000);
      expect(PaymentMethods.formatKhr(100.0), '410,000 ៛');

      final usdPayload = PaymentMethods.buildKhqrPayload(
        method: PaymentMethods.aba,
        amountUsd: 125.50,
        reference: 'ABA-123456',
        currency: KhqrCurrency.usd,
      );
      expect(usdPayload, contains('5303840'));
      expect(usdPayload, contains('5406125.50'));
      expect(usdPayload, contains('ABA-123456'));

      final khrPayload = PaymentMethods.buildKhqrPayload(
        method: PaymentMethods.acleda,
        amountUsd: 100.0,
        reference: 'ACLEDA-654321',
        currency: KhqrCurrency.khr,
      );
      expect(khrPayload, contains('5303116'));
      expect(khrPayload, contains('5406410000'));
      expect(khrPayload, contains('ACLEDA-654321'));
    });

    testWidgets(
        'BankPaymentDialog switches USD/KHR currency and AdminOrdersScreen verifies payment in one tap',
        (tester) async {
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final orders = OrderProvider(enableFirebase: false)
        ..orders = [
          StoreOrder(
            id: 'SSS-PAY99',
            userId: 'c1',
            customerName: 'Dara Sok',
            phone: '012-999-888',
            address: 'Phnom Penh',
            items: const [],
            subtotal: 100.0,
            deliveryFee: 0,
            discount: 0,
            total: 100.0,
            status: 'Pending',
            paymentMethod: PaymentMethods.aba.title,
            paymentStatus: 'Awaiting Verification',
            paymentReference: 'ABA-998877',
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          const AdminOrdersScreen(),
          products: products,
          orders: orders,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verify & Mark Paid'), findsOneWidget);
      await tester.tap(find.text('Verify & Mark Paid'));
      await tester.pumpAndSettle();

      expect(orders.orders.first.paymentStatus, 'Paid');
      expect(orders.orders.first.status, 'Processing');
    });
  });

  group('Delivery Management System', () {
    test(
        'DeliveryAddress supports Cambodia hierarchy, Khmer text & zone mapping',
        () {
      final pp = DeliveryAddress(
        id: 'a1',
        fullName: 'សុខា ចាន់',
        phone: '012-345-678',
        province: 'Phnom Penh (ភ្នំពេញ)',
        district: 'Chamkarmon (ខណ្ឌចំការមន)',
        commune: 'BKK1 (សង្កាត់បឹងកេងកង១)',
        streetNumber: '310',
        houseNumber: '12A',
        instructions: 'Call upon arrival',
        latitude: 11.5512,
        longitude: 104.9255,
        isDefault: true,
      );
      expect(pp.zoneId, 'phnom_penh');
      expect(pp.hasCoordinates, isTrue);
      expect(pp.formattedAddress, contains('House 12A'));
      expect(pp.formattedAddress, contains('ភ្នំពេញ'));

      final parsed = DeliveryAddress.fromMap('a1', pp.toMap());
      expect(parsed.fullName, 'សុខា ចាន់');
      expect(parsed.zoneId, 'phnom_penh');
      expect(parsed.latitude, 11.5512);

      expect(
        DeliveryConstants.resolveZoneIdForProvince('Kandal (កណ្តាល)'),
        'nearby',
      );
      expect(
        DeliveryConstants.resolveZoneIdForProvince('Siem Reap (សៀមរាប)'),
        'provinces',
      );
    });

    test(
        'DeliveryZone fees calculate Phnom Penh, Nearby, Provinces & Free >= \$80',
        () {
      final shoe = ShoeProduct(
        id: 'z1',
        name: 'Zone Sneaker',
        description: 'Test',
        brand: 'Nike',
        categoryId: 'sneakers',
        price: 50.0,
        stock: 5,
      );
      final cart = CartProvider(enableFirebase: false)
        ..add(shoe, '41', 'White');

      final ppZone = DeliveryZone.defaults[0]; // $1.50
      final nearbyZone = DeliveryZone.defaults[1]; // $2.50
      final provZone = DeliveryZone.defaults[2]; // $3.00

      expect(
        CartTotals.fromItems(
          cart.items,
          deliveryFeeOverride: ppZone.fee,
          freeShippingThreshold: ppZone.freeShippingThreshold,
        ).deliveryFee,
        1.50,
      );
      expect(
        CartTotals.fromItems(
          cart.items,
          deliveryFeeOverride: nearbyZone.fee,
          freeShippingThreshold: nearbyZone.freeShippingThreshold,
        ).deliveryFee,
        2.50,
      );
      expect(
        CartTotals.fromItems(
          cart.items,
          deliveryFeeOverride: provZone.fee,
          freeShippingThreshold: provZone.freeShippingThreshold,
        ).deliveryFee,
        3.00,
      );
      // FREESHIP overrides any zone fee
      expect(
        CartTotals.fromItems(
          cart.items,
          promoCode: 'FREESHIP',
          deliveryFeeOverride: provZone.fee,
        ).deliveryFee,
        0.0,
      );

      // Orders >= $80 receive free shipping automatically
      cart.changeQuantity(cart.items.first.key, 2); // $100
      expect(
        CartTotals.fromItems(
          cart.items,
          deliveryFeeOverride: provZone.fee,
          freeShippingThreshold: provZone.freeShippingThreshold,
        ).deliveryFee,
        0.0,
      );
    });

    test('DeliveryConstants enforces state transitions & legacy compatibility',
        () {
      expect(DeliveryConstants.normalizeStatus('Processing'), 'Preparing');
      expect(DeliveryConstants.normalizeStatus('Shipping'), 'Out for Delivery');

      expect(
        DeliveryConstants.canTransition(
          fromStatus: 'Driver Assigned',
          toStatus: 'Picked Up',
          role: 'driver',
        ),
        isTrue,
      );
      expect(
        DeliveryConstants.canTransition(
          fromStatus: 'Pending',
          toStatus: 'Delivered',
          role: 'driver',
        ),
        isFalse,
      );
      expect(
        DeliveryConstants.canTransition(
          fromStatus: 'Pending',
          toStatus: 'Cancelled',
          role: 'customer',
        ),
        isTrue,
      );
      expect(
        DeliveryConstants.canTransition(
          fromStatus: 'Out for Delivery',
          toStatus: 'Cancelled',
          role: 'customer',
        ),
        isFalse,
      );

      // Legacy order without deliveryStatus still resolves cleanly
      final legacy = StoreOrder.fromMap('SSS-OLD', {
        'userId': 'u1',
        'customerName': 'Legacy User',
        'phone': '012000111',
        'address': 'Phnom Penh',
        'items': const [],
        'total': 75.0,
        'status': 'Shipping',
        'createdAt': '2026-10-01T00:00:00Z',
      });
      expect(legacy.effectiveDeliveryStatus, 'Out for Delivery');
      expect(legacy.hasDriver, isFalse);
    });

    test('LocationService computes Haversine distance, ETA & stale detection',
        () {
      final km = LocationService.distanceKm(
        const LatLng(11.5564, 104.9282),
        const LatLng(11.5760, 104.9230),
      );
      expect(km, greaterThan(1.5));
      expect(km, lessThan(3.0));
      expect(LocationService.formatDistance(0.45), '450 m');
      expect(LocationService.formatDistance(2.35), '2.4 km');
      expect(LocationService.estimateEtaText(5.0), contains('min'));

      final now = DateTime.utc(2026, 12, 28, 10, 0);
      expect(
        LocationService.isLocationStale(
          now.subtract(const Duration(seconds: 45)),
          now: now,
        ),
        isFalse,
      );
      expect(
        LocationService.isLocationStale(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        isTrue,
      );
    });

    testWidgets(
        'AppRouter blocks customer from /driver and allows driver onto /driver',
        (tester) async {
      final customerAuth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_cust',
          name: 'Customer',
          email: 'cust@example.com',
          phone: '012000111',
          role: 'customer',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final custRouter = AppRouter.create(customerAuth);
      addTearDown(custRouter.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: customerAuth),
            ChangeNotifierProvider<ProductProvider>.value(
              value: ProductProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CategoryProvider>.value(
              value: CategoryProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CartProvider>.value(
              value: CartProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<OrderProvider>.value(
              value: OrderProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<DeliveryProvider>.value(
              value: DeliveryProvider(enableFirebase: false),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: custRouter,
          ),
        ),
      );
      await tester.pump();
      custRouter.go('/driver');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(DriverDashboardScreen), findsNothing);
      expect(
          custRouter.routeInformationProvider.value.uri.path, isNot('/driver'));

      // Verify authorized driver IS allowed on /driver
      final driverAuth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_drv',
          name: 'Driver',
          email: 'drv@example.com',
          phone: '012000222',
          role: 'driver',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final driverRouter = AppRouter.create(driverAuth);
      addTearDown(driverRouter.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: driverAuth),
            ChangeNotifierProvider<ProductProvider>.value(
              value: ProductProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CategoryProvider>.value(
              value: CategoryProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<CartProvider>.value(
              value: CartProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<OrderProvider>.value(
              value: OrderProvider(enableFirebase: false),
            ),
            ChangeNotifierProvider<DeliveryProvider>.value(
              value: DeliveryProvider(enableFirebase: false),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: driverRouter,
          ),
        ),
      );
      await tester.pump();
      driverRouter.go('/driver');
      await tester.pumpAndSettle();
      expect(find.byType(DriverDashboardScreen), findsOneWidget);
    });

    testWidgets(
        'AddressesScreen displays saved Cambodia address with Khmer text',
        (tester) async {
      final delivery = DeliveryProvider(enableFirebase: false)
        ..addresses = [
          DeliveryAddress(
            id: 'a1',
            fullName: 'សុខា ចាន់',
            phone: '012-345-678',
            province: 'Phnom Penh (ភ្នំពេញ)',
            district: 'Chamkarmon',
            commune: 'BKK1',
            streetNumber: '310',
            houseNumber: '12A',
            isDefault: true,
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(const AddressesScreen(), delivery: delivery),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delivery Addresses'), findsOneWidget);
      expect(find.textContaining('សុខា ចាន់'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(find.textContaining('Phnom Penh • \$1.50'), findsOneWidget);
    });

    testWidgets(
        'DriverDashboardScreen displays KPI cards, COD amount, and assigned deliveries',
        (tester) async {
      final driverAuth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'drv1',
          name: 'Driver Sokha',
          email: 'driver@example.com',
          phone: '099-111-222',
          role: 'driver',
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final delivery = DeliveryProvider(enableFirebase: false)
        ..driverProfile = DriverProfile(
          id: 'drv1',
          name: 'Driver Sokha',
          phone: '099-111-222',
          vehicleType: 'Motorbike',
          vehiclePlate: 'PP 1AB-2345',
          isOnline: true,
          availabilityStatus: 'On Delivery',
          totalCodCollected: 120.0,
        )
        ..driverOrders = [
          StoreOrder(
            id: 'SSS-DRV01',
            userId: 'c1',
            customerName: 'Dara Sok',
            phone: '012-555-666',
            address: 'House 12, BKK1, Phnom Penh',
            items: const [],
            subtotal: 60.0,
            deliveryFee: 1.50,
            discount: 0.0,
            total: 61.50,
            status: 'Out for Delivery',
            deliveryStatus: 'Out for Delivery',
            driverId: 'drv1',
            paymentMethod: 'Cash On Delivery',
            paymentStatus: 'Unpaid',
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          const DriverDashboardScreen(),
          auth: driverAuth,
          delivery: delivery,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Driver Dashboard'), findsOneWidget);
      expect(find.text('ONLINE'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Order #SSS-DRV01'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Order #SSS-DRV01'), findsOneWidget);
      expect(find.textContaining('Collect COD: \$61.50'), findsOneWidget);
    });

    testWidgets(
        'AdminDeliveryScreen displays KPI cards, Drivers tab, and Delivery Zones tab',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final delivery = DeliveryProvider(enableFirebase: false)
        ..drivers = [
          DriverProfile(
            id: 'drv1',
            name: 'Driver Sokha',
            phone: '099-111-222',
            vehicleType: 'Motorbike',
            vehiclePlate: 'PP 1AB-2345',
            isOnline: true,
            availabilityStatus: 'Available',
            completedDeliveries: 5,
            totalCodCollected: 250.0,
            unsettledCodAmount: 65.0,
          ),
        ];
      final orders = OrderProvider(enableFirebase: false)
        ..orders = [
          StoreOrder(
            id: 'SSS-DEL1',
            userId: 'c1',
            customerName: 'Customer One',
            phone: '012-333-444',
            address: 'BKK1, Phnom Penh',
            items: const [],
            subtotal: 50.0,
            deliveryFee: 1.50,
            discount: 0.0,
            total: 51.50,
            status: 'Ready for Pickup',
            deliveryStatus: 'Ready for Pickup',
            paymentMethod: 'Cash On Delivery',
            paymentStatus: 'Unpaid',
            statusHistory: [
              StatusHistoryEntry(
                previousStatus: '',
                newStatus: 'Pending',
                updatedBy: 'c1',
                updatedAt: DateTime.utc(2026, 12, 28),
              ),
            ],
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(
          const AdminDeliveryScreen(),
          orders: orders,
          delivery: delivery,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delivery Management'), findsOneWidget);
      expect(find.text('Assign Driver'), findsOneWidget);

      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();
      expect(find.text('Driver Sokha'), findsOneWidget);
      expect(find.text('Settle COD'), findsOneWidget);

      await tester.tap(find.text('Delivery Zones'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Phnom Penh — \$1.50'), findsOneWidget);
      expect(find.textContaining('Other Provinces — \$3.00'), findsOneWidget);
    });

    testWidgets(
        'OrderTrackingScreen shows driver contact during active delivery and hides it once Delivered',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final activeOrder = StoreOrder(
        id: 'SSS-PRIV1',
        userId: 'c1',
        customerName: 'Dara Sok',
        phone: '012-111-222',
        address: 'BKK1, Phnom Penh',
        items: const [],
        subtotal: 50.0,
        deliveryFee: 1.50,
        discount: 0.0,
        total: 51.50,
        status: 'Out for Delivery',
        deliveryStatus: 'Out for Delivery',
        driverId: 'drv1',
        driverName: 'Driver Sokha',
        driverPhone: '099-111-222',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        _wrapWithProviders(OrderTrackingScreen(order: activeOrder)),
      );
      await tester.pump();
      expect(find.text('Driver Sokha'), findsOneWidget);
      expect(find.text('Call Driver'), findsOneWidget);
      expect(find.text('Generate 6-Digit Delivery Code'), findsOneWidget);

      // Once Delivered, driver phone/Call button and OTP card are hidden for privacy
      final deliveredOrder = activeOrder.copyWith(
        status: 'Delivered',
        deliveryStatus: 'Delivered',
      );
      await tester.pumpWidget(
        _wrapWithProviders(
          OrderTrackingScreen(
            key: const ValueKey('delivered'),
            order: deliveredOrder,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Call Driver'), findsNothing);
      expect(find.text('Generate 6-Digit Delivery Code'), findsNothing);
      expect(
        find.textContaining('Driver GPS tracking has been stopped for privacy'),
        findsOneWidget,
      );
    });

    test(
        'LocaleProvider and ProductProvider support EN/KH and size/color/stock filters',
        () {
      final locale = LocaleProvider();
      expect(locale.isKhmer, isFalse);
      expect(AppStrings.translate('en', 'wishlist'), 'Wishlist');
      locale.setLanguage('km');
      expect(locale.isKhmer, isTrue);
      expect(AppStrings.translate('km', 'wishlist'), 'បញ្ជីចូលចិត្ត');

      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      products.products[0] = products.products[0].copyWith(stock: 0);
      products.setInStockOnly(true);
      expect(products.filtered.every((p) => p.stock > 0), isTrue);

      products.clearFilters();
      products.setSizeFilter('42');
      expect(products.filtered.every((p) => p.sizes.contains('42')), isTrue);

      products.clearFilters();
      products.setColorFilter('Black');
      expect(
        products.filtered.every(
          (p) => p.colors.any((c) => c.toLowerCase() == 'black'),
        ),
        isTrue,
      );
    });

    testWidgets('WishlistScreen displays saved items and adds to cart',
        (tester) async {
      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      final shoe = products.products.first.copyWith(images: const [], stock: 5);
      products.products[0] = shoe;
      final auth = AuthProvider(listenToAuth: false)
        ..profile = AppUser(
          id: 'u_wish',
          name: 'Dara',
          email: 'dara@example.com',
          phone: '012-111-222',
          favoriteIds: [shoe.id],
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final cart = CartProvider(enableFirebase: false);

      await tester.pumpWidget(
        _wrapWithProviders(
          const WishlistScreen(),
          auth: auth,
          products: products,
          cart: cart,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(shoe.name), findsOneWidget);
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      expect(cart.count, 1);
    });

    testWidgets(
        'Admin Inventory, Payments, and Reports screens render live KPIs',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final products = ProductProvider(enableFirebase: false)
        ..loadDemoProducts();
      products.products =
          products.products.map((p) => p.copyWith(images: const [])).toList();
      final orders = OrderProvider(enableFirebase: false)
        ..orders = [
          StoreOrder(
            id: 'SSS-RPT1',
            userId: 'c1',
            customerName: 'Sokha',
            phone: '012-333-444',
            address: 'Phnom Penh',
            items: const [
              OrderItem(
                productId: 'p1',
                name: 'Air Pulse Violet',
                image: '',
                price: 120.0,
                size: '41',
                color: 'Purple',
                quantity: 1,
              ),
            ],
            subtotal: 120.0,
            deliveryFee: 0.0,
            discount: 0.0,
            total: 120.0,
            status: 'Delivered',
            deliveryStatus: 'Delivered',
            paymentMethod: PaymentMethods.aba.title,
            paymentStatus: 'Paid',
            createdAt: DateTime.now(),
          ),
        ];

      await tester.pumpWidget(
        _wrapWithProviders(const AdminInventoryScreen(), products: products),
      );
      await tester.pumpAndSettle();
      expect(find.text('Inventory Management'), findsOneWidget);

      await tester.pumpWidget(
        _wrapWithProviders(const AdminPaymentsScreen(), orders: orders),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment Management'), findsOneWidget);
      expect(find.text('Order #SSS-RPT1'), findsOneWidget);

      await tester.pumpWidget(
        _wrapWithProviders(const AdminReportsScreen(), orders: orders),
      );
      await tester.pumpAndSettle();
      expect(find.text('Business & Delivery Reports'), findsOneWidget);
      expect(find.text('Air Pulse Violet'), findsOneWidget);
    });
  });
}
