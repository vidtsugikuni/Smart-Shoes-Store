import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/delivery_constants.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/delivery_address.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';
import '../../services/location_service.dart';
import '../../utils/validators.dart';

/// Customer Delivery Address Management Screen supporting Cambodian address hierarchy,
/// Khmer Unicode text, GPS auto-locate, manual fallback, and interactive `flutter_map` pin selection.
class AddressesScreen extends StatefulWidget {
  final bool selectMode;

  const AddressesScreen({super.key, this.selectMode = false});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid != null) {
      await context.read<DeliveryProvider>().loadAddresses(uid);
    }
  }

  Future<void> _openEditor({DeliveryAddress? existing}) async {
    final auth = context.read<AuthProvider>();
    final delivery = context.read<DeliveryProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please login to manage delivery addresses.')),
      );
      return;
    }

    final saved = await showModalBottomSheet<DeliveryAddress>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddressEditorSheet(
        userId: uid,
        existing: existing,
        defaultName: auth.profile?.name ?? '',
        defaultPhone: auth.profile?.phone ?? '',
        deliveryProvider: delivery,
      ),
    );

    if (saved != null && mounted && widget.selectMode) {
      Navigator.of(context).pop(saved);
    }
  }

  Future<void> _deleteAddress(DeliveryAddress address) async {
    final auth = context.read<AuthProvider>();
    final uid = auth.profile?.id ?? auth.user?.uid;
    if (uid == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Address'),
        content: Text('Remove saved address "${address.formattedAddress}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context.read<DeliveryProvider>().deleteAddress(uid, address.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Delivery address removed.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryProvider>();
    final addresses = delivery.addresses;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.selectMode ? 'Select Delivery Address' : 'Delivery Addresses',
        ),
        actions: [
          IconButton(
            onPressed: () => _openEditor(),
            tooltip: 'Add Address',
            icon: const Icon(Icons.add_location_alt_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Address'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: addresses.isEmpty
              ? EmptyState(
                  icon: Icons.location_on_outlined,
                  title: 'No Saved Addresses',
                  subtitle:
                      'Add your Phnom Penh or provincial Cambodia address with optional map pin for faster checkout.',
                  actionLabel: 'Add Delivery Address',
                  onAction: () => _openEditor(),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: addresses.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final addr = addresses[index];
                    final zone = delivery.zoneById(addr.zoneId);
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: widget.selectMode
                            ? () => Navigator.of(context).pop(addr)
                            : () => _openEditor(existing: addr),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_rounded,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${addr.fullName} • ${addr.phone}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (addr.isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'Default',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                addr.formattedAddress,
                                style: TextStyle(
                                  color: AppColors.ink(context),
                                  height: 1.4,
                                ),
                              ),
                              if (addr.instructions.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Note: ${addr.instructions}',
                                  style: TextStyle(
                                    color: AppColors.muted(context),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: const Icon(
                                      Icons.local_shipping_outlined,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    label: Text(
                                      '${zone.name} • \$${zone.fee.toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  if (addr.hasCoordinates)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: const Icon(
                                        Icons.gps_fixed_rounded,
                                        size: 14,
                                        color: AppColors.success,
                                      ),
                                      label: Text(
                                        '${addr.latitude!.toStringAsFixed(4)}, ${addr.longitude!.toStringAsFixed(4)}',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (widget.selectMode)
                                    FilledButton.tonalIcon(
                                      onPressed: () =>
                                          Navigator.of(context).pop(addr),
                                      icon: const Icon(Icons.check_rounded,
                                          size: 16),
                                      label: const Text('Deliver Here'),
                                    ),
                                  const Spacer(),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _openEditor(existing: addr),
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 16),
                                    label: const Text('Edit'),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _deleteAddress(addr),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: AppColors.error,
                                    ),
                                    label: const Text(
                                      'Delete',
                                      style: TextStyle(color: AppColors.error),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _AddressEditorSheet extends StatefulWidget {
  final String userId;
  final DeliveryAddress? existing;
  final String defaultName;
  final String defaultPhone;
  final DeliveryProvider deliveryProvider;

  const _AddressEditorSheet({
    required this.userId,
    this.existing,
    required this.defaultName,
    required this.defaultPhone,
    required this.deliveryProvider,
  });

  @override
  State<_AddressEditorSheet> createState() => _AddressEditorSheetState();
}

class _AddressEditorSheetState extends State<_AddressEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _locationService = LocationService();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _communeCtrl;
  late final TextEditingController _villageCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _houseCtrl;
  late final TextEditingController _instructionsCtrl;

  late String _province;
  double? _latitude;
  double? _longitude;
  bool _isDefault = false;
  bool _locating = false;
  bool _saving = false;
  String? _gpsNote;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? widget.defaultName);
    _phoneCtrl = TextEditingController(text: e?.phone ?? widget.defaultPhone);
    _districtCtrl = TextEditingController(text: e?.district ?? '');
    _communeCtrl = TextEditingController(text: e?.commune ?? '');
    _villageCtrl = TextEditingController(text: e?.village ?? '');
    _streetCtrl = TextEditingController(text: e?.streetNumber ?? '');
    _houseCtrl = TextEditingController(text: e?.houseNumber ?? '');
    _instructionsCtrl = TextEditingController(text: e?.instructions ?? '');
    _province =
        e != null && DeliveryConstants.cambodiaProvinces.contains(e.province)
            ? e.province
            : DeliveryConstants.cambodiaProvinces.first;
    _latitude = e?.latitude;
    _longitude = e?.longitude;
    _isDefault = e?.isDefault ?? widget.deliveryProvider.addresses.isEmpty;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _districtCtrl.dispose();
    _communeCtrl.dispose();
    _villageCtrl.dispose();
    _streetCtrl.dispose();
    _houseCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _useCurrentGps() async {
    setState(() {
      _locating = true;
      _gpsNote = null;
    });
    try {
      final pos = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
        _gpsNote = 'GPS pin captured successfully.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _gpsNote = e.toString());
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openMapPicker() async {
    final initial = LatLng(
      _latitude ?? DeliveryConstants.defaultLat,
      _longitude ?? DeliveryConstants.defaultLng,
    );
    final picked = await showDialog<LatLng>(
      context: context,
      builder: (_) => _MapPinPickerDialog(initialLocation: initial),
    );
    if (picked != null && mounted) {
      setState(() {
        _latitude = picked.latitude;
        _longitude = picked.longitude;
        _gpsNote = 'Map pin selected.';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final address = DeliveryAddress(
        id: widget.existing?.id ?? '',
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        province: _province,
        district: _districtCtrl.text.trim(),
        commune: _communeCtrl.text.trim(),
        village: _villageCtrl.text.trim(),
        streetNumber: _streetCtrl.text.trim(),
        houseNumber: _houseCtrl.text.trim(),
        instructions: _instructionsCtrl.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
        isDefault: _isDefault,
      );
      final saved =
          await widget.deliveryProvider.saveAddress(widget.userId, address);
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_city_rounded,
                      color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'New Delivery Address'
                          : 'Edit Delivery Address',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                validator: (v) =>
                    Validators.requiredField(v, label: 'Full Name'),
                decoration: const InputDecoration(
                  labelText: 'Full Name (ឈ្មោះពេញ)',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                validator: Validators.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number (លេខទូរស័ព្ទ)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _province,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Province / City (ខេត្ត / រាជធានី)',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                items: DeliveryConstants.cambodiaProvinces
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(p, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _province = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _districtCtrl,
                      validator: (v) => Validators.requiredField(
                        v,
                        label: 'District / Khan',
                      ),
                      decoration: const InputDecoration(
                        labelText: 'District / Khan (ខណ្ឌ/ស្រុក)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _communeCtrl,
                      validator: (v) => Validators.requiredField(
                        v,
                        label: 'Commune / Sangkat',
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Commune / Sangkat (សង្កាត់/ឃុំ)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _villageCtrl,
                decoration: const InputDecoration(
                  labelText: 'Village (ភូមិ - Optional)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _streetCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Street No. (ផ្លូវ)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _houseCtrl,
                      decoration: const InputDecoration(
                        labelText: 'House No. (ផ្ទះលេខ)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _instructionsCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText:
                      'Delivery Instructions (e.g., call before arrival)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tint(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.pin_drop_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Map Location Pin (Optional — helps driver navigate)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _locating ? null : _useCurrentGps,
                          icon: _locating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded, size: 16),
                          label: const Text('Use Current GPS'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _openMapPicker,
                          icon: const Icon(Icons.map_rounded, size: 16),
                          label: const Text('Pick on Map'),
                        ),
                      ],
                    ),
                    if (_latitude != null && _longitude != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Pinned: ${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                    if (_gpsNote != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _gpsNote!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Save as default delivery address'),
                value: _isDefault,
                onChanged: (v) => setState(() => _isDefault = v),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Save Address'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapPinPickerDialog extends StatefulWidget {
  final LatLng initialLocation;

  const _MapPinPickerDialog({required this.initialLocation});

  @override
  State<_MapPinPickerDialog> createState() => _MapPinPickerDialogState();
}

class _MapPinPickerDialogState extends State<_MapPinPickerDialog> {
  late LatLng _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocation;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Tap Map to Pin Delivery Location',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: _selected,
                      initialZoom: 14,
                      onTap: (_, point) => setState(() => _selected = point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: DeliveryConstants.mapTileUrl,
                        subdomains: DeliveryConstants.mapSubdomains,
                        userAgentPackageName: 'com.m3shoes.smart_shoe_store',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selected,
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
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context, _selected),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(140, 42),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Confirm Pin'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
