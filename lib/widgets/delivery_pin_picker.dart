import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/delivery_constants.dart';
import '../services/location_service.dart';

/// Requires explicit selection or a real GPS fix; the initial viewport is not a pin.
class DeliveryPinPickerDialog extends StatefulWidget {
  final LatLng? initialLocation;

  const DeliveryPinPickerDialog({super.key, this.initialLocation});

  @override
  State<DeliveryPinPickerDialog> createState() => _DeliveryPinPickerDialogState();
}

class _DeliveryPinPickerDialogState extends State<DeliveryPinPickerDialog> {
  LatLng? _selected;
  final _controller = MapController();
  bool _locating = false;
  String? _locationError;

  Future<void> _useGps() async {
    setState(() { _locating = true; _locationError = null; });
    try {
      final point = await LocationService().getCurrentLocation();
      if (!mounted) return;
      setState(() => _selected = point);
      _controller.move(point, 16);
    } catch (e) {
      if (mounted) setState(() => _locationError = e.toString());
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: _selected ?? const LatLng(DeliveryConstants.defaultLat, DeliveryConstants.defaultLng),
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
                          if (_selected != null) Marker(
                            point: _selected!,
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
                      child: InkWell(
                        onTap: () => launchUrl(Uri.parse(DeliveryConstants.mapAttributionUrl)),
                        child: const Text(
                          DeliveryConstants.mapAttribution,
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center,
                children: [TextButton.icon(onPressed: _locating ? null : _useGps,
                  icon: const Icon(Icons.my_location_rounded), label: Text(_locating ? 'Locating…' : 'Use my GPS')),
                  if (_locationError != null) Text(_locationError!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                ],),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected == null ? 'Tap the map or use GPS' : '${_selected!.latitude.toStringAsFixed(5)}, ${_selected!.longitude.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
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
