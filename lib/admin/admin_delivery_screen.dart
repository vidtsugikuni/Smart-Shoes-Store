import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/delivery_constants.dart';
import '../core/widgets/empty_state.dart';
import '../models/app_user.dart';
import '../models/delivery_record.dart';
import '../models/delivery_zone.dart';
import '../models/driver_profile.dart';
import '../models/store_order.dart';
import '../providers/auth_provider.dart';
import '../providers/delivery_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import '../widgets/delivery_map_panel.dart';

/// Admin Delivery Management screen featuring:
/// - 6 Delivery KPI Cards (Total, Pending, Active, Completed, Failed, Available Drivers)
/// - Deliveries & Dispatch Tab (assign/reassign drivers, reschedule failed, map & audit log)
/// - Drivers Tab (promote/create drivers, vehicle/plate, active orders, completed count, COD settlement)
/// - Delivery Zones Tab (configure Phnom Penh / Nearby / Provinces fees & free shipping threshold).
class AdminDeliveryScreen extends StatefulWidget {
  const AdminDeliveryScreen({super.key});

  @override
  State<AdminDeliveryScreen> createState() => _AdminDeliveryScreenState();
}

class _AdminDeliveryScreenState extends State<AdminDeliveryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _search = '';
  String _statusFilter = 'All';
  bool _showArchived = false;
  final Set<String> _cancellingOrders = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    await Future.wait([
      context.read<OrderProvider>().loadAll(),
      context.read<DeliveryProvider>().loadAdminDeliveryData(),
      context.read<AuthProvider>().loadCustomers(),
    ]);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showAssignDriverDialog(StoreOrder order) async {
    final auth = context.read<AuthProvider>();
    final delivery = context.read<DeliveryProvider>();
    final orders = context.read<OrderProvider>();
    final drivers = delivery.drivers;

    if (drivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No drivers registered yet. Add a driver in the Drivers tab first.',
          ),
        ),
      );
      return;
    }

    if (!order.isCod && order.paymentStatus != 'Paid') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verify ABA/ACLEDA bank payment as Paid before assigning a driver.',
          ),
        ),
      );
      return;
    }

    DriverProfile selected = drivers.firstWhere(
      (d) => d.id == order.driverId,
      orElse: () => drivers.first,
    );
    final noteCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            order.hasDriver
                ? 'Reassign Driver (#${order.id})'
                : 'Assign Driver (#${order.id})',
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Select Driver'),
                  items: drivers
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            '${d.name} (${d.availabilityStatus} • ${d.activeOrderIds.length} active)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setModalState(
                      () => selected = drivers.firstWhere((d) => d.id == id),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Dispatch Note (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(order.hasDriver ? 'Reassign' : 'Assign Driver'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await delivery.assignDriverToOrder(
          orderId: order.id,
          driver: selected,
          adminUid: auth.profile?.id ?? 'admin',
          notes: noteCtrl.text.trim(),
        );
        await orders.loadAll();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Order #${order.id} assigned to ${selected.name}.'),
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

  Future<void> _showDeliveryMapAndHistoryDialog(
    StoreOrder order, DeliveryRecord? record,
  ) async {
    final delivery = context.read<DeliveryProvider>();
    final orderStream = delivery.watchOrder(order.id);
    final deliveryStream = delivery.watchDelivery(order.id);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 700),
          child: StreamBuilder<StoreOrder?>(
            stream: orderStream,
            initialData: order,
            builder: (context, orderSnap) => StreamBuilder<DeliveryRecord?>(
              stream: deliveryStream,
              initialData: record,
              builder: (context, recordSnap) {
                final liveOrder = orderSnap.data ?? order;
                final liveRecord = recordSnap.data;
                final history = liveRecord != null && liveRecord.statusHistory.isNotEmpty
                    ? liveRecord.statusHistory : liveOrder.statusHistory;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Delivery #${order.id}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          ),
                          IconButton(onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close_rounded)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Wrap(
                            spacing: 8, runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusBadge(status: liveOrder.effectiveDeliveryStatus),
                              StatusBadge(status: liveOrder.paymentStatus),
                              Text(Formatters.currency(liveOrder.total)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(liveOrder.address),
                          const SizedBox(height: 5),
                          Text(liveOrder.hasDriver
                              ? 'Driver: ${liveOrder.driverName}' : 'Driver not assigned'),
                          const SizedBox(height: 12),
                          DeliveryMapPanel(
                            order: liveOrder,
                            record: liveRecord,
                            disconnected: orderSnap.hasError || recordSnap.hasError,
                            showDirections: true,
                          ),
                          const SizedBox(height: 16),
                          const Text('Delivery history',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          if (history.isEmpty)
                            const Padding(padding: EdgeInsets.all(12),
                              child: Text('No status history entries recorded yet.')),
                          for (final h in history.reversed)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.history_rounded, color: AppColors.primary),
                              title: Text('${h.previousStatus.isEmpty ? 'Created' : h.previousStatus} → ${h.newStatus}'),
                              subtitle: Text('${h.notes.isNotEmpty ? '${h.notes}\n' : ''}${Formatters.dateTime(h.updatedAt)} (${h.updatedByRole})'),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDriverEditorDialog({DriverProfile? existing}) async {
    final auth = context.read<AuthProvider>();
    final delivery = context.read<DeliveryProvider>();
    final users = auth.customers;

    AppUser? selectedUser;
    if (existing == null && users.isNotEmpty) {
      selectedUser = users.first;
    }

    final uidCtrl = TextEditingController(
      text: existing?.id ?? selectedUser?.id ?? '',
    );
    final nameCtrl = TextEditingController(
      text: existing?.name ?? selectedUser?.name ?? '',
    );
    final emailCtrl = TextEditingController(
      text: existing?.email ?? selectedUser?.email ?? '',
    );
    final phoneCtrl = TextEditingController(
      text: existing?.phone ?? selectedUser?.phone ?? '',
    );
    final plateCtrl = TextEditingController(text: existing?.vehiclePlate ?? '');
    String vehicleType = existing != null &&
            DeliveryConstants.vehicleTypes.contains(existing.vehicleType)
        ? existing.vehicleType
        : DeliveryConstants.vehicleTypes.first;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Assign Driver Role & Profile'
                : 'Edit Driver Profile',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (existing == null && users.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: selectedUser?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Registered Account',
                      ),
                      items: users
                          .map(
                            (u) => DropdownMenuItem(
                              value: u.id,
                              child: Text(
                                '${u.name} (${u.email}) [${u.role}]',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (id) {
                        if (id == null) return;
                        final u = users.firstWhere((x) => x.id == id);
                        setModalState(() {
                          selectedUser = u;
                          uidCtrl.text = u.id;
                          nameCtrl.text = u.name;
                          emailCtrl.text = u.email;
                          phoneCtrl.text = u.phone;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: uidCtrl,
                    readOnly: existing != null,
                    decoration: const InputDecoration(
                      labelText: 'Firebase User UID',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Driver Name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Phone Number'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: vehicleType,
                    decoration:
                        const InputDecoration(labelText: 'Vehicle Type'),
                    items: DeliveryConstants.vehicleTypes
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => vehicleType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: plateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Plate Number (e.g., PP 1AB-2345)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Driver'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      try {
        final profile = DriverProfile(
          id: uidCtrl.text.trim(),
          name: nameCtrl.text.trim(),
          email: emailCtrl.text.trim(),
          phone: phoneCtrl.text.trim(),
          vehicleType: vehicleType,
          vehiclePlate: plateCtrl.text.trim(),
          isOnline: existing?.isOnline ?? false,
          availabilityStatus: existing?.availabilityStatus ?? 'Offline',
          activeOrderIds: existing?.activeOrderIds ?? const [],
          completedDeliveries: existing?.completedDeliveries ?? 0,
          totalCodCollected: existing?.totalCodCollected ?? 0.0,
          unsettledCodAmount: existing?.unsettledCodAmount ?? 0.0,
        );
        await delivery.saveDriverProfile(profile, promoteUserRole: true);
        auth.updateCustomerRoleLocally(profile.id, 'driver');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Driver "${profile.name}" saved.')),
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

  Future<void> _showZoneEditorDialog({DeliveryZone? existing}) async {
    final delivery = context.read<DeliveryProvider>();
    final idCtrl = TextEditingController(text: existing?.id ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final feeCtrl = TextEditingController(
      text: existing != null ? existing.fee.toStringAsFixed(2) : '2.00',
    );
    final freeCtrl = TextEditingController(
      text: existing != null
          ? existing.freeShippingThreshold.toStringAsFixed(2)
          : '80.00',
    );
    bool active = existing?.active ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(existing == null ? 'Add Delivery Zone' : 'Edit Zone Fee'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Zone Name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: feeCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Delivery Fee (USD)',
                      prefixText: '\$',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: freeCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Free Delivery Order Threshold (USD)',
                      prefixText: '\$',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Zone Active'),
                    value: active,
                    onChanged: (v) => setModalState(() => active = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Zone'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final zone = DeliveryZone(
        id: idCtrl.text.trim(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        fee: double.tryParse(feeCtrl.text.trim()) ?? 1.50,
        freeShippingThreshold: double.tryParse(freeCtrl.text.trim()) ?? 80.0,
        active: active,
      );
      await delivery.saveZone(zone);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delivery zone "${zone.name}" saved.')),
        );
      }
    }
  }

  Future<void> _setArchived(StoreOrder order, bool archived) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(archived ? 'Archive delivery' : 'Restore delivery'),
        content: Text(archived
            ? 'Remove order #${order.id} from the active delivery list? Its order, payment and tracking history will be preserved.'
            : 'Return order #${order.id} to the delivery list?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text(archived ? 'Archive' : 'Restore')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<OrderProvider>().setDeliveryArchived(order.id, archived,
          adminUid: context.read<AuthProvider>().profile?.id ?? 'admin');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(archived ? 'Delivery archived.' : 'Delivery restored.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update delivery: $e')),
        );
      }
    }
  }

  Future<void> _cancelDelivery(StoreOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel order and delivery?'),
        content: Text('Cancel order #${order.id} and restore its stock? '
            'Payment history is preserved. Any refund must be handled separately.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep order')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_cancellingOrders.add(order.id)) return;
    setState(() {});
    try {
      final cancelled = await context.read<OrderProvider>().cancelOrder(order.id, byAdmin: true);
      if (mounted && cancelled != null) {
        context.read<ProductProvider>().incrementLocalStock(cancelled.items);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order cancelled. You can now archive it once payments are settled.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not cancel order: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _cancellingOrders.remove(order.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final allOrders = context.watch<OrderProvider>().orders;
    final orders = allOrders.where((o) => !o.isDeliveryArchived).toList();
    final delivery = context.watch<DeliveryProvider>();

    final recordById = {
      for (final r in delivery.allDeliveries) r.orderId: r,
    };

    final totalCount = orders.length;
    final pendingCount =
        orders.where((o) => o.effectiveDeliveryStatus == 'Pending').length;
    final activeCount = orders
        .where(
          (o) => DeliveryConstants.activeDeliveryStatuses
              .contains(o.effectiveDeliveryStatus),
        )
        .length;
    final completedCount =
        orders.where((o) => o.effectiveDeliveryStatus == 'Delivered').length;
    final failedCount = orders
        .where(
          (o) =>
              o.effectiveDeliveryStatus == 'Delivery Failed' ||
              o.effectiveDeliveryStatus == 'Returned',
        )
        .length;
    final availableDrivers =
        delivery.drivers.where((d) => d.isAvailable).length;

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
                        'Delivery Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink(context),
                        ),
                      ),
                      Text(
                        'Dispatch drivers, track live routes, settle COD cash, and configure Cambodia delivery zones.',
                        style: TextStyle(color: AppColors.muted(context)),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 6 KPI Cards
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _statCard('Total Deliveries', '$totalCount',
                    Icons.local_shipping_outlined, AppColors.primary),
                _statCard('Pending', '$pendingCount', Icons.hourglass_top,
                    AppColors.warning),
                _statCard('Active', '$activeCount', Icons.route_rounded,
                    AppColors.info),
                _statCard('Completed', '$completedCount',
                    Icons.check_circle_outline, AppColors.success),
                _statCard('Failed / Returned', '$failedCount',
                    Icons.error_outline, AppColors.trackingError),
                _statCard('Available Drivers', '$availableDrivers',
                    Icons.delivery_dining_rounded, AppColors.secondary),
              ],
            ),
            const SizedBox(height: 16),

            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Deliveries & Dispatch'),
                Tab(text: 'Drivers'),
                Tab(text: 'Delivery Zones'),
              ],
            ),
            const SizedBox(height: 12),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDeliveriesTab(allOrders, recordById),
                  _buildDriversTab(delivery),
                  _buildZonesTab(delivery),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return SizedBox(
      width: 164,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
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
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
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

  Widget _buildDeliveriesTab(
    List<StoreOrder> orders,
    Map<String, DeliveryRecord> recordById,
  ) {
    final auth = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    final deliveryProvider = context.read<DeliveryProvider>();
    final statuses = ['All', ...DeliveryConstants.allStatuses];

    final archivedCount = orders.where((o) => o.isDeliveryArchived).length;
    final filtered = orders.where((o) {
      if (o.isDeliveryArchived != _showArchived) return false;
      final s = o.effectiveDeliveryStatus;
      final matchStatus = _statusFilter == 'All' || s == _statusFilter;
      final q = _search.trim().toLowerCase();
      final matchSearch = q.isEmpty ||
          o.id.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.phone.toLowerCase().contains(q) ||
          o.driverName.toLowerCase().contains(q);
      return matchStatus && matchSearch;
    }).toList();

    return Column(
      children: [
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: const InputDecoration(
            hintText: 'Search by Order ID, customer, phone, or driver...',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: Text('Archived deliveries ($archivedCount)'),
            selected: _showArchived,
            avatar: const Icon(Icons.archive_outlined, size: 16),
            onSelected: (value) => setState(() {
              _showArchived = value;
              _statusFilter = 'All';
            }),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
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
                    fontSize: 12,
                    color: selected ? Colors.white : AppColors.ink(context),
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => setState(() => _statusFilter = s),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.local_shipping_outlined,
                  title: 'No Matching Deliveries',
                  subtitle: 'Orders and delivery dispatches will appear here.',
                )
              : ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final o = filtered[i];
                    final rec = recordById[o.id];
                    final status = o.effectiveDeliveryStatus;
                    final archiveBusy = orderProvider.isArchivingDelivery(o.id);
                    final canArchive = o.canArchiveDelivery &&
                        rec?.trackingActive != true &&
                        !((rec?.codCollectedAmount ?? 0) > 0 && rec?.codSettled != true);
                    final canCancel = !o.isDeliveryArchived &&
                        DeliveryConstants.canTransition(
                            fromStatus: o.status, toStatus: 'Cancelled', role: 'admin');
                    final nextAdminStep = switch (status) {
                      'Pending' => 'Confirmed',
                      'Confirmed' => 'Preparing',
                      'Preparing' => 'Ready for Pickup',
                      _ => null,
                    };

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Order #${o.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                StatusBadge(status: status),
                                StatusBadge(status: o.paymentStatus),
                                Text(
                                  Formatters.currency(o.total),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${o.customerName} • ${o.phone} — ${o.address}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.muted(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              o.hasDriver
                                  ? 'Driver: ${o.driverName} (${o.driverPhone})'
                                  : 'Driver: Unassigned',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: o.hasDriver
                                    ? AppColors.primary
                                    : AppColors.warning,
                              ),
                            ),
                            if ((rec?.failureReason ?? o.failureReason)
                                    ?.isNotEmpty ==
                                true)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Failure Reason: ${rec?.failureReason ?? o.failureReason}',
                                  style: const TextStyle(
                                    color: AppColors.trackingError,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            if ((rec?.problemReport ?? o.problemReport)
                                    ?.isNotEmpty ==
                                true)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Customer Report: ${rec?.problemReport ?? o.problemReport}',
                                  style: const TextStyle(
                                    color: AppColors.trackingError,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (nextAdminStep != null)
                                  FilledButton.tonal(
                                    onPressed: () async {
                                      await orderProvider.updateStatus(
                                        o.id,
                                        nextAdminStep,
                                        updatedBy: auth.profile?.id ?? 'admin',
                                        notes:
                                            'Updated to $nextAdminStep by admin',
                                      );
                                    },
                                    child: Text('Mark $nextAdminStep'),
                                  ),
                                if (status != 'Delivered' &&
                                    status != 'Cancelled' &&
                                    status != 'Returned')
                                  ElevatedButton.icon(
                                    onPressed: () => _showAssignDriverDialog(o),
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(140, 38),
                                    ),
                                    icon: const Icon(
                                      Icons.delivery_dining_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      o.hasDriver
                                          ? 'Reassign Driver'
                                          : 'Assign Driver',
                                    ),
                                  ),
                                if (status == 'Delivery Failed')
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await deliveryProvider
                                          .rescheduleFailedDelivery(
                                        orderId: o.id,
                                        adminUid: auth.profile?.id ?? 'admin',
                                      );
                                      await orderProvider.loadAll();
                                    },
                                    icon: const Icon(Icons.replay_rounded,
                                        size: 16),
                                    label: const Text('Reschedule'),
                                  ),
                                if (canCancel)
                                  OutlinedButton.icon(
                                    onPressed: _cancellingOrders.contains(o.id) ? null : () => _cancelDelivery(o),
                                    icon: const Icon(Icons.cancel_outlined, size: 16),
                                    label: const Text('Cancel order'),
                                  ),
                                if (o.isDeliveryArchived)
                                  OutlinedButton.icon(
                                    onPressed: archiveBusy ? null : () => _setArchived(o, false),
                                    icon: const Icon(Icons.unarchive_outlined, size: 16),
                                    label: const Text('Restore delivery'),
                                  )
                                else if (o.isTerminalDelivery)
                                  OutlinedButton.icon(
                                    onPressed: archiveBusy || !canArchive
                                        ? null : () => _setArchived(o, true),
                                    icon: const Icon(Icons.archive_outlined, size: 16),
                                    label: Text(archiveBusy ? 'Archiving…'
                                        : canArchive ? 'Archive delivery' : 'Settle payment before archiving'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _showDeliveryMapAndHistoryDialog(o, rec),
                                  icon:
                                      const Icon(Icons.map_outlined, size: 16),
                                  label: const Text('Map & History'),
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
    );
  }

  Widget _buildDriversTab(DeliveryProvider delivery) {
    final auth = context.read<AuthProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: () => _showDriverEditorDialog(),
            style: ElevatedButton.styleFrom(minimumSize: const Size(180, 44)),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Add / Promote Driver'),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: delivery.drivers.isEmpty
              ? const EmptyState(
                  icon: Icons.delivery_dining_outlined,
                  title: 'No Drivers Configured',
                  subtitle:
                      'Assign the driver role to an authorized user account to begin dispatching real deliveries.',
                )
              : ListView.separated(
                  itemCount: delivery.drivers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final d = delivery.drivers[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.tint(context),
                                  child: const Icon(
                                    Icons.delivery_dining_rounded,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        d.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        '${d.phone} • ${d.vehicleType} ${d.vehiclePlate}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.muted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge(status: d.availabilityStatus),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                Text(
                                    'Active Orders: ${d.activeOrderIds.length}'),
                                Text('Completed: ${d.completedDeliveries}'),
                                Text(
                                  'Total COD: ${Formatters.currency(d.totalCodCollected)}',
                                ),
                                Text(
                                  'Unsettled COD: ${Formatters.currency(d.unsettledCodAmount)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: d.unsettledCodAmount > 0
                                        ? AppColors.warning
                                        : AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _showDriverEditorDialog(existing: d),
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Edit'),
                                ),
                                if (d.unsettledCodAmount > 0)
                                  FilledButton.tonalIcon(
                                    onPressed: () async {
                                      await delivery.settleDriverCod(d.id);
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Settled COD cash for ${d.name}.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.payments_outlined,
                                        size: 16),
                                    label: const Text('Settle COD'),
                                  ),
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      await delivery.demoteDriver(d.id);
                                      auth.updateCustomerRoleLocally(
                                        d.id,
                                        'customer',
                                      );
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Removed driver role from ${d.name}.',
                                            ),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(content: Text(e.toString())),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                    size: 16,
                                    color: AppColors.trackingError,
                                  ),
                                  label: const Text(
                                    'Remove Driver Role',
                                    style: TextStyle(
                                      color: AppColors.trackingError,
                                    ),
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
      ],
    );
  }

  Widget _buildZonesTab(DeliveryProvider delivery) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: () => _showZoneEditorDialog(),
            style: ElevatedButton.styleFrom(minimumSize: const Size(160, 44)),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Zone'),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: delivery.zones.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final z = delivery.zones[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.tint(context),
                    child: const Icon(Icons.map_outlined,
                        color: AppColors.primary),
                  ),
                  title: Text(
                    '${z.name} — ${Formatters.currency(z.fee)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${z.description}\nFree shipping at ${Formatters.currency(z.freeShippingThreshold)}+',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _showZoneEditorDialog(existing: z),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
