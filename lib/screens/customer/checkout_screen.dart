import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/payment_methods.dart';
import '../../core/widgets/gradient_button.dart';
import '../../models/cart_item.dart';
import '../../models/delivery_address.dart';
import '../../models/delivery_zone.dart';
import '../../models/store_order.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/bank_payment_sheet.dart';
import '../../widgets/delivery_pin_picker.dart';
import '../../widgets/delivery_map_panel.dart';
import 'addresses_screen.dart';
import 'order_success_screen.dart';

/// Checkout Screen with saved Cambodia addresses, configurable delivery zones,
/// Cash On Delivery / ABA KHQR / ACLEDA KHQR payment options, and order placement.
class CheckoutScreen extends StatefulWidget {
  final List<CartItem>? directItems;

  const CheckoutScreen({super.key, this.directItems});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _promoController = TextEditingController();

  String _selectedPaymentId = PaymentMethods.cod.id;
  String _selectedZoneId = 'phnom_penh';
  double? _deliveryLatitude;
  double? _deliveryLongitude;
  String? _appliedPromo;
  bool _awaitingPaymentDialog = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().profile;
    _nameController = TextEditingController(text: user?.name ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _addressController = TextEditingController(text: user?.address ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    DeliveryProvider? delivery;
    try {
      delivery = context.read<DeliveryProvider>();
    } catch (_) {
      delivery = null;
    }

    await orderProvider.loadPaymentSettings();
    if (delivery != null) {
      await delivery.loadZones();
      final uid = auth.profile?.id ?? auth.user?.uid;
      if (uid != null) {
        await delivery.loadAddresses(uid);
        final def = delivery.defaultAddress;
        if (def != null && mounted) {
          _applyAddress(def);
        }
      }
    }
  }

  void _applyAddress(DeliveryAddress address) {
    setState(() {
      _nameController.text = address.fullName;
      _phoneController.text = address.phone;
      _addressController.text = address.formattedAddress;
      _notesController.text = address.instructions;
      _selectedZoneId = address.zoneId;
      _deliveryLatitude = address.latitude;
      _deliveryLongitude = address.longitude;
    });
  }

  Future<void> _pickSavedAddress() async {
    final chosen = await Navigator.of(context).push<DeliveryAddress>(
      MaterialPageRoute(
        builder: (_) => const AddressesScreen(selectMode: true),
      ),
    );
    if (chosen != null && mounted) {
      _applyAddress(chosen);
    }
  }

  Future<void> _pickDeliveryPin() async {
    final pin = await showDialog<LatLng>(
      context: context,
      builder: (_) => DeliveryPinPickerDialog(
        initialLocation: deliveryPoint(_deliveryLatitude, _deliveryLongitude),
      ),
    );
    if (pin != null && mounted) {
      setState(() { _deliveryLatitude = pin.latitude; _deliveryLongitude = pin.longitude; });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _promoController.dispose();
    super.dispose();
  }

  DeliveryZone _resolveSelectedZone(DeliveryProvider? delivery) {
    final zones = (delivery?.zones.isNotEmpty ?? false)
        ? delivery!.zones
        : DeliveryZone.defaults;
    final match = zones.where((z) => z.id == _selectedZoneId).toList();
    return match.isNotEmpty ? match.first : zones.first;
  }

  Future<void> _placeOrder() async {
    if (_submitting || _awaitingPaymentDialog) return;
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final orderProvider = context.read<OrderProvider>();
    final productProvider = context.read<ProductProvider>();
    DeliveryProvider? delivery;
    try {
      delivery = context.read<DeliveryProvider>();
    } catch (_) {
      delivery = null;
    }

    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to place an order.')),
      );
      context.go('/login');
      return;
    }

    final itemsToBuy = widget.directItems ?? cart.items;
    final zone = _resolveSelectedZone(delivery);
    final method = orderProvider.paymentSettings.resolve(
      PaymentMethods.byId(_selectedPaymentId),
    );

    // Prefer trusted backend quote validation when online & configured.
    double effectiveFee = zone.fee;
    double effectiveThreshold = zone.freeShippingThreshold;
    if (delivery != null) {
      final quote = await delivery.fetchTrustedOrderQuote(
        items: itemsToBuy
            .map((i) => {'productId': i.product.id, 'quantity': i.quantity})
            .toList(),
        zoneId: zone.id,
        promoCode: _appliedPromo,
      );
      if (quote != null) {
        effectiveFee = quote.deliveryFee;
        if (quote.deliveryFee == 0) {
          effectiveThreshold = 0;
        }
      }
    }

    final totals = CartTotals.fromItems(
      itemsToBuy,
      promoCode: _appliedPromo,
      deliveryFeeOverride: effectiveFee,
      freeShippingThreshold: effectiveThreshold,
    );

    var paymentStatus = 'Unpaid';
    String? paymentReference;

    if (method.isBankTransfer) {
      _awaitingPaymentDialog = true;
      try {
        final pendingRef =
            '${method.shortCode}-${const Uuid().v4().substring(0, 6).toUpperCase()}';
        if (!mounted) return;
        final result = await BankPaymentDialog.show(
          context,
          method: method,
          amountUsd: totals.total,
          pendingReference: pendingRef,
        );
        if (result == null) return;
        paymentStatus = 'Awaiting Verification';
        paymentReference = result.reference;
      } finally {
        _awaitingPaymentDialog = false;
      }
    }

    if (!mounted) return;
    setState(() => _submitting = true);
    try {
      final orderId = await orderProvider.placeOrder(
        userId: uid,
        name: _nameController.text,
        phone: _phoneController.text,
        address: _addressController.text,
        cart: cart,
        directItems: widget.directItems,
        paymentMethod: method.title,
        paymentStatus: paymentStatus,
        paymentReference: paymentReference,
        promoCode: _appliedPromo,
        deliveryZoneId: zone.id,
        deliveryFeeOverride: effectiveFee,
        freeShippingThreshold: effectiveThreshold,
        deliveryLatitude: _deliveryLatitude,
        deliveryLongitude: _deliveryLongitude,
        deliveryNotes: _notesController.text,
      );
      productProvider.decrementLocalStock(
        itemsToBuy
            .map(
              (i) => OrderItem(
                productId: i.product.id,
                name: i.product.name,
                image:
                    i.product.images.isNotEmpty ? i.product.images.first : '',
                price: i.product.price,
                size: i.size,
                color: i.color,
                quantity: i.quantity,
              ),
            )
            .toList(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderSuccessScreen(
            orderNumber: orderId,
            paymentMethod: method.title,
            paymentStatus: paymentStatus,
            paymentReference: paymentReference,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final paymentSettings = context.watch<OrderProvider>().paymentSettings;
    DeliveryProvider? delivery;
    try {
      delivery = context.watch<DeliveryProvider>();
    } catch (_) {
      delivery = null;
    }

    final zones = (delivery?.zones.isNotEmpty ?? false)
        ? delivery!.zones.where((z) => z.active).toList()
        : DeliveryZone.defaults;
    final activeZones = zones.isNotEmpty ? zones : DeliveryZone.defaults;
    final selectedZone = _resolveSelectedZone(delivery);

    final checkoutItems = widget.directItems ?? cart.items;
    final itemCount =
        checkoutItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final totals = CartTotals.fromItems(
      checkoutItems,
      promoCode: _appliedPromo,
      deliveryFeeOverride: selectedZone.fee,
      freeShippingThreshold: selectedZone.freeShippingThreshold,
    );
    final selectedMethod = paymentSettings.resolve(
      PaymentMethods.byId(_selectedPaymentId),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.tint(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: AppColors.primary,
                              child: Text(
                                '1',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Delivery Info',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        Icon(Icons.chevron_right_rounded, size: 16),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: AppColors.primary,
                              child: Text(
                                '2',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Payment',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        Icon(Icons.chevron_right_rounded, size: 16),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: AppColors.primary,
                              child: Text(
                                '3',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Confirm',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.local_shipping_outlined,
                                  color: AppColors.primary),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Shipping Details',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (delivery != null)
                                TextButton.icon(
                                  onPressed: _pickSavedAddress,
                                  icon: const Icon(
                                    Icons.bookmark_border_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Saved Addresses'),
                                ),
                            ],
                          ),
                          if (_deliveryLatitude != null &&
                              _deliveryLongitude != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.gps_fixed_rounded,
                                    size: 14,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Map pin attached (${_deliveryLatitude!.toStringAsFixed(4)}, ${_deliveryLongitude!.toStringAsFixed(4)})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            validator: (v) =>
                                Validators.requiredField(v, label: 'Full Name'),
                            decoration: const InputDecoration(
                              labelText: 'Full Name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            validator: Validators.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _addressController,
                            onChanged: (_) {
                              // A manually changed address must not retain a previous pin.
                              if (_deliveryLatitude != null || _deliveryLongitude != null) {
                                setState(() { _deliveryLatitude = null; _deliveryLongitude = null; });
                              }
                            },
                            maxLines: 3,
                            validator: (v) => Validators.requiredField(
                              v,
                              label: 'Delivery Address',
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Delivery Address',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _pickDeliveryPin,
                            icon: const Icon(Icons.location_on_outlined),
                            label: Text(_deliveryLatitude == null ? 'Pin delivery location (optional)' : 'Change delivery map pin'),
                          ),
                          if (_deliveryLatitude == null)
                            Text('Add a map pin so your driver can navigate to the exact drop-off.',
                              style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              labelText: 'Delivery Instructions (Optional)',
                              prefixIcon: Icon(Icons.notes_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Delivery Zone',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: activeZones.map((zone) {
                              final selected = zone.id == selectedZone.id;
                              return ChoiceChip(
                                label: Text(
                                  '${zone.name} (${Formatters.currency(zone.fee)})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.ink(context),
                                  ),
                                ),
                                selected: selected,
                                showCheckmark: false,
                                onSelected: (_) =>
                                    setState(() => _selectedZoneId = zone.id),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Free delivery on orders \$${selectedZone.freeShippingThreshold.toStringAsFixed(0)}+ or with code FREESHIP.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.payments_outlined,
                                  color: AppColors.primary),
                              SizedBox(width: 8),
                              Text(
                                'Payment Method',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...PaymentMethods.all.map(
                            (option) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _paymentMethodTile(
                                paymentSettings.resolve(option),
                              ),
                            ),
                          ),
                          if (selectedMethod.isBankTransfer) ...[
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: selectedMethod.primaryColor
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selectedMethod.primaryColor
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 18,
                                    color: selectedMethod.primaryColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'A scannable ${selectedMethod.shortCode} KHQR code (USD & KHR) for ${selectedMethod.accountName} (${selectedMethod.accountNumber}) will open next. Orders remain Awaiting Verification until confirmed.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: AppColors.ink(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.local_offer_outlined,
                                  color: AppColors.primary),
                              SizedBox(width: 8),
                              Text(
                                'Promo Code',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _promoController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: const InputDecoration(
                                    hintText: 'Enter STEP10, FREESHIP, SMART20',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton(
                                onPressed: () => setState(
                                  () => _appliedPromo =
                                      _promoController.text.trim(),
                                ),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(88, 48),
                                ),
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                          if (totals.promoMessage != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              totals.promoMessage!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: totals.promoCode != null
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: CartTotals.promoHints.entries
                                .map(
                                  (e) => ActionChip(
                                    label: Text('${e.key} • ${e.value}'),
                                    onPressed: () {
                                      _promoController.text = e.key;
                                      setState(() => _appliedPromo = e.key);
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order Summary ($itemCount ${itemCount == 1 ? 'item' : 'items'})',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...checkoutItems.map(
                            (item) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${item.quantity}x ${item.product.name} (${item.size}, ${item.color})',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Text(
                                    Formatters.currency(item.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 22),
                          _summaryRow(
                            'Subtotal',
                            Formatters.currency(totals.subtotal),
                          ),
                          _summaryRow(
                            'Delivery Fee (${selectedZone.name})',
                            totals.deliveryFee == 0
                                ? 'FREE'
                                : Formatters.currency(totals.deliveryFee),
                          ),
                          if (totals.discount > 0)
                            _summaryRow(
                              totals.promoCode != null
                                  ? 'Discount (${totals.promoCode})'
                                  : 'Discount (${(AppConstants.discountRate * 100).round()}%)',
                              '-${Formatters.currency(totals.discount)}',
                              valueColor: AppColors.success,
                            ),
                          const Divider(height: 20),
                          _summaryRow(
                            'Total Price',
                            Formatters.currency(totals.total),
                            bold: true,
                            valueColor: AppColors.primary,
                          ),
                          if (selectedMethod.isBankTransfer)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'KHQR Equivalent: ≈ ${PaymentMethods.formatKhr(totals.total)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selectedMethod.primaryColor,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  GradientButton(
                    label: _ctaLabel(),
                    icon: Icons.check_circle_outline_rounded,
                    loading: _submitting,
                    onPressed: checkoutItems.isEmpty ? null : _placeOrder,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _ctaLabel() {
    final method = PaymentMethods.byId(_selectedPaymentId);
    if (!method.isBankTransfer) return 'Place Order';
    return 'Pay with ${method.shortCode} & Place Order';
  }

  Widget _paymentMethodTile(PaymentMethodOption option) {
    final selected = option.id == _selectedPaymentId;
    return InkWell(
      onTap: () => setState(() => _selectedPaymentId = option.id),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? option.primaryColor.withValues(alpha: 0.12)
              : AppColors.bg(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? option.primaryColor : AppColors.outline(context),
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: option.primaryColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: option.isBankTransfer
                  ? Text(
                      option.shortCode == 'ABA' ? 'ABA' : 'AC',
                      style: TextStyle(
                        color: option.primaryColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    )
                  : Icon(option.icon, color: option.primaryColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          option.title,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink(context),
                          ),
                        ),
                      ),
                      if (option.badgeLabel.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: option.primaryColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            option.badgeLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: option.primaryColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    option.subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? option.primaryColor : AppColors.muted(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                fontSize: bold ? 16 : 14,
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
