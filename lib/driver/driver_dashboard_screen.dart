import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/delivery_constants.dart';
import '../core/widgets/empty_state.dart';
import '../models/store_order.dart';
import '../providers/auth_provider.dart';
import '../providers/delivery_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import '../widgets/theme_toggle_button.dart';
import '../services/location_service.dart';
import 'driver_order_detail_screen.dart';

/// Role-protected Delivery Driver Dashboard displaying Online/Offline toggle,
/// foreground GPS status, KPI cards, and assigned deliveries strictly scoped to the signed-in driver.
class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen>
    with WidgetsBindingObserver {
  DeliveryProvider? _driverSession;
  String _tab = 'active';
  bool _togglingOnline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final uid = auth.profile?.id ?? auth.user?.uid;
      if (uid != null && auth.isDriver) {
        _driverSession = context.read<DeliveryProvider>();
        _driverSession!.bindDriverSession(uid);
        _driverSession!.setGpsForeground(true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _driverSession?.setGpsForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _driverSession?.unbindDriverSession(notify: false);
    super.dispose();
  }

  Future<void> _toggleOnline(bool value) async {
    final auth = context.read<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid == null || _togglingOnline) return;
    setState(() => _togglingOnline = true);
    try {
      await context.read<DeliveryProvider>().toggleDriverOnline(uid, value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _togglingOnline = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final delivery = context.watch<DeliveryProvider>();
    final driver = delivery.driverProfile;
    final isOnline = driver?.isOnline ?? false;
    final gpsLive = delivery.isGpsTrackingActive && delivery.gpsErrorMessage == null &&
        !LocationService.isLocationStale(delivery.lastGpsUploadAt);

    final List<StoreOrder> visibleOrders = switch (_tab) {
      'completed' => delivery.driverCompletedOrders,
      'all' => delivery.driverOrders,
      _ => delivery.driverActiveOrders,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Dashboard'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              delivery.unbindDriverSession();
              await auth.logout();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout_rounded, color: AppColors.error),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Driver Online/Offline & GPS Status Header
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.delivery_dining_rounded,
                            color: isOnline
                                ? AppColors.success
                                : AppColors.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driver?.name.isNotEmpty == true
                                    ? driver!.name
                                    : (auth.profile?.name ?? 'Delivery Driver'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                driver != null && driver.vehiclePlate.isNotEmpty
                                    ? '${driver.vehicleType} • ${driver.vehiclePlate}'
                                    : (auth.profile?.phone ?? 'Driver Account'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Switch(
                              value: isOnline,
                              activeThumbColor: AppColors.success,
                              activeTrackColor: Colors.white,
                              onChanged: _togglingOnline ? null : _toggleOnline,
                            ),
                            Text(
                              isOnline ? 'ONLINE' : 'OFFLINE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            gpsLive
                                ? Icons.gps_fixed_rounded
                                : Icons.gps_not_fixed_rounded,
                            color: gpsLive
                                ? Colors.greenAccent
                                : Colors.white70,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              gpsLive
                                  ? 'Live foreground GPS sharing active for ${delivery.driverTrackableOrders.length} delivery(s)'
                                  : (delivery.gpsErrorMessage ??
                                      (delivery.isGpsTrackingActive
                                          ? 'Waiting for a fresh GPS fix…'
                                          : 'Foreground GPS activates only during Picked Up / Out for Delivery trips.')),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isOnline && delivery.driverTrackableOrders.isNotEmpty && !gpsLive)
                      TextButton.icon(
                        onPressed: delivery.retryGpsTracking,
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry GPS'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // KPI Cards
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _kpiCard(
                    context,
                    label: "Today's Deliveries",
                    value: '${delivery.driverTodayDeliveredCount}',
                    icon: Icons.today_rounded,
                    color: AppColors.primary,
                  ),
                  _kpiCard(
                    context,
                    label: 'Assigned Orders',
                    value:
                        '${delivery.driverOrders.where((o) => o.effectiveDeliveryStatus == 'Driver Assigned').length}',
                    icon: Icons.assignment_outlined,
                    color: AppColors.info,
                  ),
                  _kpiCard(
                    context,
                    label: 'Active Deliveries',
                    value: '${delivery.driverActiveOrders.length}',
                    icon: Icons.local_shipping_outlined,
                    color: AppColors.secondary,
                  ),
                  _kpiCard(
                    context,
                    label: 'Completed',
                    value: '${delivery.driverCompletedOrders.length}',
                    icon: Icons.check_circle_outline_rounded,
                    color: AppColors.success,
                  ),
                  _kpiCard(
                    context,
                    label: 'COD Collected',
                    value: Formatters.currency(
                      driver?.totalCodCollected ??
                          delivery.driverCollectedCodTotal,
                    ),
                    icon: Icons.payments_outlined,
                    color: AppColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Filter Chips
              Row(
                children: [
                  _filterChip('Active (${delivery.driverActiveOrders.length})',
                      'active'),
                  const SizedBox(width: 8),
                  _filterChip(
                    'Completed (${delivery.driverCompletedOrders.length})',
                    'completed',
                  ),
                  const SizedBox(width: 8),
                  _filterChip('All (${delivery.driverOrders.length})', 'all'),
                ],
              ),
              const SizedBox(height: 14),

              if (visibleOrders.isEmpty)
                const EmptyState(
                  icon: Icons.delivery_dining_outlined,
                  title: 'No Assigned Deliveries',
                  subtitle:
                      'Orders assigned to you by the store administrator will appear here in real time.',
                )
              else
                ...visibleOrders.map(
                  (order) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _orderCard(context, order),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, String key) {
    final selected = _tab == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : AppColors.ink(context),
          fontWeight: FontWeight.w600,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _tab = key),
    );
  }

  Widget _kpiCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return SizedBox(
      width: 162,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orderCard(BuildContext context, StoreOrder order) {
    final status = order.effectiveDeliveryStatus;
    final codAmount = order.codAmountToCollect;
    final isTrackable = DeliveryConstants.gpsTrackableStatuses.contains(status);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DriverOrderDetailScreen(order: order),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Order #${order.id}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  StatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${order.customerName} • ${order.phone}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      order.address,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (codAmount > 0
                              ? AppColors.warning
                              : AppColors.success)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      codAmount > 0
                          ? 'Collect COD: ${Formatters.currency(codAmount)}'
                          : '${order.paymentMethod} • ${order.paymentStatus}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: codAmount > 0
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                    ),
                  ),
                  if (isTrackable)
                    const Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.gps_fixed_rounded,
                        size: 14,
                        color: AppColors.success,
                      ),
                      label: Text('GPS trip', style: TextStyle(fontSize: 11)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
