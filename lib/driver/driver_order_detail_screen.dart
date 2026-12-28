import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/delivery_constants.dart';
import '../models/delivery_record.dart';
import '../models/store_order.dart';
import '../providers/auth_provider.dart';
import '../providers/delivery_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';

/// Driver Order Detail screen with customer address/map, navigation, direct call,
/// workflow status transitions, COD cash collection confirmation, and 6-digit OTP verification.
class DriverOrderDetailScreen extends StatefulWidget {
  final StoreOrder order;

  const DriverOrderDetailScreen({super.key, required this.order});

  @override
  State<DriverOrderDetailScreen> createState() =>
      _DriverOrderDetailScreenState();
}

class _DriverOrderDetailScreenState extends State<DriverOrderDetailScreen> {
  bool _busy = false;

  Future<void> _callCustomer(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (!await launchUrl(uri) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dial customer at $phone')),
      );
    }
  }

  Future<void> _openNavigation(StoreOrder order, DeliveryRecord? record) async {
    final lat = record?.deliveryLatitude ?? order.deliveryLatitude;
    final lng = record?.deliveryLongitude ?? order.deliveryLongitude;
    final Uri uri;
    if (lat != null && lng != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
      );
    } else {
      final encoded = Uri.encodeComponent(order.address);
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$encoded',
      );
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open maps navigation app.')),
      );
    }
  }

  Future<void> _transition(
    StoreOrder order,
    String nextStatus, {
    String notes = '',
    String? failureReason,
  }) async {
    final auth = context.read<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid == null || _busy) return;
    setState(() => _busy = true);
    try {
      await context.read<DeliveryProvider>().updateOrderDeliveryStatus(
            orderId: order.id,
            nextStatus: nextStatus,
            actorUid: uid,
            actorRole: 'driver',
            notes: notes,
            failureReason: failureReason,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order #${order.id} updated to $nextStatus.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showConfirmDeliveryOtpDialog(StoreOrder order) async {
    final otpCtrl = TextEditingController();
    final isCodDue = order.codAmountToCollect > 0;
    bool codConfirmed = !isCodDue;
    bool submitting = false;
    String? error;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Confirm Delivery with OTP'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ask the customer for their 6-digit delivery confirmation code after handing over the parcel.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                  ),
                  decoration: const InputDecoration(
                    labelText: '6-Digit Customer OTP',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                if (isCodDue)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        'I collected ${Formatters.currency(order.codAmountToCollect)} COD cash',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      value: codConfirmed,
                      onChanged: submitting
                          ? null
                          : (v) =>
                              setModalState(() => codConfirmed = v ?? false),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Order is already paid. Do NOT collect cash.',
                      style: TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: AppColors.trackingError,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (isCodDue && !codConfirmed) {
                        setModalState(
                          () => error =
                              'Confirm cash collection of ${Formatters.currency(order.codAmountToCollect)} first.',
                        );
                        return;
                      }
                      setModalState(() {
                        submitting = true;
                        error = null;
                      });
                      try {
                        await context.read<DeliveryProvider>().verifyDriverOtp(
                              orderId: order.id,
                              otp: otpCtrl.text.trim(),
                              codCollected: isCodDue,
                              codCollectedAmount:
                                  isCodDue ? order.codAmountToCollect : 0.0,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Order #${order.id} verified and marked Delivered!',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setModalState(() {
                            submitting = false;
                            error = e.toString();
                          });
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                minimumSize: const Size(140, 44),
              ),
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Verify & Complete'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReportFailureDialog(StoreOrder order) async {
    const presets = [
      'Customer unreachable by phone',
      'Incorrect or incomplete address',
      'Customer requested reschedule',
      'Customer refused parcel',
    ];
    String selected = presets.first;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Report Failed Delivery'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Failure Reason'),
                items: presets
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selected = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Additional Notes (Optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.trackingError,
              ),
              child: const Text('Mark Failed'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final reason = notesCtrl.text.trim().isNotEmpty
          ? '$selected — ${notesCtrl.text.trim()}'
          : selected;
      await _transition(
        order,
        'Delivery Failed',
        notes: reason,
        failureReason: reason,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryProvider>();

    return StreamBuilder<StoreOrder?>(
      stream: delivery.watchOrder(widget.order.id),
      initialData: widget.order,
      builder: (context, orderSnap) {
        final order = orderSnap.data ?? widget.order;
        return StreamBuilder<DeliveryRecord?>(
          stream: delivery.watchDelivery(order.id),
          builder: (context, deliverySnap) {
            final record = deliverySnap.data;
            final status = record?.deliveryStatus.isNotEmpty == true
                ? record!.deliveryStatus
                : order.effectiveDeliveryStatus;
            final destLat = record?.deliveryLatitude ?? order.deliveryLatitude;
            final destLng =
                record?.deliveryLongitude ?? order.deliveryLongitude;
            final destPoint = (destLat != null && destLng != null)
                ? LatLng(destLat, destLng)
                : const LatLng(
                    DeliveryConstants.defaultLat,
                    DeliveryConstants.defaultLng,
                  );

            final codDue = order.codAmountToCollect;

            return Scaffold(
              appBar: AppBar(title: Text('Delivery #${order.id}')),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Payment / COD Collection Alert Banner
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: (codDue > 0
                                  ? AppColors.warning
                                  : AppColors.success)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: (codDue > 0
                                    ? AppColors.warning
                                    : AppColors.success)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              codDue > 0
                                  ? Icons.payments_rounded
                                  : Icons.verified_rounded,
                              color: codDue > 0
                                  ? AppColors.warning
                                  : AppColors.success,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    codDue > 0
                                        ? 'Collect Cash On Delivery: ${Formatters.currency(codDue)}'
                                        : 'Already Paid (${order.paymentMethod})',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: codDue > 0
                                          ? AppColors.warning
                                          : AppColors.success,
                                    ),
                                  ),
                                  Text(
                                    codDue > 0
                                        ? 'Confirm exact cash collection when completing OTP verification.'
                                        : 'Payment status: ${order.paymentStatus}. Do NOT collect cash.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.ink(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(status: status),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Customer & Address Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Customer & Drop-Off',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                order.customerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              Text(order.phone),
                              const SizedBox(height: 6),
                              Text(
                                order.address,
                                style: TextStyle(
                                  color: AppColors.muted(context),
                                  height: 1.4,
                                ),
                              ),
                              if (order.deliveryNotes.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Instructions: ${order.deliveryNotes}',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _callCustomer(order.phone),
                                      icon: const Icon(Icons.call_rounded,
                                          size: 18),
                                      label: const Text('Call Customer'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.tonalIcon(
                                      onPressed: () =>
                                          _openNavigation(order, record),
                                      icon: const Icon(Icons.navigation_rounded,
                                          size: 18),
                                      label: const Text('Open Navigation'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Destination Map
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SizedBox(
                          height: 210,
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: destPoint,
                              initialZoom: 14,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: DeliveryConstants.mapTileUrl,
                                subdomains: DeliveryConstants.mapSubdomains,
                                userAgentPackageName:
                                    'com.m3shoes.smart_shoe_store',
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: destPoint,
                                    width: 44,
                                    height: 44,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: AppColors.primary,
                                      size: 42,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Product Summary
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Items (${order.totalItemsCount})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...order.items.map(
                                (item) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${item.quantity}x ${item.name} (Size ${item.size}, ${item.color})',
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
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Workflow Action Buttons
                      if (status == 'Driver Assigned')
                        ElevatedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _transition(
                                    order,
                                    'Picked Up',
                                    notes: 'Driver accepted & picked up parcel',
                                  ),
                          icon: const Icon(Icons.inventory_rounded),
                          label: const Text('Accept & Confirm Pickup'),
                        ),
                      if (status == 'Picked Up')
                        ElevatedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _transition(
                                    order,
                                    'Out for Delivery',
                                    notes: 'Driver started delivery trip',
                                  ),
                          icon: const Icon(Icons.delivery_dining_rounded),
                          label: const Text('Start Delivery (Enable Live GPS)'),
                        ),
                      if (status == 'Out for Delivery' || status == 'Shipping')
                        ElevatedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _showConfirmDeliveryOtpDialog(order),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.success,
                          ),
                          icon: const Icon(Icons.verified_user_rounded),
                          label: const Text(
                              'Confirm Delivery (Enter 6-Digit OTP)'),
                        ),
                      if (const {
                        'Driver Assigned',
                        'Picked Up',
                        'Out for Delivery',
                        'Shipping',
                      }.contains(status)) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _showReportFailureDialog(order),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.trackingError,
                            side: const BorderSide(
                              color: AppColors.trackingError,
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          icon: const Icon(Icons.error_outline_rounded),
                          label: const Text('Report Failed Delivery'),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
