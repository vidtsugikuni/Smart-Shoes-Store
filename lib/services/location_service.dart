import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core/constants/delivery_constants.dart';
import '../core/errors/app_exception.dart';

/// Foreground GPS location & Haversine distance utility built on `geolocator` + `latlong2`.
///
/// Only requests foreground ("while using the app") location permissions.
class LocationService {
  static const Distance _distanceCalc = Distance();

  /// Verifies location services are enabled and requests foreground permission if needed.
  Future<void> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const AppException(
        'Location services are turned off. Please enable GPS or choose your location manually on the map.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const AppException(
        'Location permission was denied. Please allow location access or enter your address manually.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const AppException(
        'Location permission is permanently denied in device settings. Enable it in Settings or enter your address manually.',
      );
    }
  }

  /// Fetches a single high-accuracy foreground GPS fix.
  Future<LatLng> getCurrentLocation() async {
    await ensurePermission();
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (DateTime.now().difference(position.timestamp).abs() > const Duration(minutes: 2)) {
        throw const AppException('The device returned an old GPS fix. Please try again.');
      }
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      throw AppException(
        'Unable to obtain GPS fix (${e.toString()}). You can tap the map to pin your address manually.',
      );
    }
  }

  /// Foreground GPS stream for active driver deliveries, filtered by [distanceFilterMeters]
  /// to reduce unnecessary battery drain and Firestore write operations.
  Stream<Position> foregroundPositionStream({int distanceFilterMeters = 20}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    );
  }

  /// Calculates straight-line Haversine distance in kilometers between two coordinates.
  static double distanceKm(LatLng from, LatLng to) {
    return _distanceCalc.as(LengthUnit.Kilometer, from, to);
  }

  /// Formats distance nicely for customer and driver UI cards.
  static String formatDistance(double km) {
    if (km < 1.0) {
      final meters = (km * 1000).round();
      return '$meters m';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  /// Approximates urban delivery ETA assuming ~25 km/h average courier speed (min 5 min).
  static String estimateEtaText(double km) {
    final minutes = ((km / 25.0) * 60.0).ceil().clamp(5, 240);
    if (minutes >= 60) {
      final hrs = minutes ~/ 60;
      final rem = minutes % 60;
      return rem == 0 ? '~$hrs hr' : '~$hrs hr $rem min';
    }
    return '~$minutes min';
  }

  /// Returns true when the last driver GPS timestamp is missing or older than 2 minutes.
  static bool isLocationStale(DateTime? updatedAt, {DateTime? now}) {
    if (updatedAt == null) return true;
    final ref = now ?? DateTime.now();
    return ref.difference(updatedAt).abs() > DeliveryConstants.staleLocationThreshold;
  }
}
