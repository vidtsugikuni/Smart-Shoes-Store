import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/delivery_constants.dart';
import '../models/delivery_record.dart';
import '../models/store_order.dart';
import '../services/location_service.dart';
import '../utils/formatters.dart';

/// A usable coordinate pair; never turn a missing address into a map marker.
LatLng? deliveryPoint(double? latitude, double? longitude) {
  if (latitude == null || longitude == null ||
      !latitude.isFinite || !longitude.isFinite ||
      latitude.abs() > 90 || longitude.abs() > 180) return null;
  return LatLng(latitude, longitude);
}

/// The order is authoritative. Never display another driver's fix or a fix
/// belonging to an ended delivery, even during a Firestore snapshot transition.
class DeliveryMapData {
  final LatLng? destination;
  final LatLng? driver;
  final DateTime? updatedAt;
  final bool trackingExpected;
  final bool stale;
  final bool disconnected;

  const DeliveryMapData({
    required this.destination, required this.driver, required this.updatedAt,
    required this.trackingExpected, required this.stale,
    required this.disconnected,
  });

  factory DeliveryMapData.fromOrder(StoreOrder order, DeliveryRecord? record,
      {DateTime? now, bool disconnected = false}) {
    final matching = record != null && record.orderId == order.id &&
        record.customerId == order.userId;
    final destination = matching && record != null
        ? deliveryPoint(record.deliveryLatitude, record.deliveryLongitude) ??
            deliveryPoint(order.deliveryLatitude, order.deliveryLongitude)
        : deliveryPoint(order.deliveryLatitude, order.deliveryLongitude);
    final expected = order.hasDriver &&
        DeliveryConstants.gpsTrackableStatuses.contains(order.effectiveDeliveryStatus);
    final allowed = matching && record != null && expected && record.driverId == order.driverId &&
        record.trackingActive &&
        DeliveryConstants.gpsTrackableStatuses.contains(
            DeliveryConstants.normalizeStatus(record.deliveryStatus));
    final point = allowed
        ? deliveryPoint(record?.driverLatitude, record?.driverLongitude)
        : null;
    final timestamp = point == null ? null : record?.driverLocationUpdatedAt;
    final stale = point != null &&
        (disconnected || LocationService.isLocationStale(timestamp, now: now));
    return DeliveryMapData(destination: destination, driver: point,
        updatedAt: timestamp, trackingExpected: expected, stale: stale,
        disconnected: disconnected);
  }

  String get statusLabel {
    if (disconnected) return 'Connection interrupted';
    if (driver != null) return stale ? 'Last known GPS' : 'Live GPS';
    return trackingExpected ? 'Waiting for driver GPS' : 'GPS inactive';
  }
}

Uri deliveryDirectionsUri(StoreOrder order, LatLng? destination) {
  final target = destination == null
      ? order.address.trim()
      : '${destination.latitude},${destination.longitude}';
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1', 'destination': target, 'travelmode': 'driving',
  });
}

/// Reusable map for admin, customers and drivers. Actual pins only. Real road
/// directions are opened on demand in Maps, not invented by a straight line.
class DeliveryMapPanel extends StatefulWidget {
  final StoreOrder order;
  final DeliveryRecord? record;
  final bool disconnected;
  final bool showDirections;

  const DeliveryMapPanel({super.key, required this.order, this.record,
    this.disconnected = false, this.showDirections = false});

  @override
  State<DeliveryMapPanel> createState() => _DeliveryMapPanelState();
}

class _DeliveryMapPanelState extends State<DeliveryMapPanel> {
  final _controller = MapController();
  Timer? _clock;
  bool _follow = true;
  bool _ready = false;

  DeliveryMapData get _data => DeliveryMapData.fromOrder(
      widget.order, widget.record, disconnected: widget.disconnected);

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant DeliveryMapPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = DeliveryMapData.fromOrder(oldWidget.order, oldWidget.record);
    final next = _data;
    if (_follow && (previous.driver != next.driver ||
        previous.destination != next.destination)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _follow && _ready) _recenter();
      });
    }
  }

  void _recenter() {
    final data = _data;
    final points = [if (data.destination != null) data.destination!,
      if (data.driver != null && data.driver != data.destination) data.driver!];
    if (points.isEmpty || !_ready) return;
    if (points.length == 1) {
      _controller.move(points.first, 14);
    } else {
      _controller.fitCamera(CameraFit.coordinates(
          coordinates: points, padding: const EdgeInsets.all(46), maxZoom: 15));
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _directions() async {
    final uri = deliveryDirectionsUri(widget.order, _data.destination);
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open road directions.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final destination = data.destination;
    final driver = data.driver;
    final points = [if (destination != null) destination,
      if (driver != null && driver != destination) driver];
    final color = data.stale || data.disconnected
        ? AppColors.warning
        : driver != null ? AppColors.success : AppColors.muted(context);
    if (points.isEmpty) _ready = false;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8, runSpacing: 6,
              children: [
                const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.map_outlined, color: AppColors.primary),
                  SizedBox(width: 7),
                  Text('Live Delivery Map', style: TextStyle(fontWeight: FontWeight.w800)),
                ]),
                Text(data.statusLabel, style: TextStyle(color: color,
                    fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (points.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              color: AppColors.tint(context),
              child: Column(children: [
                Icon(Icons.location_off_outlined, size: 36, color: AppColors.muted(context)),
                const SizedBox(height: 8),
                const Text('No verified map location yet.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text('The delivery address is still available below or in the order details.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted(context), fontSize: 12)),
              ]),
            )
          else
            SizedBox(
              height: 220,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: points.first,
                      initialZoom: 14,
                      initialCameraFit: points.length > 1
                          ? CameraFit.coordinates(coordinates: points,
                              padding: const EdgeInsets.all(46), maxZoom: 15)
                          : null,
                      onMapReady: () => _ready = true,
                      onPositionChanged: (_, hasGesture) {
                        if (hasGesture) _follow = false;
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: DeliveryConstants.mapTileUrl,
                        subdomains: DeliveryConstants.mapSubdomains,
                        userAgentPackageName: 'com.m3shoes.smart_shoe_store',
                      ),
                      MarkerLayer(markers: [
                        if (destination != null)
                          Marker(point: destination, width: 44, height: 44,
                            child: const Tooltip(message: 'Delivery destination',
                              child: Icon(Icons.location_pin,
                                  size: 42, color: AppColors.primary))),
                        if (driver != null)
                          Marker(point: driver, width: 44, height: 44,
                            child: Tooltip(
                              message: data.stale ? 'Driver last known position' : 'Driver GPS',
                              child: Container(
                                decoration: BoxDecoration(
                                  color: data.stale ? AppColors.warning : AppColors.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(Icons.delivery_dining_rounded, color: Colors.white),
                              ),
                            )),
                      ]),
                    ],
                  ),
                  Positioned(
                    right: 8, top: 8,
                    child: Material(
                      color: AppColors.card(context), borderRadius: BorderRadius.circular(12),
                      child: IconButton(
                        tooltip: 'Fit delivery locations',
                        icon: const Icon(Icons.my_location_rounded),
                        onPressed: () { _follow = true; _recenter(); },
                      ),
                    ),
                  ),
                  Positioned(
                    right: 5, bottom: 5,
                    child: Material(
                      color: Colors.black87,
                      child: InkWell(
                        onTap: () => launchUrl(Uri.parse(DeliveryConstants.mapAttributionUrl)),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Text(DeliveryConstants.mapAttribution,
                            style: TextStyle(fontSize: 10, color: Colors.white)),
                        ),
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
                if (widget.order.effectiveDeliveryStatus == 'Delivered')
                  const Text('Delivery completed. Driver GPS tracking has been stopped for privacy.')
                else if (data.updatedAt != null)
                  Text('${data.stale ? 'Last known fix' : 'Last GPS update'}: ${Formatters.dateTime(data.updatedAt!)}',
                    style: TextStyle(fontSize: 12, color: color))
                else
                  Text(data.trackingExpected
                      ? 'Waiting for the driver’s phone to send a location.'
                      : 'GPS sharing starts when the assigned driver picks up the order.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
                if (driver != null && destination != null && !data.stale)
                  Padding(padding: const EdgeInsets.only(top: 5),
                    child: Text('${LocationService.formatDistance(LocationService.distanceKm(driver, destination))} straight-line distance',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                if (destination == null)
                  const Padding(padding: EdgeInsets.only(top: 5),
                    child: Text('Customer map pin not provided.', style: TextStyle(fontSize: 12))),
                if (widget.showDirections && (destination != null || widget.order.address.trim().isNotEmpty))
                  Padding(padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      onPressed: _directions,
                      icon: const Icon(Icons.navigation_outlined, size: 17),
                      label: Text(destination == null ? 'Find written address in Maps' : 'Open road directions'),
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
