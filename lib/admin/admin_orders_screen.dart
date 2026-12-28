import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/delivery_constants.dart';
import '../core/constants/payment_methods.dart';
import '../core/widgets/empty_state.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';

/// Admin Order Management screen displaying Order ID, Customer Name, Phone, Address, Total, Date, and Status controls.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  String _statusFilter = 'All';
  String _paymentFilter = 'All';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final allSelectableStatuses = {
      ...DeliveryConstants.allStatuses,
      ...AppConstants.orderStatuses,
    }.toList();
    final statuses = ['All', ...allSelectableStatuses];
    final paymentFilters = ['All', ...PaymentMethods.paymentStatuses];
    final awaitingCount = orderProvider.orders
        .where((o) => o.paymentStatus == 'Awaiting Verification')
        .length;

    final filtered = orderProvider.orders.where((o) {
      final matchesStatus = _statusFilter == 'All' || o.status == _statusFilter;
      final matchesPayment =
          _paymentFilter == 'All' || o.paymentStatus == _paymentFilter;
      final q = _search.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          o.id.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.phone.toLowerCase().contains(q) ||
          (o.paymentReference ?? '').toLowerCase().contains(q);
      return matchesStatus && matchesPayment && matchesSearch;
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
                        'Order Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink(context),
                        ),
                      ),
                      Text(
                        'Track customer purchases and update fulfillment statuses.',
                        style: TextStyle(color: AppColors.muted(context)),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: orderProvider.loadAll,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText:
                    'Search by Order ID, customer name, phone, or payment ref...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: statuses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final s = statuses[i];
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
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: paymentFilters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final p = paymentFilters[i];
                  final selected = p == _paymentFilter;
                  final label = p == 'All'
                      ? 'All Payments'
                      : (p == 'Awaiting Verification' && awaitingCount > 0
                          ? '$p ($awaitingCount)'
                          : p);
                  return FilterChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected ? Colors.white : AppColors.ink(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _paymentFilter = p),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: orderProvider.loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? const EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No Matching Orders',
                          subtitle:
                              'Orders placed by customers will appear here for fulfillment.',
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) {
                            final o = filtered[index];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Order #${o.id}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            StatusBadge(status: o.status),
                                          ],
                                        ),
                                        Text(
                                          Formatters.currency(o.total),
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 6,
                                      children: [
                                        Text(
                                          'Customer: ${o.customerName}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600),
                                        ),
                                        Text('Phone: ${o.phone}'),
                                        Text(
                                          'Date: ${Formatters.dateTime(o.createdAt)}',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Address: ${o.address}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          'Payment: ${o.paymentMethod}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        StatusBadge(status: o.paymentStatus),
                                        if (o.paymentReference != null &&
                                            o.paymentReference!.isNotEmpty)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Ref: ${o.paymentReference}',
                                                style: const TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              InkWell(
                                                onTap: () async {
                                                  await Clipboard.setData(
                                                    ClipboardData(
                                                      text: o.paymentReference!,
                                                    ),
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Copied ref: ${o.paymentReference}',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                child: const Padding(
                                                  padding: EdgeInsets.all(3),
                                                  child: Icon(
                                                    Icons.copy_rounded,
                                                    size: 14,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        if (o.paymentStatus ==
                                            'Awaiting Verification')
                                          FilledButton.tonalIcon(
                                            onPressed: () async {
                                              await orderProvider
                                                  .updatePaymentStatus(
                                                o.id,
                                                'Paid',
                                              );
                                              if (o.status == 'Pending') {
                                                await orderProvider
                                                    .updateStatus(
                                                  o.id,
                                                  'Processing',
                                                );
                                              }
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'Order #${o.id} verified as Paid.',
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
                                      ],
                                    ),
                                    const Divider(height: 20),
                                    ...o.items.map(
                                      (item) => Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 2),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${item.quantity}x ${item.name} (Size ${item.size}, ${item.color})',
                                                style: const TextStyle(
                                                    fontSize: 13),
                                              ),
                                            ),
                                            Text(
                                              Formatters.currency(
                                                  item.lineTotal),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Order Status:',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            DropdownButton<String>(
                                              value: allSelectableStatuses
                                                      .contains(o.status)
                                                  ? o.status
                                                  : 'Pending',
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              items: allSelectableStatuses
                                                  .map(
                                                    (s) => DropdownMenuItem(
                                                      value: s,
                                                      child: Text(s),
                                                    ),
                                                  )
                                                  .toList(),
                                              onChanged: (next) async {
                                                if (next == null ||
                                                    next == o.status) {
                                                  return;
                                                }
                                                try {
                                                  if (next == 'Cancelled' &&
                                                      DeliveryConstants
                                                          .canTransition(
                                                        fromStatus: o.status,
                                                        toStatus: 'Cancelled',
                                                        role: 'admin',
                                                      )) {
                                                    final cancelled =
                                                        await orderProvider
                                                            .cancelOrder(
                                                      o.id,
                                                      byAdmin: true,
                                                    );
                                                    if (cancelled != null &&
                                                        context.mounted) {
                                                      context
                                                          .read<
                                                              ProductProvider>()
                                                          .incrementLocalStock(
                                                            cancelled.items,
                                                          );
                                                    }
                                                  } else {
                                                    await orderProvider
                                                        .updateStatus(
                                                      o.id,
                                                      next,
                                                    );
                                                  }
                                                } catch (e) {
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          e.toString(),
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Payment:',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            DropdownButton<String>(
                                              value: PaymentMethods
                                                      .paymentStatuses
                                                      .contains(o.paymentStatus)
                                                  ? o.paymentStatus
                                                  : 'Unpaid',
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              items:
                                                  PaymentMethods.paymentStatuses
                                                      .map(
                                                        (s) => DropdownMenuItem(
                                                          value: s,
                                                          child: Text(s),
                                                        ),
                                                      )
                                                      .toList(),
                                              onChanged: (next) {
                                                if (next != null) {
                                                  orderProvider
                                                      .updatePaymentStatus(
                                                    o.id,
                                                    next,
                                                  );
                                                }
                                              },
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
}
