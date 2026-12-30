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

/// Responsive Flutter Web Admin Dashboard shell with Sidebar Menu:
/// Dashboard, Products, Categories, Orders, Customers, Settings.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _selected = 0;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAdminData());
  }

  Future<void> _loadAdminData() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAdmin) {
      context.go('/admin-login');
      return;
    }
    await Future.wait([
      context.read<CategoryProvider>().load(activeOnly: false),
      context.read<ProductProvider>().load(activeOnly: false),
      context.read<OrderProvider>().loadAll(),
      context.read<DeliveryProvider>().loadAdminDeliveryData(),
      auth.loadCustomers(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isWide = MediaQuery.sizeOf(context).width >= 860;

    return Scaffold(
      appBar: isWide
          ? null
          : AppBar(
              title: Text(_items[_selected].label),
              actions: [
                const ThemeToggleButton(),
                IconButton(
                  onPressed: _loadAdminData,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
      drawer: isWide
          ? null
          : Drawer(
              child: _SidebarContent(
                selected: _selected,
                adminEmail: auth.profile?.email ?? '',
                onSelect: (i) {
                  setState(() => _selected = i);
                  Navigator.pop(context);
                },
                onLogout: () async {
                  await auth.logout();
                  if (context.mounted) context.go('/admin-login');
                },
              ),
            ),
      body: Row(
        children: [
          if (isWide)
            SizedBox(
              width: 256,
              child: Material(
                color: AppColors.card(context),
                child: _SidebarContent(
                  selected: _selected,
                  adminEmail: auth.profile?.email ?? '',
                  onSelect: (i) => setState(() => _selected = i),
                  onLogout: () async {
                    await auth.logout();
                    if (context.mounted) context.go('/admin-login');
                  },
                ),
              ),
            ),
          if (isWide)
            VerticalDivider(width: 1, color: AppColors.outline(context)),
          Expanded(
            child: Column(
              children: [
                if (isWide)
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      border: Border(
                        bottom: BorderSide(color: AppColors.outline(context)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          _items[_selected].label,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink(context),
                          ),
                        ),
                        const Spacer(),
                        const ThemeToggleButton(),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: _loadAdminData,
                          tooltip: 'Refresh Data',
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          avatar: const CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: Icon(Icons.person,
                                size: 14, color: Colors.white),
                          ),
                          label: Text(auth.profile?.name ?? 'Admin'),
                        ),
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
  final int selected;
  final String adminEmail;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const _SidebarContent({
    required this.selected,
    required this.adminEmail,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Row(
              children: [
                const AppLogo(size: 44, borderRadius: 12, showShadow: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Smart Shoe',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.ink(context),
                        ),
                      ),
                      const Text(
                        'Admin Portal',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.outline(context)),
          Expanded(
            child: Builder(
              builder: (context) {
                final pendingCount =
                    context.watch<OrderProvider>().countByStatus('Pending');
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _AdminShellState._items.length,
                  itemBuilder: (_, i) {
                    final item = _AdminShellState._items[i];
                    final isSelected = i == selected;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        selected: isSelected,
                        selectedTileColor: AppColors.tint(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(
                          isSelected ? item.activeIcon : item.icon,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.muted(context),
                        ),
                        title: Text(
                          item.label,
                          style: TextStyle(
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.ink(context),
                          ),
                        ),
                        trailing: i == 3 && pendingCount > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.warning,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$pendingCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () => onSelect(i),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Divider(height: 1, color: AppColors.outline(context)),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(Icons.logout_rounded, color: AppColors.error),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: adminEmail.isNotEmpty
                  ? Text(
                      adminEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    )
                  : null,
              onTap: onLogout,
            ),
          ),
        ],
      ),
    );
  }
}
