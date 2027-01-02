import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../config/cloudinary_config.dart';
import '../core/constants/delivery_constants.dart';
import '../core/errors/app_exception.dart';
import '../models/delivery_address.dart';
import '../models/delivery_record.dart';
import '../models/delivery_zone.dart';
import '../models/driver_profile.dart';
import '../models/store_order.dart';

/// Customer-only one-time delivery confirmation code returned by the trusted backend.
class DeliveryOtpResult {
  final String orderId;
  final String otp;
  final DateTime expiresAt;
  final int ttlMinutes;

  const DeliveryOtpResult({
    required this.orderId,
    required this.otp,
    required this.expiresAt,
    required this.ttlMinutes,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Verified delivery confirmation response returned by the trusted backend.
class DeliveryOtpVerificationResult {
  final String orderId;
  final String deliveryStatus;
  final String paymentStatus;
  final DateTime deliveredAt;
  final double codCollectedAmount;

  const DeliveryOtpVerificationResult({
    required this.orderId,
    required this.deliveryStatus,
    required this.paymentStatus,
    required this.deliveredAt,
    required this.codCollectedAmount,
  });
}

/// Trusted backend order pricing quote returned by `/api/order-quote`.
class TrustedOrderQuote {
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double total;
  final String zoneId;
  final String zoneName;
  final String? promoCode;
  final String? promoMessage;

  const TrustedOrderQuote({
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
    required this.zoneId,
    required this.zoneName,
    this.promoCode,
    this.promoMessage,
  });
}

/// Firestore + Trusted Vercel Backend service for real-world Delivery Management.
class DeliveryService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final http.Client _http;

  DeliveryService({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
    http.Client? httpClient,
  })  : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _http = httpClient ?? http.Client();

  // ---------------------------------------------------------------------------
  // Customer Saved Delivery Addresses (`users/{uid}/addresses/{addressId}`)
  // ---------------------------------------------------------------------------

  Future<List<DeliveryAddress>> fetchAddresses(String userId) async {
    try {
      final snap = await _db
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();
      final list =
          snap.docs.map((d) => DeliveryAddress.fromMap(d.id, d.data())).toList()
            ..sort((a, b) {
              if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
              return b.updatedAt.compareTo(a.updatedAt);
            });
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<DeliveryAddress> saveAddress(
    String userId,
    DeliveryAddress address,
  ) async {
    try {
      final col = _db.collection('users').doc(userId).collection('addresses');
      final docRef = address.id.isEmpty ? col.doc() : col.doc(address.id);
      final toSave = address.copyWith(
        id: docRef.id,
        updatedAt: DateTime.now(),
      );

      final batch = _db.batch();
      if (toSave.isDefault) {
        final existing = await col.where('isDefault', isEqualTo: true).get();
        for (final doc in existing.docs) {
          if (doc.id != docRef.id) {
            batch.update(doc.reference, {'isDefault': false});
          }
        }
        // Also keep the top-level user profile address text convenient for legacy views.
        batch.set(
          _db.collection('users').doc(userId),
          {'address': toSave.formattedAddress},
          SetOptions(merge: true),
        );
      }
      batch.set(docRef, toSave.toMap(), SetOptions(merge: true));
      await batch.commit();
      return toSave;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> deleteAddress(String userId, String addressId) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(addressId)
          .delete();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Configurable Delivery Zones (`delivery_zones/{zoneId}`)
  // ---------------------------------------------------------------------------

  Future<List<DeliveryZone>> fetchDeliveryZones() async {
    try {
      final snap = await _db.collection('delivery_zones').get();
      if (snap.docs.isEmpty) {
        return List<DeliveryZone>.from(DeliveryZone.defaults);
      }
      final list = snap.docs
          .map((d) => DeliveryZone.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => a.fee.compareTo(b.fee));
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> saveDeliveryZone(DeliveryZone zone) async {
    try {
      final docId = zone.id.trim().isEmpty
          ? zone.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          : zone.id.trim();
      await _db
          .collection('delivery_zones')
          .doc(docId)
          .set(zone.toMap(), SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> seedDefaultZonesIfEmpty() async {
    try {
      final snap = await _db.collection('delivery_zones').limit(1).get();
      if (snap.docs.isNotEmpty) return;
      final batch = _db.batch();
      for (final zone in DeliveryZone.defaults) {
        batch.set(
          _db.collection('delivery_zones').doc(zone.id),
          zone.toMap(),
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Driver Profiles & Role Management (`drivers/{driverId}`)
  // ---------------------------------------------------------------------------

  Future<List<DriverProfile>> fetchDrivers() async {
    try {
      final snap = await _db.collection('drivers').get();
      final list =
          snap.docs.map((d) => DriverProfile.fromMap(d.id, d.data())).toList()
            ..sort((a, b) {
              if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
              return a.name.compareTo(b.name);
            });
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Stream<DriverProfile?> watchDriverProfile(String driverId) {
    return _db.collection('drivers').doc(driverId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DriverProfile.fromMap(snap.id, snap.data()!);
    });
  }

  /// Admin-only: creates or updates a driver profile and promotes `users/{uid}.role` to `'driver'`.
  Future<void> saveDriverProfile(
    DriverProfile driver, {
    bool promoteUserRole = true,
  }) async {
    if (driver.id.trim().isEmpty) {
      throw const AppException(
        'Driver ID must match an existing Firebase user account UID.',
      );
    }
    try {
      final batch = _db.batch();
      batch.set(
        _db.collection('drivers').doc(driver.id),
        driver.toMap(),
        SetOptions(merge: true),
      );
      if (promoteUserRole) {
        batch.set(
          _db.collection('users').doc(driver.id),
          {
            'role': 'driver',
            'name': driver.name.trim(),
            'phone': driver.phone.trim(),
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Admin-only: removes driver privileges from a user (only if no active orders are assigned).
  Future<void> demoteDriverToCustomer(String driverId) async {
    try {
      final driverSnap = await _db.collection('drivers').doc(driverId).get();
      if (driverSnap.exists && driverSnap.data() != null) {
        final activeIds =
            List<String>.from(driverSnap.data()!['activeOrderIds'] ?? const []);
        if (activeIds.isNotEmpty) {
          throw const AppException(
            'Reassign all active deliveries before removing driver role.',
          );
        }
      }
      final batch = _db.batch();
      batch.update(_db.collection('users').doc(driverId), {'role': 'customer'});
      batch.update(_db.collection('drivers').doc(driverId), {
        'isOnline': false,
        'availabilityStatus': 'Offline',
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Driver-accessible toggle for Online / Offline status.
  Future<void> setDriverOnlineStatus(String driverId, bool isOnline) async {
    try {
      final driverRef = _db.collection('drivers').doc(driverId);
      final snap = await driverRef.get();
      final activeIds =
          List<String>.from(snap.data()?['activeOrderIds'] ?? const []);
      final nextStatus = !isOnline
          ? 'Offline'
          : (activeIds.isNotEmpty ? 'On Delivery' : 'Available');

      await driverRef.update({
        'isOnline': isOnline,
        'availabilityStatus': nextStatus,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Admin-only: marks collected COD cash from a driver as settled with the store.
  Future<void> settleDriverCod(String driverId) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final unsettledSnap = await _db
          .collection('deliveries')
          .where('driverId', isEqualTo: driverId)
          .get();

      final batch = _db.batch();
      for (final doc in unsettledSnap.docs) {
        final data = doc.data();
        final collected = (data['codCollectedAmount'] as num? ?? 0).toDouble();
        final settled = data['codSettled'] as bool? ?? false;
        if (collected > 0 && !settled) {
          batch.update(doc.reference, {
            'codSettled': true,
            'codSettledAt': nowIso,
            'updatedAt': nowIso,
          });
          batch.update(_db.collection('orders').doc(doc.id), {
            'codSettled': true,
            'updatedAt': nowIso,
          });
        }
      }
      batch.update(_db.collection('drivers').doc(driverId), {
        'unsettledCodAmount': 0.0,
        'updatedAt': nowIso,
      });
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Real-Time Delivery & Order Streams
  // ---------------------------------------------------------------------------

  Stream<DeliveryRecord?> watchDelivery(String orderId) {
    return _db.collection('deliveries').doc(orderId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DeliveryRecord.fromMap(snap.id, snap.data()!);
    });
  }

  Stream<StoreOrder?> watchOrder(String orderId) {
    return _db.collection('orders').doc(orderId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return StoreOrder.fromMap(snap.id, snap.data()!);
    });
  }

  Stream<List<StoreOrder>> watchDriverOrders(String driverId) {
    return _db
        .collection('orders')
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => StoreOrder.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<DeliveryRecord>> watchAllDeliveries() =>
      _db.collection('deliveries').snapshots().map((snap) =>
          snap.docs.map((doc) => DeliveryRecord.fromMap(doc.id, doc.data())).toList());

  Stream<List<DriverProfile>> watchAllDrivers() =>
      _db.collection('drivers').snapshots().map((snap) =>
        snap.docs.map((doc) => DriverProfile.fromMap(doc.id, doc.data())).toList()
          ..sort((a, b) {
            if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
            return a.name.compareTo(b.name);
          }));

  Future<List<DeliveryRecord>> fetchAllDeliveries() async {
    try {
      final snap = await _db.collection('deliveries').get();
      return snap.docs
          .map((d) => DeliveryRecord.fromMap(d.id, d.data()))
          .toList();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Atomic Delivery Assignment, Status Transitions & Live GPS Updates
  // ---------------------------------------------------------------------------

  /// Admin-only atomic driver assignment / reassignment.
  /// Enforces payment verification before dispatching ABA/ACLEDA orders.
  Future<void> assignDriverToOrder({
    required String orderId,
    required DriverProfile driver,
    required String adminUid,
    String notes = '',
  }) async {
    try {
      await _db.runTransaction((tx) async {
        final orderRef = _db.collection('orders').doc(orderId);
        final deliveryRef = _db.collection('deliveries').doc(orderId);
        final newDriverRef = _db.collection('drivers').doc(driver.id);

        final orderSnap = await tx.get(orderRef);
        if (!orderSnap.exists || orderSnap.data() == null) {
          throw const AppException('Order not found.');
        }
        final orderData = orderSnap.data()!;
        final currentStatus =
            (orderData['deliveryStatus'] ?? orderData['status'] ?? 'Pending')
                .toString();
        final paymentMethod =
            (orderData['paymentMethod'] ?? 'Cash On Delivery').toString();
        final paymentStatus =
            (orderData['paymentStatus'] ?? 'Unpaid').toString();
        final isCod =
            paymentMethod.toLowerCase().contains('cash on delivery') ||
                paymentMethod.toLowerCase() == 'cod';

        if (!isCod && paymentStatus != 'Paid') {
          throw const AppException(
            'Verify ABA/ACLEDA payment as Paid before dispatching a driver.',
          );
        }

        if (currentStatus == 'Delivered' ||
            currentStatus == 'Cancelled' ||
            currentStatus == 'Returned') {
          throw AppException(
            'Cannot assign a driver to an order in "$currentStatus" status.',
          );
        }

        final deliverySnap = await tx.get(deliveryRef);
        final newDriverSnap = await tx.get(newDriverRef);

        final previousDriverId = (orderData['driverId'] ?? '').toString();
        DocumentReference<Map<String, dynamic>>? prevDriverRef;
        DocumentSnapshot<Map<String, dynamic>>? prevDriverSnap;
        if (previousDriverId.isNotEmpty && previousDriverId != driver.id) {
          prevDriverRef = _db.collection('drivers').doc(previousDriverId);
          prevDriverSnap = await tx.get(prevDriverRef);
        }

        final now = DateTime.now();
        final nowIso = now.toUtc().toIso8601String();
        final isReassign =
            previousDriverId.isNotEmpty && previousDriverId != driver.id;
        final historyNote = notes.trim().isNotEmpty
            ? notes.trim()
            : (isReassign
                ? 'Reassigned to driver ${driver.name}'
                : 'Assigned to driver ${driver.name}');

        final entry = StatusHistoryEntry(
          previousStatus: currentStatus,
          newStatus: 'Driver Assigned',
          updatedBy: adminUid,
          updatedByRole: 'admin',
          updatedAt: now,
          notes: historyNote,
        ).toMap();

        final total = (orderData['total'] as num? ?? 0).toDouble();
        final codToCollect = (isCod && paymentStatus != 'Paid') ? total : 0.0;

        tx.update(orderRef, {
          'driverId': driver.id,
          'driverName': driver.name,
          'driverPhone': driver.phone,
          'status': 'Driver Assigned',
          'deliveryStatus': 'Driver Assigned',
          'assignedAt': nowIso,
          'failureReason': FieldValue.delete(),
          'statusHistory': FieldValue.arrayUnion([entry]),
          'updatedAt': nowIso,
        });

        final deliveryPatch = <String, dynamic>{
          'orderId': orderId,
          'customerId': (orderData['userId'] ?? '').toString(),
          'driverId': driver.id,
          'driverName': driver.name,
          'driverPhone': driver.phone,
          'driverVehicle': driver.vehicleType,
          'driverPlate': driver.vehiclePlate,
          'deliveryAddress': (orderData['address'] ?? '').toString(),
          if (orderData['deliveryLatitude'] != null)
            'deliveryLatitude': orderData['deliveryLatitude'],
          if (orderData['deliveryLongitude'] != null)
            'deliveryLongitude': orderData['deliveryLongitude'],
          'deliveryFee': (orderData['deliveryFee'] as num? ?? 0).toDouble(),
          'deliveryStatus': 'Driver Assigned',
          'paymentMethod': paymentMethod,
          'paymentStatus': paymentStatus,
          'codAmountToCollect': codToCollect,
          'assignedAt': nowIso,
          'trackingActive': false,
          'deliveryNotes': (orderData['deliveryNotes'] ?? '').toString(),
          'updatedAt': nowIso,
        };

        if (deliverySnap.exists) {
          tx.update(deliveryRef, {
            ...deliveryPatch,
            'failureReason': FieldValue.delete(),
            'statusHistory': FieldValue.arrayUnion([entry]),
          });
        } else {
          final existingHistory =
              List<dynamic>.from(orderData['statusHistory'] ?? const []);
          tx.set(deliveryRef, {
            ...deliveryPatch,
            'codCollectedAmount': 0.0,
            'codSettled': false,
            'statusHistory': [...existingHistory, entry],
          });
        }

        // Update previous driver if reassigning.
        if (prevDriverRef != null &&
            prevDriverSnap != null &&
            prevDriverSnap.exists) {
          final prevActive = List<String>.from(
            prevDriverSnap.data()?['activeOrderIds'] ?? const [],
          )..remove(orderId);
          final prevOnline =
              prevDriverSnap.data()?['isOnline'] as bool? ?? false;
          tx.update(prevDriverRef, {
            'activeOrderIds': prevActive,
            'availabilityStatus': !prevOnline
                ? 'Offline'
                : (prevActive.isNotEmpty ? 'On Delivery' : 'Available'),
            'updatedAt': nowIso,
          });
        }

        // Update new driver's active order list.
        if (newDriverSnap.exists) {
          final nextActive = List<String>.from(
            newDriverSnap.data()?['activeOrderIds'] ?? const [],
          );
          if (!nextActive.contains(orderId)) nextActive.add(orderId);
          final online = newDriverSnap.data()?['isOnline'] as bool? ?? false;
          tx.update(newDriverRef, {
            'activeOrderIds': nextActive,
            'availabilityStatus': online ? 'On Delivery' : 'Offline',
            'updatedAt': nowIso,
          });
        }
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Atomic status transition enforcing role permissions and workflow rules.
  /// Drivers cannot mark orders as `Delivered` here — they must verify the 6-digit OTP via backend.
  Future<void> updateDeliveryStatus({
    required String orderId,
    required String nextStatus,
    required String actorUid,
    required String actorRole,
    String notes = '',
    String? failureReason,
  }) async {
    if (nextStatus == 'Delivered' && actorRole == 'driver') {
      throw const AppException(
        'Drivers must verify the customer 6-digit OTP to confirm delivery.',
      );
    }
    try {
      await _db.runTransaction((tx) async {
        final orderRef = _db.collection('orders').doc(orderId);
        final deliveryRef = _db.collection('deliveries').doc(orderId);

        final orderSnap = await tx.get(orderRef);
        if (!orderSnap.exists || orderSnap.data() == null) {
          throw const AppException('Order not found.');
        }
        final orderData = orderSnap.data()!;
        final currentStatus =
            (orderData['deliveryStatus'] ?? orderData['status'] ?? 'Pending')
                .toString();

        if (!DeliveryConstants.canTransition(
          fromStatus: currentStatus,
          toStatus: nextStatus,
          role: actorRole,
        )) {
          throw AppException(
            'Cannot transition order from "$currentStatus" to "$nextStatus".',
          );
        }

        if (actorRole == 'driver' &&
            (orderData['driverId'] ?? '').toString() != actorUid) {
          throw const AppException('This order is not assigned to you.');
        }

        final deliverySnap = await tx.get(deliveryRef);
        final assignedDriverId = (orderData['driverId'] ?? '').toString();
        DocumentReference<Map<String, dynamic>>? driverRef;
        DocumentSnapshot<Map<String, dynamic>>? driverSnap;
        if (assignedDriverId.isNotEmpty &&
            (nextStatus == 'Delivery Failed' ||
                nextStatus == 'Returned' ||
                nextStatus == 'Cancelled' ||
                nextStatus == 'Ready for Pickup')) {
          driverRef = _db.collection('drivers').doc(assignedDriverId);
          driverSnap = await tx.get(driverRef);
        }

        final now = DateTime.now();
        final nowIso = now.toUtc().toIso8601String();
        final entry = StatusHistoryEntry(
          previousStatus: currentStatus,
          newStatus: nextStatus,
          updatedBy: actorUid,
          updatedByRole: actorRole,
          updatedAt: now,
          notes: notes.trim().isNotEmpty
              ? notes.trim()
              : (failureReason?.trim().isNotEmpty == true
                  ? failureReason!.trim()
                  : 'Status changed to $nextStatus'),
        ).toMap();

        final trackable =
            DeliveryConstants.gpsTrackableStatuses.contains(nextStatus);

        final orderUpdate = <String, dynamic>{
          'status': nextStatus,
          'deliveryStatus': nextStatus,
          'statusHistory': FieldValue.arrayUnion([entry]),
          'updatedAt': nowIso,
          if (nextStatus == 'Picked Up') 'pickedUpAt': nowIso,
          if (failureReason != null && failureReason.trim().isNotEmpty)
            'failureReason': failureReason.trim(),
          if (nextStatus == 'Ready for Pickup')
            'failureReason': FieldValue.delete(),
        };
        tx.update(orderRef, orderUpdate);

        final deliveryUpdate = <String, dynamic>{
          'deliveryStatus': nextStatus,
          'trackingActive': trackable,
          if (!trackable) ...{
            'driverLatitude': FieldValue.delete(),
            'driverLongitude': FieldValue.delete(),
            'driverLocationUpdatedAt': FieldValue.delete(),
          },
          'statusHistory': FieldValue.arrayUnion([entry]),
          'updatedAt': nowIso,
          if (nextStatus == 'Picked Up') 'pickedUpAt': nowIso,
          if (failureReason != null && failureReason.trim().isNotEmpty)
            'failureReason': failureReason.trim(),
          if (nextStatus == 'Ready for Pickup')
            'failureReason': FieldValue.delete(),
        };

        if (deliverySnap.exists) {
          tx.update(deliveryRef, deliveryUpdate);
        } else {
          tx.set(deliveryRef, {
            'orderId': orderId,
            'customerId': (orderData['userId'] ?? '').toString(),
            'driverId': assignedDriverId,
            'driverName': (orderData['driverName'] ?? '').toString(),
            'driverPhone': (orderData['driverPhone'] ?? '').toString(),
            'deliveryAddress': (orderData['address'] ?? '').toString(),
            'deliveryFee': (orderData['deliveryFee'] as num? ?? 0).toDouble(),
            'paymentMethod':
                (orderData['paymentMethod'] ?? 'Cash On Delivery').toString(),
            'paymentStatus':
                (orderData['paymentStatus'] ?? 'Unpaid').toString(),
            ...deliveryUpdate,
            'statusHistory': [entry],
          });
        }

        if (driverRef != null && driverSnap != null && driverSnap.exists) {
          final activeIds = List<String>.from(
            driverSnap.data()?['activeOrderIds'] ?? const [],
          )..remove(orderId);
          final online = driverSnap.data()?['isOnline'] as bool? ?? false;
          tx.update(driverRef, {
            'activeOrderIds': activeIds,
            'availabilityStatus': !online
                ? 'Offline'
                : (activeIds.isNotEmpty ? 'On Delivery' : 'Available'),
            'updatedAt': nowIso,
          });
        }
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Writes throttled foreground driver GPS coordinates to `drivers/{uid}` and active `deliveries/{orderId}`.
  Future<void> updateDriverLocation({
    required String driverId,
    required List<String> trackableOrderIds,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final batch = _db.batch();
      batch.update(_db.collection('drivers').doc(driverId), {
        'lastLatitude': latitude,
        'lastLongitude': longitude,
        'lastLocationAt': nowIso,
        'updatedAt': nowIso,
      });
      for (final orderId in trackableOrderIds) {
        batch.update(_db.collection('deliveries').doc(orderId), {
          'driverLatitude': latitude,
          'driverLongitude': longitude,
          'driverLocationUpdatedAt': nowIso,
          'trackingActive': true,
          'updatedAt': nowIso,
        });
      }
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Customer-accessible problem report attached to their order & delivery record.
  Future<void> reportDeliveryProblem({
    required String orderId,
    required String message,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const AppException('Please describe the delivery issue.');
    }
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final batch = _db.batch();
      batch.update(_db.collection('orders').doc(orderId), {
        'problemReport': trimmed,
        'updatedAt': nowIso,
      });
      final deliveryRef = _db.collection('deliveries').doc(orderId);
      final snap = await deliveryRef.get();
      if (snap.exists) {
        batch.update(deliveryRef, {
          'problemReport': trimmed,
          'updatedAt': nowIso,
        });
      }
      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Trusted Vercel Backend Endpoints (`/api/delivery-otp`, `/api/order-quote`)
  // ---------------------------------------------------------------------------

  Future<String> _requireIdToken() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please sign in to continue.');
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const AppException(
          'Authentication session expired. Please sign in again.');
    }
    return token;
  }

  String _requireBackendBaseUrl() {
    if (!CloudinaryConfig.hasSignerUrl) {
      throw const AppException(
        'Delivery verification backend URL is not configured (set CLOUDINARY_SIGNER_URL).',
      );
    }
    return CloudinaryConfig.normalizedSignerBaseUrl;
  }

  /// Customer-only: generates (or regenerates) a 6-digit delivery OTP via trusted backend.
  Future<DeliveryOtpResult> generateDeliveryOtp(String orderId) async {
    final baseUrl = _requireBackendBaseUrl();
    final token = await _requireIdToken();

    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/api/delivery-otp'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'action': 'generate',
              'orderId': orderId,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final body = _decodeJson(res.body);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw AppException(
          (body['error'] ?? 'Could not generate delivery confirmation code.')
              .toString(),
        );
      }

      return DeliveryOtpResult(
        orderId: (body['orderId'] ?? orderId).toString(),
        otp: (body['otp'] ?? body['code'] ?? '').toString(),
        expiresAt: DateTime.tryParse((body['expiresAt'] ?? '').toString()) ??
            DateTime.now().add(const Duration(minutes: 30)),
        ttlMinutes: (body['ttlMinutes'] as num? ?? 30).toInt(),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        'Network error while requesting delivery OTP. Check your connection and backend deployment. ($e)',
      );
    }
  }

  /// Driver-only: verifies the customer's 6-digit OTP on the trusted backend,
  /// atomically completing delivery, recording COD collection, and stopping tracking.
  Future<DeliveryOtpVerificationResult> verifyDeliveryOtp({
    required String orderId,
    required String otp,
    bool codCollected = false,
    double? codCollectedAmount,
  }) async {
    final cleanOtp = otp.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(cleanOtp)) {
      throw const AppException(
          'Enter the 6-digit code provided by the customer.');
    }

    final baseUrl = _requireBackendBaseUrl();
    final token = await _requireIdToken();

    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/api/delivery-otp'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'action': 'verify',
              'orderId': orderId,
              'code': cleanOtp,
              'otp': cleanOtp,
              'codCollected': codCollected,
              if (codCollectedAmount != null) ...{
                'codAmountCollected': codCollectedAmount,
                'codCollectedAmount': codCollectedAmount,
              },
            }),
          )
          .timeout(const Duration(seconds: 15));

      final body = _decodeJson(res.body);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw AppException(
          (body['error'] ?? 'Delivery OTP verification failed.').toString(),
        );
      }

      return DeliveryOtpVerificationResult(
        orderId: (body['orderId'] ?? orderId).toString(),
        deliveryStatus:
            (body['deliveryStatus'] ?? body['status'] ?? 'Delivered')
                .toString(),
        paymentStatus: (body['paymentStatus'] ?? 'Paid').toString(),
        deliveredAt:
            DateTime.tryParse((body['deliveredAt'] ?? '').toString()) ??
                DateTime.now(),
        codCollectedAmount:
            ((body['codCollectedAmount'] ?? body['codCollected']) as num? ?? 0)
                .toDouble(),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        'Network error while verifying delivery OTP. Please check your internet connection. ($e)',
      );
    }
  }

  /// Optional trusted server-side order total & delivery fee validation.
  /// Returns `null` softly if the signer backend is not yet configured or unreachable
  /// so checkout remains resilient while preferring server-validated totals when online.
  Future<TrustedOrderQuote?> fetchTrustedOrderQuote({
    required List<Map<String, dynamic>> items,
    required String zoneId,
    String? promoCode,
  }) async {
    if (!CloudinaryConfig.hasSignerUrl || _auth.currentUser == null) {
      return null;
    }
    try {
      final token = await _auth.currentUser!.getIdToken();
      if (token == null) return null;
      final res = await _http
          .post(
            Uri.parse(
                '${CloudinaryConfig.normalizedSignerBaseUrl}/api/order-quote'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'items': items,
              'zoneId': zoneId,
              if (promoCode != null && promoCode.trim().isNotEmpty)
                'promoCode': promoCode.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = _decodeJson(res.body);
      return TrustedOrderQuote(
        subtotal: (body['subtotal'] as num? ?? 0).toDouble(),
        deliveryFee: (body['deliveryFee'] as num? ?? 0).toDouble(),
        discount: (body['discount'] as num? ?? 0).toDouble(),
        total: (body['total'] as num? ?? 0).toDouble(),
        zoneId: (body['zoneId'] ?? zoneId).toString(),
        zoneName: (body['zoneName'] ?? '').toString(),
        promoCode: body['promoCode']?.toString(),
        promoMessage: body['promoMessage']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }
}
