import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_shoe_store/admin/admin_dashboard_screen.dart';
import 'package:smart_shoe_store/admin/admin_products_screen.dart';
import 'package:smart_shoe_store/admin/admin_shell.dart';
import 'package:smart_shoe_store/config/theme.dart';
import 'package:smart_shoe_store/models/app_user.dart';
import 'package:smart_shoe_store/models/product.dart';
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
    ProductProvider? products}) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(listenToAuth: false)
          ..profile = AppUser(
            id: 'qa-admin', name: 'Test Admin', email: 'qa@example.test',
            phone: '', role: 'admin', createdAt: DateTime(2026),
          )),
        ChangeNotifierProvider(create: (_) => CategoryProvider(enableFirebase: false)),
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
}
