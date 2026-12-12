import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_button.dart';
import '../../widgets/status_badge.dart';

/// Order Success Screen with celebration animation, Order Number, payment summary, and Continue Shopping button.
class OrderSuccessScreen extends StatefulWidget {
  final String orderNumber;
  final String? paymentMethod;
  final String? paymentStatus;
  final String? paymentReference;

  const OrderSuccessScreen({
    super.key,
    required this.orderNumber,
    this.paymentMethod,
    this.paymentStatus,
    this.paymentReference,
  });

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.elasticOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: _scale,
                    child: Container(
                      width: 118,
                      height: 118,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 64,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Order Placed Successfully!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink(context),
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Thank you for shopping with Smart Shoe Store. Your order is now being prepared.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.muted(context),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tint(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.outline(context)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Order Number: ',
                          style: TextStyle(color: AppColors.muted(context)),
                        ),
                        Text(
                          '#${widget.orderNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.paymentMethod != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          widget.paymentMethod!,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink(context),
                          ),
                        ),
                        if (widget.paymentStatus != null)
                          StatusBadge(status: widget.paymentStatus!),
                      ],
                    ),
                    if (widget.paymentReference != null &&
                        widget.paymentReference!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Reference: ${widget.paymentReference}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.muted(context),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 32),
                  GradientButton(
                    label: 'Continue Shopping',
                    icon: Icons.shopping_bag_outlined,
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      context.go('/home');
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      context.go('/home?tab=orders');
                    },
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('View My Orders'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
