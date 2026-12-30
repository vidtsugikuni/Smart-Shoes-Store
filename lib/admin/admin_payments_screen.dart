import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/payment_methods.dart';
import '../core/widgets/empty_state.dart';
import '../providers/delivery_provider.dart';
import '../providers/order_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';

/// Dedicated Admin Payment Management screen for verifying ABA/ACLEDA KHQR references,
/// tracking refunds, and monitoring driver COD cash settlement.
class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  String _search = '';
  String _statusFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final ordersProvider = context.watch<OrderProvider>();
    final deliveryProvider = context.watch<DeliveryProvider>();
    final orders = ordersProvider.orders;

    final paidTotal = orders
        .where((o) => o.paymentStatus == 'Paid' && o.status != 'Cancelled')
        .fold<double>(0.0, (s, o) => s + o.total);
    final pendingCount = ordersProvider.pendingPaymentVerificationCount;
    final codCollected = orders.fold<double>(
      0.0,
      (s, o) => s + o.codCollectedAmount,
    );
    final unsettledCod = deliveryProvider.drivers.fold<double>(
      0.0,
      (s, d) => s + d.unsettledCodAmount,
    );

    final filtered = orders.where((o) {
      final matchesStatus =
          _statusFilter == 'All' || o.paymentStatus == _statusFilter;
      final q = _search.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          o.id.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.paymentMethod.toLowerCase().contains(q) ||
          (o.paymentReference ?? '').toLowerCase().contains(q);
      return matchesStatus && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Payment Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink(context),
                        ),
                      ),
                      Text(
                        'Verify ABA & ACLEDA KHQR transfers, manage refunds, and reconcile COD cash.',
                        style: TextStyle(color: AppColors.muted(context)),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () {
                    ordersProvider.loadAll();
                    deliveryProvider.loadAdminDeliveryData();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _kpi('Verified Paid', Formatters.currency(paidTotal),
                    Icons.verified_rounded, AppColors.success),
                _kpi('Awaiting Verification', '$pendingCount',
                    Icons.hourglass_top_rounded, AppColors.warning),
                _kpi('COD Collected', Formatters.currency(codCollected),
                    Icons.payments_outlined, AppColors.primary),
                _kpi('Unsettled Driver COD', Formatters.currency(unsettledCod),
                    Icons.account_balance_wallet_outlined, AppColors.info),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText:
                    'Search by payment reference (ABA-..., ACLEDA-...), Order ID, or customer...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ['All', ...PaymentMethods.paymentStatuses].map((s) {
                final selected = s == _statusFilter;
                return ChoiceChip(
                  label: Text(
                    s,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _statusFilter = s),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      icon: Icons.payments_outlined,
                      title: 'No Matching Payments',
                      subtitle:
                          'Customer COD, ABA KHQR, and ACLEDA KHQR transactions appear here.',
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final o = filtered[i];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'Order #${o.id}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                          StatusBadge(status: o.paymentStatus),
                                          StatusBadge(
                                            status: o.effectiveDeliveryStatus,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${o.customerName} • ${o.paymentMethod}'
                                        '${o.paymentReference != null ? ' • Ref: ${o.paymentReference}' : ''}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.muted(context),
                                        ),
                                      ),
                                      Text(
                                        Formatters.dateTime(o.createdAt),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.muted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      Formatters.currency(o.total),
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        if (o.paymentStatus ==
                                            'Awaiting Verification')
                                          FilledButton.tonalIcon(
                                            onPressed: () async {
                                              await ordersProvider
                                                  .updatePaymentStatus(
                                                o.id,
                                                'Paid',
                                              );
                                              if (o.status == 'Pending') {
                                                await ordersProvider
                                                    .updateStatus(
                                                  o.id,
                                                  'Confirmed',
                                                );
                                              }
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'Payment verified for #${o.id}.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.verified_rounded,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Verify & Mark Paid',
                                            ),
                                          ),
                                        if (o.paymentStatus == 'Paid')
                                          TextButton(
                                            onPressed: () => ordersProvider
                                                .updatePaymentStatus(
                                              o.id,
                                              'Refunded',
                                            ),
                                            child: const Text(
                                              'Mark Refunded',
                                              style: TextStyle(
                                                color: AppColors.error,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(String label, String value, IconData icon, Color color) {
    return SizedBox(
      width: 185,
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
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
