import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/delivery_provider.dart';
import '../providers/order_provider.dart';
import '../utils/formatters.dart';

/// Real-data Business Reports screen for Daily, Weekly, Monthly, and All-Time
/// sales, product performance, payment method breakdown, delivery rates, and COD totals.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  String _range = 'All Time';

  @override
  Widget build(BuildContext context) {
    final allOrders = context.watch<OrderProvider>().orders;
    final delivery = context.watch<DeliveryProvider>();
    final now = DateTime.now();

    final orders = allOrders.where((o) {
      return switch (_range) {
        'Today' => o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day,
        'Last 7 Days' => now.difference(o.createdAt).inDays <= 7,
        'Last 30 Days' => now.difference(o.createdAt).inDays <= 30,
        _ => true,
      };
    }).toList();

    final nonCancelled = orders.where((o) => o.status != 'Cancelled').toList();
    final revenue = nonCancelled.fold<double>(0.0, (s, o) => s + o.total);
    final avgOrder = nonCancelled.isEmpty ? 0.0 : revenue / nonCancelled.length;
    final deliveredCount =
        orders.where((o) => o.effectiveDeliveryStatus == 'Delivered').length;
    final failedCount = orders
        .where(
          (o) =>
              o.effectiveDeliveryStatus == 'Delivery Failed' ||
              o.effectiveDeliveryStatus == 'Returned',
        )
        .length;
    final codCollected = orders.fold<double>(
      0.0,
      (s, o) => s + o.codCollectedAmount,
    );
    final unsettledCod = delivery.drivers.fold<double>(
      0.0,
      (s, d) => s + d.unsettledCodAmount,
    );

    // Top-selling sneakers computed from actual order items
    final productSales = <String, ({String name, int qty, double revenue})>{};
    for (final order in nonCancelled) {
      for (final item in order.items) {
        final prev = productSales[item.productId];
        productSales[item.productId] = (
          name: item.name,
          qty: (prev?.qty ?? 0) + item.quantity,
          revenue: (prev?.revenue ?? 0.0) + item.lineTotal,
        );
      }
    }
    final topProducts = productSales.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    // Payment method breakdown
    final paymentBreakdown = <String, ({int count, double amount})>{};
    for (final o in nonCancelled) {
      final prev = paymentBreakdown[o.paymentMethod];
      paymentBreakdown[o.paymentMethod] = (
        count: (prev?.count ?? 0) + 1,
        amount: (prev?.amount ?? 0.0) + o.total,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Business & Delivery Reports',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.ink(context),
            ),
          ),
          Text(
            'Live analytics computed strictly from Cloud Firestore orders, inventory, and deliveries.',
            style: TextStyle(color: AppColors.muted(context)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children:
                ['Today', 'Last 7 Days', 'Last 30 Days', 'All Time'].map((r) {
              final selected = r == _range;
              return ChoiceChip(
                label: Text(
                  r,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.ink(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => setState(() => _range = r),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _stat('Gross Revenue', Formatters.currency(revenue),
                  Icons.trending_up_rounded, AppColors.primary),
              _stat('Valid Orders', '${nonCancelled.length}',
                  Icons.receipt_long_rounded, AppColors.info),
              _stat('Avg Order Value', Formatters.currency(avgOrder),
                  Icons.shopping_bag_outlined, AppColors.secondary),
              _stat('Delivered', '$deliveredCount', Icons.check_circle_outline,
                  AppColors.success),
              _stat('Failed / Returned', '$failedCount', Icons.error_outline,
                  AppColors.error),
              _stat(
                'COD Collected / Unsettled',
                '${Formatters.currency(codCollected)} / ${Formatters.currency(unsettledCod)}',
                Icons.payments_outlined,
                AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Payment Method Breakdown',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (paymentBreakdown.isEmpty)
                    Text(
                      'No orders recorded in $_range.',
                      style: TextStyle(color: AppColors.muted(context)),
                    )
                  else
                    ...paymentBreakdown.entries.map(
                      (e) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          e.key,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('${e.value.count} order(s)'),
                        trailing: Text(
                          Formatters.currency(e.value.amount),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Best-Selling Products',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (topProducts.isEmpty)
                    Text(
                      'No product sales recorded in $_range.',
                      style: TextStyle(color: AppColors.muted(context)),
                    )
                  else
                    ...topProducts.take(10).map(
                          (item) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.tint(context),
                              child: Text(
                                '${item.qty}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${item.qty} pair(s) sold'),
                            trailing: Text(
                              Formatters.currency(item.revenue),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon, Color color) {
    return SizedBox(
      width: 210,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.14),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
