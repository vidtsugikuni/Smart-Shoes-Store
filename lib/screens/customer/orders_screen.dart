import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/delivery_constants.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/store_order.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/status_badge.dart';
import 'order_tracking_screen.dart';

/// My Orders Screen showing customer orders and live statuses (Pending, Processing, Shipping, Delivered, Cancelled).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _selectedStatus = 'All';
  OrderProvider? _liveOrders;
  String? _liveUid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final auth = context.read<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid != null) {
      _liveOrders = context.read<OrderProvider>();
      _liveUid = uid;
      _liveOrders!.bindCustomerOrders(uid);
      await _liveOrders!.loadForUser(uid);
    }
  }

  @override
  void dispose() {
    if (_liveUid != null) _liveOrders?.stopOrderFeed(scope: 'customer:$_liveUid');
    super.dispose();
  }

  Future<void> _cancelOrder(StoreOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Order'),
        content: Text('Cancel order #${order.id}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Order'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(110, 42),
            ),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final cancelled =
            await context.read<OrderProvider>().cancelOrder(order.id);
        if (cancelled != null && mounted) {
          context.read<ProductProvider>().incrementLocalStock(cancelled.items);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Order #${order.id} cancelled and stock restored.'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
  }

  void _buyAgain(StoreOrder order) {
    final catalog = context.read<ProductProvider>();
    final cart = context.read<CartProvider>();
    int addedCount = 0;

    for (final item in order.items) {
      final product = catalog.findById(item.productId);
      if (product != null && product.stock > 0) {
        if (cart.tryAdd(
          product,
          item.size,
          item.color,
          quantity: item.quantity,
        )) {
          addedCount++;
        }
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          addedCount > 0
              ? 'Added $addedCount item(s) from #${order.id} to cart.'
              : 'Items from #${order.id} are currently unavailable.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final statuses = {
      'All',
      ...AppConstants.orderStatuses,
      'Confirmed',
      'Preparing',
      'Driver Assigned',
      'Out for Delivery',
      'Delivery Failed',
    }.toList();
    final auth = context.watch<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    final ownOrders = provider.orders.where((o) => o.userId == uid).toList();
    final filtered = _selectedStatus == 'All'
        ? ownOrders
        : ownOrders
            .where(
              (o) =>
                  o.status == _selectedStatus ||
                  o.effectiveDeliveryStatus == _selectedStatus,
            )
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: statuses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final status = statuses[index];
                final selected = status == _selectedStatus;
                return ChoiceChip(
                  label: Text(
                    status,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _selectedStatus = status),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: provider.loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No Orders Yet',
                        subtitle: _selectedStatus == 'All'
                            ? 'When you place an order, you can track its delivery status here.'
                            : 'No orders currently marked as $_selectedStatus.',
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) {
                            final order = filtered[index];
                            return Card(
                              child: ExpansionTile(
                                tilePadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                childrenPadding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Order #${order.id}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    StatusBadge(status: order.status),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      Text(
                                        Formatters.shortDate(order.createdAt),
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        Formatters.currency(order.total),
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                children: [
                                  const Divider(),
                                  _OrderProgressTimeline(status: order.status),
                                  const Divider(),
                                  ...order.items.map(
                                    (item) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${item.quantity}x ${item.name} (Size ${item.size}, ${item.color})',
                                              style:
                                                  const TextStyle(fontSize: 13),
                                            ),
                                          ),
                                          Text(
                                            Formatters.currency(item.lineTotal),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Divider(),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Deliver to: ${order.customerName} • ${order.phone}\n${order.address}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Payment: ${order.paymentMethod}',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      StatusBadge(status: order.paymentStatus),
                                      if (order.paymentReference != null &&
                                          order.paymentReference!.isNotEmpty)
                                        Text(
                                          'Ref: ${order.paymentReference}',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Text(
                                        'Subtotal ${Formatters.currency(order.subtotal)} • Delivery ${order.deliveryFee == 0 ? 'FREE' : Formatters.currency(order.deliveryFee)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      if (order.discount > 0) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '• -${Formatters.currency(order.discount)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.success,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.tonalIcon(
                                      onPressed: () =>
                                          Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => OrderTrackingScreen(
                                            order: order,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.location_searching_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Track Live Delivery'),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      if (order.status == 'Pending')
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () =>
                                                _cancelOrder(order),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.error,
                                              side: const BorderSide(
                                                color: AppColors.error,
                                              ),
                                              minimumSize:
                                                  const Size.fromHeight(42),
                                            ),
                                            icon: const Icon(
                                              Icons.cancel_outlined,
                                              size: 18,
                                            ),
                                            label: const Text('Cancel Order'),
                                          ),
                                        ),
                                      if (order.status == 'Pending')
                                        const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () => _buyAgain(order),
                                          style: ElevatedButton.styleFrom(
                                            minimumSize:
                                                const Size.fromHeight(42),
                                          ),
                                          icon: const Icon(
                                            Icons.replay_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Buy Again'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _OrderProgressTimeline extends StatelessWidget {
  final String status;

  const _OrderProgressTimeline({required this.status});

  static const _steps = ['Pending', 'Processing', 'Shipping', 'Delivered'];

  @override
  Widget build(BuildContext context) {
    if (status == 'Cancelled') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.cancel_outlined, size: 18, color: AppColors.error),
            SizedBox(width: 8),
            Text(
              'This order was cancelled.',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    final normalized = DeliveryConstants.normalizeStatus(status);
    final mapped = switch (normalized) {
      'Pending' => 'Pending',
      'Confirmed' || 'Preparing' || 'Ready for Pickup' => 'Processing',
      'Driver Assigned' || 'Picked Up' || 'Out for Delivery' => 'Shipping',
      'Delivered' => 'Delivered',
      _ => status,
    };
    final currentIndex = _steps.indexOf(mapped);
    final activeIdx = currentIndex == -1 ? 0 : currentIndex;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: List.generate(_steps.length * 2 - 1, (i) {
          if (i.isOdd) {
            final lineDone = (i ~/ 2) < activeIdx;
            return Expanded(
              child: Container(
                height: 3,
                color:
                    lineDone ? AppColors.primary : AppColors.outline(context),
              ),
            );
          }
          final stepIdx = i ~/ 2;
          final done = stepIdx <= activeIdx;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: done ? AppColors.primary : AppColors.tint(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  done ? Icons.check_rounded : Icons.circle_outlined,
                  size: 13,
                  color: done ? Colors.white : AppColors.muted(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _steps[stepIdx],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                  color: done ? AppColors.primary : AppColors.muted(context),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
