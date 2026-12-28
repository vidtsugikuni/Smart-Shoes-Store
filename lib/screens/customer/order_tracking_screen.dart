import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/delivery_constants.dart';
import '../../models/delivery_record.dart';
import '../../models/store_order.dart';
import '../../providers/delivery_provider.dart';
import '../../services/location_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/status_badge.dart';

/// Redesigned Customer Live Order Tracking Screen with:
/// - Real-time `flutter_map` (Customer Destination + Live Driver GPS + Distance/ETA + Stale warning)
/// - Full 8-step Delivery Progress Timeline (+ Failed/Returned/Cancelled states)
/// - Assigned Driver Profile Card with real `Call Driver` action
/// - Customer-Only 6-Digit Delivery Confirmation OTP card (backed by `/api/delivery-otp`)
/// - Order Summary, Delivery Address, Payment Status, Delivery History Audit Log, and Report a Problem.
class OrderTrackingScreen extends StatefulWidget {
  final StoreOrder order;

  const OrderTrackingScreen({super.key, required this.order});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  bool _generatingOtp = false;
  String? _otpError;

  Future<void> _callDriver(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (!await launchUrl(uri)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Call driver at $phone')),
        );
      }
    }
  }

  Future<void> _generateOtp(String orderId) async {
    setState(() {
      _generatingOtp = true;
      _otpError = null;
    });
    try {
      await context.read<DeliveryProvider>().generateCustomerOtp(orderId);
    } catch (e) {
      if (mounted) setState(() => _otpError = e.toString());
    } finally {
      if (mounted) setState(() => _generatingOtp = false);
    }
  }

  Future<void> _showReportProblemDialog(String orderId) async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report a Delivery Problem'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText:
                'Describe the issue (e.g., wrong address, delayed, damaged box)...',
          ),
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
              minimumSize: const Size(110, 42),
            ),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (submitted == true && controller.text.trim().isNotEmpty && mounted) {
      try {
        await context.read<DeliveryProvider>().reportDeliveryProblem(
              orderId: orderId,
              message: controller.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Problem reported to Smart Shoe Store support.'),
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

  @override
  Widget build(BuildContext context) {
    final deliveryProvider = context.watch<DeliveryProvider>();
    final isDark = AppColors.isDark(context);

    return StreamBuilder<StoreOrder?>(
      stream: deliveryProvider.watchOrder(widget.order.id),
      initialData: widget.order,
      builder: (context, orderSnap) {
        final order = orderSnap.data ?? widget.order;
        return StreamBuilder<DeliveryRecord?>(
          stream: deliveryProvider.watchDelivery(order.id),
          builder: (context, deliverySnap) {
            final record = deliverySnap.data;
            final currentStatus = record?.deliveryStatus.isNotEmpty == true
                ? record!.deliveryStatus
                : order.effectiveDeliveryStatus;
            final history = record != null && record.statusHistory.isNotEmpty
                ? record.statusHistory
                : order.statusHistory;

            final canShowOtp = const {
              'Driver Assigned',
              'Picked Up',
              'Out for Delivery',
            }.contains(currentStatus);

            final activeOtp = deliveryProvider.otpForOrder(order.id);

            return Scaffold(
              backgroundColor: isDark
                  ? AppColors.darkBackground
                  : AppColors.trackingBackground,
              appBar: AppBar(
                title: Text('Track #${order.id}'),
                actions: [
                  TextButton.icon(
                    onPressed: () => _showReportProblemDialog(order.id),
                    icon: const Icon(
                      Icons.flag_outlined,
                      size: 18,
                      color: AppColors.trackingError,
                    ),
                    label: const Text(
                      'Report',
                      style: TextStyle(color: AppColors.trackingError),
                    ),
                  ),
                ],
              ),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildHeroStatusCard(
                        context,
                        order: order,
                        record: record,
                        status: currentStatus,
                      ),
                      const SizedBox(height: 14),
                      _buildLiveMapCard(
                        context,
                        order: order,
                        record: record,
                        status: currentStatus,
                      ),
                      if (canShowOtp) ...[
                        const SizedBox(height: 14),
                        _buildCustomerOtpCard(
                          context,
                          orderId: order.id,
                          otp: activeOtp,
                        ),
                      ],
                      if (((record?.driverId.isNotEmpty ?? false) ||
                              order.hasDriver) &&
                          const {
                            'Driver Assigned',
                            'Picked Up',
                            'Out for Delivery',
                          }.contains(currentStatus)) ...[
                        const SizedBox(height: 14),
                        _buildDriverCard(
                          context,
                          name: record?.driverName.isNotEmpty == true
                              ? record!.driverName
                              : order.driverName,
                          phone: record?.driverPhone.isNotEmpty == true
                              ? record!.driverPhone
                              : order.driverPhone,
                          vehicle: record?.driverVehicle ?? '',
                          plate: record?.driverPlate ?? '',
                        ),
                      ],
                      const SizedBox(height: 14),
                      _buildProgressTimelineCard(context,
                          status: currentStatus),
                      const SizedBox(height: 14),
                      _buildDeliveryDetailsCard(context, order: order),
                      if (history.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildHistoryAuditCard(context, history: history),
                      ],
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: () => _showReportProblemDialog(order.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.trackingError,
                          side: const BorderSide(
                            color: AppColors.trackingError,
                          ),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        icon: const Icon(Icons.report_problem_outlined),
                        label: const Text('Report a Delivery Problem'),
                      ),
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

  Widget _buildHeroStatusCard(
    BuildContext context, {
    required StoreOrder order,
    required DeliveryRecord? record,
    required String status,
  }) {
    final destLat = record?.deliveryLatitude ?? order.deliveryLatitude;
    final destLng = record?.deliveryLongitude ?? order.deliveryLongitude;
    final drvLat = record?.driverLatitude;
    final drvLng = record?.driverLongitude;

    String? etaLabel;
    if (destLat != null &&
        destLng != null &&
        drvLat != null &&
        drvLng != null) {
      final km = LocationService.distanceKm(
        LatLng(drvLat, drvLng),
        LatLng(destLat, destLng),
      );
      etaLabel =
          '${LocationService.formatDistance(km)} away • Est. ${LocationService.estimateEtaText(km)}';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${order.id}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.paymentStatus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          if (etaLabel != null &&
              DeliveryConstants.gpsTrackableStatuses.contains(status)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.delivery_dining_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    etaLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if ((record?.failureReason ?? order.failureReason)?.isNotEmpty ==
              true) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.trackingError.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Delivery Note: ${record?.failureReason ?? order.failureReason}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveMapCard(
    BuildContext context, {
    required StoreOrder order,
    required DeliveryRecord? record,
    required String status,
  }) {
    final destLat = record?.deliveryLatitude ?? order.deliveryLatitude;
    final destLng = record?.deliveryLongitude ?? order.deliveryLongitude;
    final drvLat = record?.driverLatitude;
    final drvLng = record?.driverLongitude;
    final trackingActive = record?.trackingActive == true &&
        DeliveryConstants.gpsTrackableStatuses.contains(status);

    final destPoint =
        (destLat != null && destLng != null) ? LatLng(destLat, destLng) : null;
    final driverPoint = (drvLat != null && drvLng != null && trackingActive)
        ? LatLng(drvLat, drvLng)
        : null;

    final center = driverPoint ??
        destPoint ??
        const LatLng(
            DeliveryConstants.defaultLat, DeliveryConstants.defaultLng);

    final isStale = trackingActive &&
        LocationService.isLocationStale(record?.driverLocationUpdatedAt);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Icon(Icons.map_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Live Delivery Map',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (trackingActive
                            ? AppColors.success
                            : AppColors.textSecondary)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    trackingActive ? 'LIVE GPS' : 'GPS Inactive',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: trackingActive
                          ? AppColors.success
                          : AppColors.muted(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 240,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 13.5,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: DeliveryConstants.mapTileUrl,
                      subdomains: DeliveryConstants.mapSubdomains,
                      userAgentPackageName: 'com.m3shoes.smart_shoe_store',
                    ),
                    if (driverPoint != null && destPoint != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: [driverPoint, destPoint],
                            strokeWidth: 4,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (destPoint != null)
                          Marker(
                            point: destPoint,
                            width: 44,
                            height: 44,
                            child: const Tooltip(
                              message: 'Customer Destination',
                              child: Icon(
                                Icons.location_pin,
                                color: AppColors.primary,
                                size: 42,
                              ),
                            ),
                          ),
                        if (driverPoint != null)
                          Marker(
                            point: driverPoint,
                            width: 44,
                            height: 44,
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2.5),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.delivery_dining_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      DeliveryConstants.mapAttribution,
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (trackingActive && record?.driverLocationUpdatedAt != null)
                  Row(
                    children: [
                      Icon(
                        isStale
                            ? Icons.warning_amber_rounded
                            : Icons.gps_fixed_rounded,
                        size: 16,
                        color: isStale ? AppColors.warning : AppColors.success,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isStale
                              ? 'Driver location may be stale (last updated ${Formatters.dateTime(record!.driverLocationUpdatedAt!)})'
                              : 'Last driver GPS update: ${Formatters.dateTime(record!.driverLocationUpdatedAt!)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isStale
                                ? AppColors.warning
                                : AppColors.muted(context),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    status == 'Delivered'
                        ? 'Delivery completed. Driver GPS tracking has been stopped for privacy.'
                        : 'Live GPS activates automatically when your driver picks up and starts delivering your order.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted(context),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerOtpCard(
    BuildContext context, {
    required String orderId,
    required dynamic otp,
  }) {
    final otpCode = otp?.otp as String?;
    final expiresAt = otp?.expiresAt as DateTime?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delivery Confirmation Code (OTP)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        'Share this 6-digit code with your driver ONLY when you receive your parcel.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (otpCode != null) ...[
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.tint(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    SelectableText(
                      otpCode.split('').join('  '),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                        color: AppColors.primary,
                      ),
                    ),
                    if (expiresAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Valid until ${Formatters.dateTime(expiresAt)} • Single-use',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: otpCode));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Delivery code copied.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy Code'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed:
                          _generatingOtp ? null : () => _generateOtp(orderId),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Regenerate'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              ElevatedButton.icon(
                onPressed: _generatingOtp ? null : () => _generateOtp(orderId),
                icon: _generatingOtp
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.key_rounded),
                label: const Text('Generate 6-Digit Delivery Code'),
              ),
            ],
            if (_otpError != null) ...[
              const SizedBox(height: 8),
              Text(
                _otpError!,
                style: const TextStyle(
                  color: AppColors.trackingError,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDriverCard(
    BuildContext context, {
    required String name,
    required String phone,
    required String vehicle,
    required String plate,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.tint(context),
              child: const Icon(
                Icons.delivery_dining_rounded,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isNotEmpty ? name : 'Assigned Driver',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  if (phone.isNotEmpty)
                    Text(
                      phone,
                      style: TextStyle(
                        color: AppColors.muted(context),
                        fontSize: 13,
                      ),
                    ),
                  if (vehicle.isNotEmpty || plate.isNotEmpty)
                    Text(
                      [vehicle, plate].where((s) => s.isNotEmpty).join(' • '),
                      style: TextStyle(
                        color: AppColors.muted(context),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            if (phone.isNotEmpty)
              FilledButton.icon(
                onPressed: () => _callDriver(phone),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.call_rounded, size: 18),
                label: const Text('Call Driver'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressTimelineCard(
    BuildContext context, {
    required String status,
  }) {
    final steps = DeliveryConstants.progressSteps;
    final normalized = DeliveryConstants.normalizeStatus(status);
    final activeIdx = steps.indexOf(normalized);
    final isTerminalException = status == 'Delivery Failed' ||
        status == 'Returned' ||
        status == 'Cancelled';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Delivery Progress',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 12),
            if (isTerminalException)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.trackingError.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.trackingError,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Current status: $status',
                        style: const TextStyle(
                          color: AppColors.trackingError,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ...List.generate(steps.length, (i) {
              final step = steps[i];
              final done = activeIdx >= i;
              final isCurrent = activeIdx == i;
              final isLast = i == steps.length - 1;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: done
                              ? (step == 'Delivered'
                                  ? AppColors.success
                                  : AppColors.primary)
                              : AppColors.tint(context),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          done ? Icons.check_rounded : Icons.circle_outlined,
                          size: 13,
                          color: done ? Colors.white : AppColors.muted(context),
                        ),
                      ),
                      if (!isLast)
                        Container(
                          width: 2,
                          height: 22,
                          color: done && activeIdx > i
                              ? AppColors.primary
                              : AppColors.outline(context),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      step,
                      style: TextStyle(
                        fontWeight:
                            isCurrent ? FontWeight.w800 : FontWeight.w600,
                        color: done
                            ? AppColors.ink(context)
                            : AppColors.muted(context),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryDetailsCard(
    BuildContext context, {
    required StoreOrder order,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Order & Delivery Summary',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Text(
              'Recipient: ${order.customerName} • ${order.phone}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              order.address,
              style: TextStyle(color: AppColors.muted(context), height: 1.4),
            ),
            if (order.deliveryNotes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Instructions: ${order.deliveryNotes}',
                style: TextStyle(
                  color: AppColors.muted(context),
                  fontSize: 12,
                ),
              ),
            ],
            const Divider(height: 22),
            ...order.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity}x ${item.name} (${item.size}, ${item.color})',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      Formatters.currency(item.lineTotal),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Text(
                  'Payment: ${order.paymentMethod}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                StatusBadge(status: order.paymentStatus),
                const Spacer(),
                Text(
                  Formatters.currency(order.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryAuditCard(
    BuildContext context, {
    required List<StatusHistoryEntry> history,
  }) {
    final reversed = history.reversed.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Delivery History',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            ...reversed.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.newStatus,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          if (entry.notes.isNotEmpty)
                            Text(
                              entry.notes,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted(context),
                              ),
                            ),
                          Text(
                            Formatters.dateTime(entry.updatedAt),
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
          ],
        ),
      ),
    );
  }
}
