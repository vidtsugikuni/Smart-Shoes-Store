import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/payment_methods.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/gradient_button.dart';
import '../../providers/cart_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/shoe_image.dart';
import 'checkout_screen.dart';

/// Shopping Cart Screen with quantity update, item removal, subtotal, discount, delivery fee, and grand total.
class CartScreen extends StatelessWidget {
  final VoidCallback? onBrowseShoes;

  const CartScreen({super.key, this.onBrowseShoes});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text('Shopping Cart (${cart.count})'),
        actions: [
          if (cart.items.isNotEmpty)
            TextButton(
              onPressed: cart.clear,
              child: const Text('Clear'),
            ),
        ],
      ),
      body: cart.items.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your Cart is Empty',
              subtitle:
                  'Explore our latest sneakers and running shoes to find your perfect fit.',
              actionLabel: 'Start Shopping',
              onAction: onBrowseShoes,
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  children: [
                    if (cart.subtotal < AppConstants.freeShippingThreshold)
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.local_shipping_outlined,
                                size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Add ${Formatters.currency(AppConstants.freeShippingThreshold - cart.subtotal)} more for FREE delivery!',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: cart.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, index) {
                          final item = cart.items[index];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 78,
                                    height: 78,
                                    child: ShoeImage(
                                      imageUrl: item.product.images.isNotEmpty
                                          ? item.product.images.first
                                          : '',
                                      borderRadius: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Size ${item.size} • ${item.color}',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          Formatters.currency(item.total),
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      IconButton(
                                        onPressed: () => cart.remove(item.key),
                                        tooltip: 'Remove item',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AppColors.error,
                                          size: 20,
                                        ),
                                      ),
                                      Container(
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                width: 32,
                                                height: 32,
                                              ),
                                              padding: EdgeInsets.zero,
                                              onPressed: () =>
                                                  cart.changeQuantity(
                                                item.key,
                                                item.quantity - 1,
                                              ),
                                              icon: const Icon(Icons.remove,
                                                  size: 16),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                              ),
                                              child: Text(
                                                '${item.quantity}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                width: 32,
                                                height: 32,
                                              ),
                                              padding: EdgeInsets.zero,
                                              onPressed: () =>
                                                  cart.changeQuantity(
                                                item.key,
                                                item.quantity + 1,
                                              ),
                                              icon: const Icon(Icons.add,
                                                  size: 16),
                                            ),
                                          ],
                                        ),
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
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        border: Border(
                          top: BorderSide(color: AppColors.outline(context)),
                        ),
                      ),
                      child: Column(
                        children: [
                          _RewardProgressBanner(subtotal: cart.subtotal),
                          const SizedBox(height: 12),
                          _totalRow(
                            context,
                            'Cart Total',
                            Formatters.currency(cart.subtotal),
                          ),
                          _totalRow(
                            context,
                            'Discount',
                            cart.discount > 0
                                ? '-${Formatters.currency(cart.discount)}'
                                : Formatters.currency(0),
                            valueColor: cart.discount > 0
                                ? AppColors.success
                                : AppColors.muted(context),
                          ),
                          _totalRow(
                            context,
                            'Delivery Fee',
                            cart.deliveryFee == 0
                                ? 'FREE'
                                : Formatters.currency(cart.deliveryFee),
                          ),
                          const Divider(height: 18),
                          _totalRow(
                            context,
                            'Grand Total',
                            Formatters.currency(cart.total),
                            bold: true,
                            valueColor: AppColors.primary,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: PaymentMethods.all
                                .map(
                                  (m) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: m.primaryColor.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: m.primaryColor.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      m.shortCode == 'COD'
                                          ? 'Cash On Delivery'
                                          : '${m.shortCode} KHQR',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: m.primaryColor,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          GradientButton(
                            label: 'Proceed to Checkout',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const CheckoutScreen(),
                              ),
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

  Widget _totalRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                fontSize: bold ? 16 : 14,
                color: bold ? AppColors.ink(context) : AppColors.muted(context),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 18 : 14,
              color: valueColor ?? AppColors.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardProgressBanner extends StatelessWidget {
  final double subtotal;

  const _RewardProgressBanner({required this.subtotal});

  @override
  Widget build(BuildContext context) {
    final freeShip = AppConstants.freeShippingThreshold;
    final vipDiscount = AppConstants.discountThreshold;
    final unlockedAll = subtotal >= vipDiscount;
    final unlockedShip = subtotal >= freeShip;

    final target = unlockedShip ? vipDiscount : freeShip;
    final remaining = (target - subtotal).clamp(0.0, target);
    final progress = (subtotal / vipDiscount).clamp(0.0, 1.0);

    final message = unlockedAll
        ? 'VIP Perks Unlocked: FREE Shipping + 10% Off!'
        : unlockedShip
            ? 'Free Shipping unlocked! Add ${Formatters.currency(remaining)} for 10% OFF'
            : 'Add ${Formatters.currency(remaining)} more for FREE delivery';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.tint(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                unlockedAll
                    ? Icons.workspace_premium_rounded
                    : Icons.local_shipping_outlined,
                size: 16,
                color: unlockedAll ? AppColors.success : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppColors.outline(context),
              valueColor: AlwaysStoppedAnimation<Color>(
                unlockedAll ? AppColors.success : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
