import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/delivery_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/app_logo.dart';
import '../widgets/theme_toggle_button.dart';
import 'admin_categories_screen.dart';
import 'admin_customers_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_delivery_screen.dart';
import 'admin_inventory_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_payments_screen.dart';
import 'admin_products_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_settings_screen.dart';

class _AdminNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _AdminNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// Responsive admin workspace with a persistent desktop rail and mobile drawer.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _selected = 0;
  bool _collapsed = false;
  bool _refreshing = false;
  OrderProvider? _liveOrders;
  DeliveryProvider? _liveDeliveries;

  static const _items = [
    _AdminNavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
    ),
    _AdminNavItem(
      label: 'Products',
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
    ),
    _AdminNavItem(
      label: 'Categories',
      icon: Icons.category_outlined,
      activeIcon: Icons.category_rounded,
    ),
    _AdminNavItem(
      label: 'Orders',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
    _AdminNavItem(
      label: 'Inventory',
      icon: Icons.warehouse_outlined,
      activeIcon: Icons.warehouse_rounded,
    ),
    _AdminNavItem(
      label: 'Payments',
      icon: Icons.payments_outlined,
      activeIcon: Icons.payments_rounded,
    ),
    _AdminNavItem(
      label: 'Deliveries',
      icon: Icons.local_shipping_outlined,
      activeIcon: Icons.local_shipping_rounded,
    ),
    _AdminNavItem(
      label: 'Customers',
      icon: Icons.people_outline_rounded,
      activeIcon: Icons.people_rounded,
    ),
    _AdminNavItem(
      label: 'Reports',
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
    ),
    _AdminNavItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
    ),
  ];

  List<Widget> _buildPages() => [
        AdminDashboardScreen(
          onNavigateTab: (idx) => setState(() => _selected = idx),
        ),
        const AdminProductsScreen(),
        const AdminCategoriesScreen(),
        const AdminOrdersScreen(),
        const AdminInventoryScreen(),
        const AdminPaymentsScreen(),
        const AdminDeliveryScreen(),
        const AdminCustomersScreen(),
        const AdminReportsScreen(),
        const AdminSettingsScreen(),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAdminData();
    });
  }

  Future<void> _loadAdminData() async {
    if (!mounted || _refreshing) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isAdmin) {
      context.go('/admin-login');
      return;
    }
    setState(() => _refreshing = true);
    _liveOrders = context.read<OrderProvider>();
    _liveDeliveries = context.read<DeliveryProvider>();
    _liveOrders!.bindAdminOrders();
    _liveDeliveries!.bindAdminDeliveryFeed();
    try {
      await Future.wait([
        context.read<CategoryProvider>().load(activeOnly: false),
        context.read<ProductProvider>().load(activeOnly: false),
        context.read<OrderProvider>().loadAll(),
        context.read<DeliveryProvider>().loadAdminDeliveryData(),
        auth.loadCustomers(),
      ]);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  void dispose() {
    _liveOrders?.stopOrderFeed(scope: 'admin');
    _liveDeliveries?.stopAdminDeliveryFeed();
    super.dispose();
  }

  Future<void> _logout() async {
    _liveOrders?.stopOrderFeed(scope: 'admin');
    _liveDeliveries?.stopAdminDeliveryFeed();
    await context.read<AuthProvider>().logout();
    if (mounted) context.go('/admin-login');
  }

  void _select(int index) {
    setState(() => _selected = index);
  }

  Widget _refreshButton() => IconButton(
        onPressed: _refreshing ? null : _loadAdminData,
        tooltip: 'Refresh data',
        icon: _refreshing
            ? const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded, size: 21),
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 800;
    final compact = _collapsed || width < 1080;
    final name = auth.profile?.name.trim() ?? '';
    final adminName = name.isEmpty ? 'Store Admin' : name;

    Widget sidebar({required bool collapsed, required ValueChanged<int> onSelect}) =>
        _SidebarContent(
          selected: _selected,
          collapsed: collapsed,
          adminName: adminName,
          adminEmail: auth.profile?.email ?? '',
          onSelect: onSelect,
          onLogout: _logout,
        );

    return Scaffold(
      appBar: desktop
          ? null
          : AppBar(
              backgroundColor: AppColors.card(context),
              title: Text(_items[_selected].label),
              actions: [
                const ThemeToggleButton(),
                _refreshButton(),
                const SizedBox(width: 8),
              ],
            ),
      drawer: desktop
          ? null
          : Drawer(
              width: 272,
              backgroundColor: _SidebarContent.background,
              child: Builder(
                builder: (drawerContext) => sidebar(
                  collapsed: false,
                  onSelect: (i) {
                    _select(i);
                    Navigator.of(drawerContext).pop();
                  },
                ),
              ),
            ),
      body: Row(
        children: [
          if (desktop)
            SizedBox(
              width: compact ? 76 : 232,
              child: sidebar(collapsed: compact, onSelect: _select),
            ),
          Expanded(
            child: Column(
              children: [
                if (desktop)
                  Container(
                    height: 66,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      border: Border(
                        bottom: BorderSide(color: AppColors.outline(context)),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (width >= 1080) ...[
                          IconButton(
                            tooltip: compact
                                ? 'Expand navigation'
                                : 'Collapse navigation',
                            onPressed: () =>
                                setState(() => _collapsed = !_collapsed),
                            icon: Icon(compact
                                ? Icons.menu_open_rounded
                                : Icons.menu_rounded),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            _items[_selected].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink(context),
                            ),
                          ),
                        ),
                        const ThemeToggleButton(),
                        _refreshButton(),
                        const SizedBox(width: 12),
                        Container(
                          width: 1,
                          height: 30,
                          color: AppColors.outline(context),
                        ),
                        const SizedBox(width: 16),
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.tint(context),
                          foregroundColor: AppColors.isDark(context)
                              ? const Color(0xFFC5B3FF)
                              : AppColors.primary,
                          child: Text(
                            adminName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (width >= 1080) ...[
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(
                              adminName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                Expanded(child: _buildPages()[_selected]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarContent extends StatelessWidget {
  static const background = Color(0xFF201538);
  static const _muted = Color(0xFFBDB1D5);
  static const _divider = Color(0xFF43345B);

  final int selected;
  final bool collapsed;
  final String adminName;
  final String adminEmail;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const _SidebarContent({
    required this.selected,
    required this.collapsed,
    required this.adminName,
    required this.adminEmail,
    required this.onSelect,
    required this.onLogout,
  });

  Widget _navItem(int i, int pendingCount) {
    final item = _AdminShellState._items[i];
    final active = i == selected;
    final showCount = i == 3 && pendingCount > 0;
    final content = Material(
      color: active ? const Color(0xFF6C3EF4) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => onSelect(i),
        borderRadius: BorderRadius.circular(10),
        hoverColor: Colors.white.withValues(alpha: 0.08),
        focusColor: Colors.white.withValues(alpha: 0.14),
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              if (!collapsed) const SizedBox(width: 12),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(active ? item.activeIcon : item.icon,
                      size: 21, color: active ? Colors.white : _muted),
                  if (collapsed && showCount)
                    const Positioned(
                      top: -2,
                      right: -3,
                      child: CircleAvatar(
                        radius: 4,
                        backgroundColor: AppColors.warning,
                      ),
                    ),
                ],
              ),
              if (!collapsed) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? Colors.white : const Color(0xFFE6DFF1),
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (showCount)
                  Container(
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD998),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      pendingCount > 99 ? '99+' : '$pendingCount',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF503000),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      label: collapsed ? item.label : null,
      selected: active,
      button: true,
      child: collapsed
          ? Tooltip(message: item.label, child: content)
          : content,
    );
  }

  Widget _group(String label, List<int> indices, int count) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (collapsed)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Divider(height: 1, color: _divider),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 7),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: _muted,
                ),
              ),
            ),
          for (final i in indices)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: _navItem(i, count),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        context.watch<OrderProvider>().countByStatus('Pending');
    return Material(
      color: background,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  collapsed ? 12 : 18, 20, collapsed ? 12 : 14, 18),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  const AppLogo(size: 39, borderRadius: 10, showShadow: false),
                  if (!collapsed) ...[
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('M3 Shoes Store',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              )),
                          SizedBox(height: 3),
                          Text('Admin workspace',
                              style: TextStyle(color: _muted, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1, color: _divider),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(collapsed ? 10 : 12, 8,
                    collapsed ? 10 : 12, 12),
                children: [
                  _navItem(0, pendingCount),
                  _group('CATALOG', [1, 2, 4], pendingCount),
                  _group('OPERATIONS', [3, 5, 6], pendingCount),
                  _group('BUSINESS', [7, 8, 9], pendingCount),
                ],
              ),
            ),
            const Divider(height: 1, color: _divider),
            Padding(
              padding: const EdgeInsets.all(12),
              child: collapsed
                  ? Tooltip(
                      message: 'Logout',
                      child: IconButton(
                        onPressed: onLogout,
                        icon: const Icon(Icons.logout_rounded,
                            color: Color(0xFFFFB6B8)),
                      ),
                    )
                  : Column(
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 17,
                              backgroundColor: Color(0xFF45326B),
                              foregroundColor: Colors.white,
                              child: Icon(Icons.person_outline_rounded, size: 19),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(adminName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontSize: 12,
                                      )),
                                  if (adminEmail.isNotEmpty)
                                    Text(adminEmail,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: _muted,
                                        )),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: onLogout,
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFFFB6B8),
                            minimumSize: const Size.fromHeight(40),
                            alignment: Alignment.centerLeft,
                          ),
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Logout'),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
