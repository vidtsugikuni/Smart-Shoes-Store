import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/delivery_constants.dart';
import '../core/errors/app_exception.dart';
import '../models/delivery_address.dart';
import '../models/delivery_record.dart';
import '../models/delivery_zone.dart';
import '../models/driver_profile.dart';
import '../models/store_order.dart';
import '../services/delivery_service.dart';
import '../services/location_service.dart';

/// Central state manager for Customer Addresses, Configurable Delivery Zones,
/// Admin Dispatch & Driver Fleet, Live Foreground GPS Tracking, and OTP Delivery Verification.
class DeliveryProvider extends ChangeNotifier {
  final DeliveryService? _service;
  final LocationService _locationService;

  List<DeliveryAddress> addresses = [];
  List<DeliveryZone> zones = List<DeliveryZone>.from(DeliveryZone.defaults);
  List<DriverProfile> drivers = [];
  List<DeliveryRecord> allDeliveries = [];

  // Active Driver Session State
  DriverProfile? driverProfile;
  List<StoreOrder> driverOrders = [];
  StreamSubscription<DriverProfile?>? _driverProfileSub;
  StreamSubscription<List<StoreOrder>>? _driverOrdersSub;
  StreamSubscription<Position>? _gpsSub;
  String? _boundDriverId;

  bool isGpsTrackingActive = false;
  DateTime? lastGpsUploadAt;
  String? gpsErrorMessage;

  // Customer-only in-memory OTP cache (never written to driver-accessible Firestore docs)
  final Map<String, DeliveryOtpResult> _customerOtps = {};

  bool loading = false;
  String? errorMessage;

  DeliveryProvider({
    DeliveryService? deliveryService,
    LocationService? locationService,
    bool enableFirebase = true,
  })  : _service = enableFirebase
            ? (deliveryService ?? DeliveryService())
            : deliveryService,
        _locationService = locationService ?? LocationService();

  DeliveryAddress? get defaultAddress {
    if (addresses.isEmpty) return null;
    final defaults = addresses.where((a) => a.isDefault).toList();
    return defaults.isNotEmpty ? defaults.first : addresses.first;
  }

  DeliveryZone zoneById(String zoneId) {
    final active = zones.where((z) => z.id == zoneId).toList();
    if (active.isNotEmpty) return active.first;
    final fallback =
        DeliveryZone.defaults.where((z) => z.id == zoneId).toList();
    return fallback.isNotEmpty ? fallback.first : DeliveryZone.defaults.first;
  }

  DeliveryOtpResult? otpForOrder(String orderId) {
    final otp = _customerOtps[orderId];
    if (otp == null || otp.isExpired) return null;
    return otp;
  }

  // ---------------------------------------------------------------------------
  // Customer Addresses
  // ---------------------------------------------------------------------------

  Future<void> loadAddresses(String userId) async {
    if (_service == null) return;
    try {
      addresses = await _service.fetchAddresses(userId);
      notifyListeners();
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
      notifyListeners();
    }
  }

  Future<DeliveryAddress> saveAddress(
    String userId,
    DeliveryAddress address,
  ) async {
    if (_service != null) {
      final saved = await _service.saveAddress(userId, address);
      await loadAddresses(userId);
      return saved;
    }
    final assigned = address.id.isEmpty
        ? address.copyWith(
            id: 'addr_${DateTime.now().millisecondsSinceEpoch}',
            updatedAt: DateTime.now(),
          )
        : address.copyWith(updatedAt: DateTime.now());
    if (assigned.isDefault) {
      addresses = addresses.map((a) => a.copyWith(isDefault: false)).toList();
    }
    final idx = addresses.indexWhere((a) => a.id == assigned.id);
    if (idx != -1) {
      addresses[idx] = assigned;
    } else {
      addresses = [assigned, ...addresses];
    }
    notifyListeners();
    return assigned;
  }

  Future<void> deleteAddress(String userId, String addressId) async {
    if (_service != null) {
      await _service.deleteAddress(userId, addressId);
    }
    addresses.removeWhere((a) => a.id == addressId);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Delivery Zones
  // ---------------------------------------------------------------------------

  Future<void> loadZones({bool seedIfEmpty = false}) async {
    if (_service == null) return;
    try {
      if (seedIfEmpty) {
        await _service.seedDefaultZonesIfEmpty();
      }
      zones = await _service.fetchDeliveryZones();
      notifyListeners();
    } catch (_) {
      // Preserve default pricing zones when offline.
    }
  }

  Future<void> saveZone(DeliveryZone zone) async {
    if (_service != null) {
      await _service.saveDeliveryZone(zone);
    }
    final idx = zones.indexWhere((z) => z.id == zone.id);
    if (idx != -1) {
      zones[idx] = zone;
    } else {
      zones = [...zones, zone];
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Admin Fleet & Delivery Dispatch
  // ---------------------------------------------------------------------------

  Future<void> loadAdminDeliveryData() async {
    if (_service == null) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.seedDefaultZonesIfEmpty();
      final results = await Future.wait([
        _service.fetchDeliveryZones(),
        _service.fetchDrivers(),
        _service.fetchAllDeliveries(),
      ]);
      zones = results[0] as List<DeliveryZone>;
      drivers = results[1] as List<DriverProfile>;
      allDeliveries = results[2] as List<DeliveryRecord>;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> saveDriverProfile(
    DriverProfile driver, {
    bool promoteUserRole = true,
  }) async {
    if (_service != null) {
      await _service.saveDriverProfile(
        driver,
        promoteUserRole: promoteUserRole,
      );
    }
    final idx = drivers.indexWhere((d) => d.id == driver.id);
    if (idx != -1) {
      drivers[idx] = driver;
    } else {
      drivers = [driver, ...drivers];
    }
    notifyListeners();
  }

  Future<void> demoteDriver(String driverId) async {
    if (_service != null) {
      await _service.demoteDriverToCustomer(driverId);
    }
    final idx = drivers.indexWhere((d) => d.id == driverId);
    if (idx != -1) {
      drivers[idx] = drivers[idx].copyWith(
        isOnline: false,
        availabilityStatus: 'Offline',
      );
    }
    notifyListeners();
  }

  Future<void> assignDriverToOrder({
    required String orderId,
    required DriverProfile driver,
    required String adminUid,
    String notes = '',
  }) async {
    if (_service != null) {
      await _service.assignDriverToOrder(
        orderId: orderId,
        driver: driver,
        adminUid: adminUid,
        notes: notes,
      );
      await loadAdminDeliveryData();
    }
  }

  Future<void> rescheduleFailedDelivery({
    required String orderId,
    required String adminUid,
    String notes = 'Rescheduled for pickup by administrator',
  }) async {
    if (_service != null) {
      await _service.updateDeliveryStatus(
        orderId: orderId,
        nextStatus: 'Ready for Pickup',
        actorUid: adminUid,
        actorRole: 'admin',
        notes: notes,
      );
      await loadAdminDeliveryData();
    }
  }

  Future<void> settleDriverCod(String driverId) async {
    if (_service != null) {
      await _service.settleDriverCod(driverId);
      await loadAdminDeliveryData();
    } else {
      final idx = drivers.indexWhere((d) => d.id == driverId);
      if (idx != -1) {
        drivers[idx] = drivers[idx].copyWith(unsettledCodAmount: 0.0);
        notifyListeners();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Driver Session, Real-Time Orders & Foreground GPS Tracking
  // ---------------------------------------------------------------------------

  void bindDriverSession(String driverId) {
    if (_boundDriverId == driverId) return;
    unbindDriverSession();
    _boundDriverId = driverId;
    if (_service == null) return;

    _driverProfileSub = _service.watchDriverProfile(driverId).listen((profile) {
      driverProfile = profile;
      _reconcileGpsTracking();
      notifyListeners();
    });

    _driverOrdersSub = _service.watchDriverOrders(driverId).listen((orders) {
      driverOrders = orders;
      _reconcileGpsTracking();
      notifyListeners();
    });
  }

  void unbindDriverSession() {
    _boundDriverId = null;
    _driverProfileSub?.cancel();
    _driverProfileSub = null;
    _driverOrdersSub?.cancel();
    _driverOrdersSub = null;
    stopGpsTracking();
  }

  List<StoreOrder> get driverTrackableOrders => driverOrders
      .where(
        (o) => DeliveryConstants.gpsTrackableStatuses
            .contains(o.effectiveDeliveryStatus),
      )
      .toList();

  List<StoreOrder> get driverActiveOrders => driverOrders
      .where(
        (o) => DeliveryConstants.activeDeliveryStatuses
            .contains(o.effectiveDeliveryStatus),
      )
      .toList();

  List<StoreOrder> get driverCompletedOrders => driverOrders
      .where((o) => o.effectiveDeliveryStatus == 'Delivered')
      .toList();

  int get driverTodayDeliveredCount {
    final now = DateTime.now();
    return driverCompletedOrders.where((o) {
      final d = o.deliveredAt ?? o.createdAt;
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).length;
  }

  double get driverCollectedCodTotal => driverOrders.fold<double>(
        0.0,
        (sum, o) => sum + o.codCollectedAmount,
      );

  Future<void> toggleDriverOnline(String driverId, bool isOnline) async {
    if (_service != null) {
      await _service.setDriverOnlineStatus(driverId, isOnline);
    } else if (driverProfile != null) {
      driverProfile = driverProfile!.copyWith(
        isOnline: isOnline,
        availabilityStatus: isOnline ? 'Available' : 'Offline',
      );
      notifyListeners();
    }
    if (!isOnline) {
      stopGpsTracking();
    } else {
      await _reconcileGpsTracking();
    }
  }

  Future<void> updateOrderDeliveryStatus({
    required String orderId,
    required String nextStatus,
    required String actorUid,
    required String actorRole,
    String notes = '',
    String? failureReason,
  }) async {
    if (_service != null) {
      await _service.updateDeliveryStatus(
        orderId: orderId,
        nextStatus: nextStatus,
        actorUid: actorUid,
        actorRole: actorRole,
        notes: notes,
        failureReason: failureReason,
      );
    } else {
      final idx = driverOrders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        driverOrders[idx] = driverOrders[idx].copyWith(
          status: nextStatus,
          deliveryStatus: nextStatus,
          failureReason: failureReason,
        );
        notifyListeners();
      }
    }
    await _reconcileGpsTracking();
  }

  Future<void> _reconcileGpsTracking() async {
    final driverId = _boundDriverId;
    final online = driverProfile?.isOnline ?? false;
    final trackable = driverTrackableOrders;

    if (driverId == null || !online || trackable.isEmpty) {
      stopGpsTracking();
      return;
    }
    if (isGpsTrackingActive) return;

    await startForegroundGpsTracking(driverId);
  }

  /// Starts real foreground GPS tracking for active deliveries only.
  Future<void> startForegroundGpsTracking(String driverId) async {
    if (_service == null) return;
    if (isGpsTrackingActive) return;

    try {
      await _locationService.ensurePermission();
      gpsErrorMessage = null;
      isGpsTrackingActive = true;
      notifyListeners();

      // Send an immediate initial fix so the customer map updates right away.
      try {
        final firstFix = await _locationService.getCurrentLocation();
        await _pushGpsFix(driverId, firstFix.latitude, firstFix.longitude);
      } catch (_) {
        // Stream will continue attempting updates.
      }

      _gpsSub = _locationService
          .foregroundPositionStream(distanceFilterMeters: 20)
          .listen(
        (pos) async {
          final now = DateTime.now();
          // Throttle Firestore writes to at most once every 12 seconds.
          if (lastGpsUploadAt != null &&
              now.difference(lastGpsUploadAt!) < const Duration(seconds: 12)) {
            return;
          }
          await _pushGpsFix(driverId, pos.latitude, pos.longitude);
        },
        onError: (Object err) {
          gpsErrorMessage = AppException.fromError(err).message;
          notifyListeners();
        },
      );
    } catch (e) {
      isGpsTrackingActive = false;
      gpsErrorMessage = AppException.fromError(e).message;
      notifyListeners();
    }
  }

  Future<void> _pushGpsFix(String driverId, double lat, double lng) async {
    final trackableIds = driverTrackableOrders.map((o) => o.id).toList();
    if (trackableIds.isEmpty) {
      stopGpsTracking();
      return;
    }
    try {
      await _service?.updateDriverLocation(
        driverId: driverId,
        trackableOrderIds: trackableIds,
        latitude: lat,
        longitude: lng,
      );
      lastGpsUploadAt = DateTime.now();
      gpsErrorMessage = null;
      notifyListeners();
    } catch (e) {
      gpsErrorMessage = AppException.fromError(e).message;
      notifyListeners();
    }
  }

  void stopGpsTracking() {
    _gpsSub?.cancel();
    _gpsSub = null;
    if (isGpsTrackingActive) {
      isGpsTrackingActive = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Streams, OTP & Problem Reporting
  // ---------------------------------------------------------------------------

  Stream<DeliveryRecord?> watchDelivery(String orderId) {
    if (_service == null) return const Stream.empty();
    return _service.watchDelivery(orderId);
  }

  Stream<StoreOrder?> watchOrder(String orderId) {
    if (_service == null) return const Stream.empty();
    return _service.watchOrder(orderId);
  }

  Future<DeliveryOtpResult> generateCustomerOtp(String orderId) async {
    if (_service == null) {
      throw const AppException(
          'Delivery OTP backend is unavailable in offline mode.');
    }
    final result = await _service.generateDeliveryOtp(orderId);
    _customerOtps[orderId] = result;
    notifyListeners();
    return result;
  }

  Future<DeliveryOtpVerificationResult> verifyDriverOtp({
    required String orderId,
    required String otp,
    bool codCollected = false,
    double? codCollectedAmount,
  }) async {
    if (_service == null) {
      throw const AppException(
          'Delivery OTP backend is unavailable in offline mode.');
    }
    final result = await _service.verifyDeliveryOtp(
      orderId: orderId,
      otp: otp,
      codCollected: codCollected,
      codCollectedAmount: codCollectedAmount,
    );
    await _reconcileGpsTracking();
    return result;
  }

  Future<void> reportDeliveryProblem({
    required String orderId,
    required String message,
  }) async {
    if (_service != null) {
      await _service.reportDeliveryProblem(orderId: orderId, message: message);
    }
  }

  Future<TrustedOrderQuote?> fetchTrustedOrderQuote({
    required List<Map<String, dynamic>> items,
    required String zoneId,
    String? promoCode,
  }) async {
    if (_service == null) return null;
    return _service.fetchTrustedOrderQuote(
      items: items,
      zoneId: zoneId,
      promoCode: promoCode,
    );
  }

  @override
  void dispose() {
    unbindDriverSession();
    super.dispose();
  }
}
