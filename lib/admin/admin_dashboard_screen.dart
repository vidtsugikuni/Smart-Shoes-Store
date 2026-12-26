import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';

/// Admin Dashboard displaying KPI stat cards, Sales Analytics chart, Monthly Orders chart, and recent orders.
class AdminDashboardScreen extends StatelessWidget {
  final ValueChanged<int>? onNavigateTab;

  const AdminDashboardScreen({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final products = productProvider.products;
    final lowStock = productProvider.lowStockProducts(threshold: 15);
    final orderProvider = context.watch<OrderProvider>();
    final customers = context.watch<AuthProvider>().customers;

    final orders = orderProvider.orders;
    final revenue = orderProvider.totalRevenue;
    final monthlyStats = orderProvider.monthlyStats(months: 6);
    final pendingPayments = orderProvider.pendingPaymentVerificationCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final kpiColumns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 560
                ? 2
                : 1;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Store Analytics Overview',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Real-time inventory, customer, and order performance.',
              style: TextStyle(color: AppColors.muted(context)),
            ),
            const SizedBox(height: 20),
            if (pendingPayments > 0) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            '$pendingPayments bank payment(s) (ABA / ACLEDA) awaiting verification',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (onNavigateTab != null)
                      ElevatedButton(
                        onPressed: () => onNavigateTab!(3),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(150, 40),
                        ),
                        child: const Text('Review Payments'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: kpiColumns,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: kpiColumns == 1 ? 2.6 : 1.75,
              children: [
                _StatCard(
                  title: 'Total Customers',
                  value: '${customers.length}',
                  subtitle: 'Registered shoppers',
                  icon: Icons.people_alt_rounded,
                  accent: AppColors.primary,
                ),
                _StatCard(
                  title: 'Total Products',
                  value: '${products.length}',
                  subtitle: 'Active shoe listings',
                  icon: Icons.inventory_2_rounded,
                  accent: AppColors.secondary,
                ),
                _StatCard(
                  title: 'Total Orders',
                  value: '${orders.length}',
                  subtitle: '${orderProvider.countByStatus('Pending')} pending',
                  icon: Icons.shopping_bag_rounded,
                  accent: AppColors.info,
                ),
                _StatCard(
                  title: 'Total Revenue',
                  value: Formatters.currency(revenue),
                  subtitle: 'Excludes cancelled',
                  icon: Icons.payments_rounded,
                  accent: AppColors.success,
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _SalesAnalyticsCard(stats: monthlyStats)),
                  const SizedBox(width: 16),
                  Expanded(child: _MonthlyOrdersCard(stats: monthlyStats)),
                ],
              )
            else ...[
              _SalesAnalyticsCard(stats: monthlyStats),
              const SizedBox(height: 16),
              _MonthlyOrdersCard(stats: monthlyStats),
            ],
            const SizedBox(height: 24),
            if (lowStock.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Low Stock Inventory Alerts (${lowStock.length})',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...lowStock.take(5).map(
                            (p) => Column(
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${p.brand} • ${p.stock} pair(s) remaining',
                                    style: TextStyle(
                                      color: p.stock <= 5
                                          ? AppColors.error
                                          : AppColors.warning,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  trailing: OutlinedButton(
                                    onPressed: () =>
                                        productProvider.restockProduct(p, 10),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(105, 36),
                                    ),
                                    child: const Text('+10 Stock'),
                                  ),
                                ),
                                const Divider(height: 1),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent Orders',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (orders.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'No orders placed yet.',
                            style: TextStyle(color: AppColors.muted(context)),
                          ),
                        ),
                      )
                    else
                      ...orders.take(6).map(
                            (o) => Column(
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '#${o.id} • ${o.customerName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${Formatters.dateTime(o.createdAt)} • ${o.totalItemsCount} items • ${o.paymentMethod}',
                                  ),
                                  trailing: Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      StatusBadge(status: o.paymentStatus),
                                      StatusBadge(status: o.status),
                                      Text(
                                        Formatters.currency(o.total),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1),
                              ],
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const Spacer(),
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.muted(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.ink(context),
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesAnalyticsCard extends StatelessWidget {
  final List<MonthlyOrderStat> stats;

  const _SalesAnalyticsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final maxRevenue = stats.fold<double>(
      100,
      (max, s) => s.revenue > max ? s.revenue : max,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sales Analytics',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Monthly revenue trend (last 6 months)',
              style: TextStyle(color: AppColors.muted(context), fontSize: 12),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 220,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: (maxRevenue * 1.25).ceilToDouble(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: AppColors.outline(context),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        getTitlesWidget: (value, _) => Text(
                          '\$${value.toInt()}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.muted(context),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= stats.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              stats[idx].label,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.muted(context),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: AppColors.primary,
                      barWidth: 3.5,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary.withValues(alpha: 0.28),
                            AppColors.secondary.withValues(alpha: 0.02),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      spots: List.generate(
                        stats.length,
                        (i) => FlSpot(i.toDouble(), stats[i].revenue),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyOrdersCard extends StatelessWidget {
  final List<MonthlyOrderStat> stats;

  const _MonthlyOrdersCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final maxOrders = stats.fold<int>(
      5,
      (max, s) => s.orderCount > max ? s.orderCount : max,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Monthly Orders',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Completed and active orders per month',
              style: TextStyle(color: AppColors.muted(context), fontSize: 12),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: (maxOrders + 2).toDouble(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: AppColors.outline(context),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, _) => Text(
                          '${value.toInt()}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.muted(context),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= stats.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              stats[idx].label,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.muted(context),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(
                    stats.length,
                    (i) => BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: stats[i].orderCount.toDouble(),
                          width: 22,
                          gradient: AppColors.primaryGradient,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
