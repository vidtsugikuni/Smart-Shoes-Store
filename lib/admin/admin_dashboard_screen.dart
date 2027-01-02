import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';

/// Responsive store overview using actual provider data.
class AdminDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;

  const AdminDashboardScreen({super.key, this.onNavigateTab});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _months = 6;

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final auth = context.watch<AuthProvider>();
    final orders = [...orderProvider.orders]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final activeProducts = products.products.where((p) => p.active).length;
    final lowStock = products.lowStockProducts(threshold: 15);
    final stats = orderProvider.monthlyStats(months: _months);
    final pendingPayments = orderProvider.pendingPaymentVerificationCount;
    final loading = products.loading || orderProvider.loading || auth.loading;
    final hasError = products.errorMessage != null ||
        orderProvider.errorMessage != null ||
        auth.errorMessage != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 500 ? 14.0 : 24.0;
        final contentWidth = constraints.maxWidth - padding * 2;
        final columns = contentWidth >= 870 ? 4 : contentWidth >= 400 ? 2 : 1;
        final cardWidth = (contentWidth - (columns - 1) * 12) / columns;
        final twoCharts = contentWidth >= 830;
        return ListView(
          padding: EdgeInsets.fromLTRB(padding, 24, padding, 32),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Store Analytics Overview',
                        style: TextStyle(
                          fontSize: contentWidth < 400 ? 22 : 27,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.65,
                          color: AppColors.ink(context),
                        )),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_today_outlined,
                            size: 13, color: AppColors.muted(context)),
                        const SizedBox(width: 6),
                        Text(DateFormat('EEEE, MMM d, yyyy').format(DateTime.now()),
                            style: TextStyle(
                              fontSize: 13, color: AppColors.muted(context))),
                      ],
                    ),
                  ],
                ),
                if (widget.onNavigateTab != null)
                  OutlinedButton.icon(
                    onPressed: () => widget.onNavigateTab!(8),
                    icon: const Icon(Icons.insights_rounded, size: 18),
                    label: const Text('View reports'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (loading) ...[
              const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 12),
            ],
            if (hasError) ...[
              _Notice(
                icon: Icons.info_outline,
                color: AppColors.error,
                message: 'Some store data could not be refreshed. Use Refresh data to try again.',
              ),
              const SizedBox(height: 12),
            ],
            if (pendingPayments > 0) ...[
              _Notice(
                icon: Icons.qr_code_scanner_rounded,
                message: '$pendingPayments bank payment(s) (ABA / ACLEDA) awaiting verification',
                color: AppColors.warning,
                action: widget.onNavigateTab == null
                    ? null
                    : TextButton.icon(
                        onPressed: () => widget.onNavigateTab!(5),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                        label: const Text('Review Payments'),
                      ),
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _StatCard(
                  width: cardWidth,
                  title: 'Total Revenue',
                  value: Formatters.currency(orderProvider.totalRevenue),
                  subtitle: 'All time · Excludes cancelled',
                  icon: Icons.payments_outlined,
                  accent: AppColors.primary,
                  featured: true,
                  onTap: widget.onNavigateTab == null
                      ? null : () => widget.onNavigateTab!(8),
                ),
                _StatCard(
                  width: cardWidth,
                  title: 'Total Orders',
                  value: '${orders.length}',
                  subtitle: '${orderProvider.countByStatus('Pending')} pending',
                  icon: Icons.receipt_long_outlined,
                  accent: AppColors.info,
                  onTap: widget.onNavigateTab == null
                      ? null : () => widget.onNavigateTab!(3),
                ),
                _StatCard(
                  width: cardWidth,
                  title: 'Total Products',
                  value: '$activeProducts',
                  subtitle: '${lowStock.length} low stock',
                  icon: Icons.inventory_2_outlined,
                  accent: AppColors.warning,
                  onTap: widget.onNavigateTab == null
                      ? null : () => widget.onNavigateTab!(1),
                ),
                _StatCard(
                  width: cardWidth,
                  title: 'Total Customers',
                  value: '${auth.customers.length}',
                  subtitle: 'Registered shoppers',
                  icon: Icons.people_outline_rounded,
                  accent: AppColors.success,
                  onTap: widget.onNavigateTab == null
                      ? null : () => widget.onNavigateTab!(7),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                const _SectionHeading('Performance'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final period in [3, 6])
                      ChoiceChip(
                        label: Text('Last $period months'),
                        selected: _months == period,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: _months == period ? Colors.white : AppColors.ink(context),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (selected) {
                          if (selected) setState(() => _months = period);
                        },
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (twoCharts)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _SalesAnalyticsCard(stats: stats)),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: _MonthlyOrdersCard(stats: stats)),
                ],
              )
            else ...[
              _SalesAnalyticsCard(stats: stats),
              const SizedBox(height: 14),
              _MonthlyOrdersCard(stats: stats),
            ],
            const SizedBox(height: 20),
            if (lowStock.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PanelHeading(
                        title: 'Low Stock Inventory Alerts (${lowStock.length})',
                        icon: Icons.warning_amber_rounded,
                        accent: AppColors.warning,
                        action: widget.onNavigateTab == null
                            ? null : () => widget.onNavigateTab!(4),
                        actionLabel: 'Inventory',
                      ),
                      const SizedBox(height: 10),
                      for (final p in lowStock.take(5)) ...[
                        const Divider(height: 1),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(p.name,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${p.brand} · ${p.stock} pair(s) remaining',
                            style: TextStyle(
                              color: p.stock <= 5
                                  ? AppColors.error : AppColors.muted(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: OutlinedButton(
                            onPressed: () => products.restockProduct(p, 10),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text('+10 Stock'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PanelHeading(
                      title: 'Recent Orders',
                      icon: Icons.receipt_long_outlined,
                      accent: AppColors.primary,
                      action: widget.onNavigateTab == null
                          ? null : () => widget.onNavigateTab!(3),
                      actionLabel: 'All orders',
                    ),
                    const SizedBox(height: 10),
                    if (orders.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            loading ? 'Loading orders…' : 'No orders placed yet.',
                            style: TextStyle(color: AppColors.muted(context)),
                          ),
                        ),
                      )
                    else
                      for (final o in orders.take(6)) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: LayoutBuilder(
                            builder: (context, row) {
                              final details = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('#${o.id} · ${o.customerName}',
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${Formatters.shortDate(o.createdAt)} · ${o.totalItemsCount} items · ${o.paymentMethod}',
                                    style: TextStyle(color: AppColors.muted(context), fontSize: 12),
                                    maxLines: 2, overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              );
                              final statuses = Wrap(
                                spacing: 7,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusBadge(status: o.paymentStatus),
                                  StatusBadge(status: o.status),
                                  Text(Formatters.currency(o.total),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink(context),
                                      )),
                                ],
                              );
                              if (row.maxWidth < 650) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [details, const SizedBox(height: 8), statuses],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: details),
                                  const SizedBox(width: 12),
                                  statuses,
                                ],
                              );
                            },
                          ),
                        ),
                      ],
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

class _Notice extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;
  final Widget? action;

  const _Notice({required this.icon, required this.color,
    required this.message, this.action});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withValues(alpha: 0.09),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 21),
                const SizedBox(width: 9),
                Flexible(child: Text(message, style: TextStyle(
                  color: AppColors.ink(context),
                  fontSize: 13, fontWeight: FontWeight.w600))),
              ],
            ),
            if (action != null) action!,
          ],
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  final String title;
  const _SectionHeading(this.title);

  @override
  Widget build(BuildContext context) => Text(title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.ink(context),
      ));
}

class _PanelHeading extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final VoidCallback? action;
  final String actionLabel;
  const _PanelHeading({
    required this.title, required this.icon, required this.accent,
    this.action, required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 20, color: accent),
          const SizedBox(width: 8),
          Expanded(child: _SectionHeading(title)),
          if (action != null)
            TextButton(onPressed: action, child: Text(actionLabel)),
        ],
      );
}

class _StatCard extends StatelessWidget {
  final double width;
  final String title, value, subtitle;
  final IconData icon;
  final Color accent;
  final bool featured;
  final VoidCallback? onTap;

  const _StatCard({
    required this.width, required this.title, required this.value,
    required this.subtitle, required this.icon, required this.accent,
    this.featured = false, this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = featured ? Colors.white : AppColors.ink(context);
    final muted = featured ? const Color(0xFFEDE5FF) : AppColors.muted(context);
    return SizedBox(
      width: width,
      height: 136,
      child: Card(
        color: featured ? const Color(0xFF5B32D3) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: featured
              ? Colors.transparent : AppColors.outline(context), width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: featured
                            ? Colors.white.withValues(alpha: 0.17)
                            : accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: featured
                          ? Colors.white : accent, size: 19),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(title,
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: muted, fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                    ),
                    if (onTap != null && width >= 200)
                      Icon(Icons.north_east_rounded, size: 14, color: muted),
                  ],
                ),
                const Spacer(),
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: TextStyle(fontSize: 29, height: 1.05,
                          fontWeight: FontWeight.w800, letterSpacing: -0.8,
                          color: ink)),
                ),
                const SizedBox(height: 5),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Choose a clean, non-zero tick interval so the top axis is never an odd number.
double _axisStep(double maxValue, {double minimum = 1}) {
  final desired = math.max(maxValue * 1.15 / 4, minimum);
  var power = 1.0;
  while (desired > power * 10) {
    power *= 10;
  }
  for (final factor in [1.0, 2.0, 2.5, 5.0, 10.0]) {
    final step = power * factor;
    if (step >= desired) return step;
  }
  return power * 10;
}

FlGridData _grid(BuildContext context, double step) => FlGridData(
      show: true,
      drawVerticalLine: false,
      horizontalInterval: step,
      getDrawingHorizontalLine: (_) => FlLine(
        color: AppColors.outline(context), strokeWidth: 1, dashArray: [4, 4],
      ),
    );

FlTitlesData _titles(BuildContext context, List<MonthlyOrderStat> stats,
    double step, {required bool currency}) {
  final labelStyle = TextStyle(fontSize: 10.5, color: AppColors.muted(context));
  final compact = NumberFormat.compactCurrency(symbol: '\$', decimalDigits: 1);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        interval: step,
        reservedSize: currency ? 49 : 28,
        getTitlesWidget: (value, _) => Text(
          currency
              ? (value >= 1000 ? compact.format(value) : '\$${value.round()}')
              : value.round().toString(),
          style: labelStyle,
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        interval: 1,
        reservedSize: 26,
        getTitlesWidget: (value, _) {
          final index = value.round();
          if ((value - index).abs() > 0.001 || index < 0 ||
              index >= stats.length) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(stats[index].label, style: labelStyle),
          );
        },
      ),
    ),
  );
}

class _ChartPanel extends StatelessWidget {
  final String title, subtitle, value;
  final Color accent;
  final Widget chart;
  const _ChartPanel({required this.title, required this.subtitle,
    required this.value, required this.accent, required this.chart});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 16, 17, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 9, height: 9,
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                  Expanded(child: Text(title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                ],
              ),
              const SizedBox(height: 6),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800,
                      letterSpacing: -0.6, color: AppColors.ink(context))),
              const SizedBox(height: 4),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: AppColors.muted(context))),
              const SizedBox(height: 18),
              SizedBox(height: 194, child: chart),
            ],
          ),
        ),
      );
}

class _SalesAnalyticsCard extends StatelessWidget {
  final List<MonthlyOrderStat> stats;
  const _SalesAnalyticsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final peak = stats.fold<double>(0, (m, s) => math.max(m, s.revenue));
    final step = _axisStep(peak, minimum: 25);
    final accent = AppColors.isDark(context)
        ? const Color(0xFFB69CFF) : AppColors.primary;
    return _ChartPanel(
      title: 'Sales Analytics',
      value: Formatters.currency(stats.fold<double>(0, (sum, s) => sum + s.revenue)),
      subtitle: 'Order value · Excludes cancelled',
      accent: accent,
      chart: LineChart(
        LineChartData(
          minX: 0,
          maxX: (stats.length - 1).toDouble(),
          minY: 0,
          maxY: step * 4,
          gridData: _grid(context, step),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, stats, step, currency: true),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => spots.map((spot) => LineTooltipItem(
                '${stats[spot.x.round()].label}\n${Formatters.currency(spot.y)}',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              )).toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              isCurved: false,
              color: accent,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [accent.withValues(alpha: 0.22), accent.withValues(alpha: 0.02)],
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                ),
              ),
              spots: List.generate(stats.length,
                  (i) => FlSpot(i.toDouble(), stats[i].revenue)),
            ),
          ],
        ),
        key: ValueKey(stats.length),
      ),
    );
  }
}

class _MonthlyOrdersCard extends StatelessWidget {
  final List<MonthlyOrderStat> stats;
  const _MonthlyOrdersCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final peak = stats.fold<int>(0, (m, s) => math.max(m, s.orderCount));
    final step = _axisStep(peak.toDouble()).ceilToDouble();
    final accent = AppColors.isDark(context)
        ? const Color(0xFF7DD3FC) : const Color(0xFF3885D8);
    return _ChartPanel(
      title: 'Monthly Orders',
      value: '${stats.fold<int>(0, (sum, s) => sum + s.orderCount)}',
      subtitle: 'Active and completed orders',
      accent: accent,
      chart: BarChart(
        BarChartData(
          minY: 0,
          maxY: step * 4,
          gridData: _grid(context, step),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, stats, step, currency: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                '${stats[group.x].label}\n${rod.toY.round()} orders',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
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
                  width: 20,
                  color: accent,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                ),
              ],
            ),
          ),
        ),
        key: ValueKey(stats.length),
      ),
    );
  }
}
