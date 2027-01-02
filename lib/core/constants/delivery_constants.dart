/// Real-world order & delivery workflow constants, Cambodia regions, and transition rules.
class DeliveryConstants {
  DeliveryConstants._();

  /// Complete ordered delivery & order lifecycle statuses.
  static const List<String> allStatuses = [
    'Pending',
    'Confirmed',
    'Preparing',
    'Ready for Pickup',
    'Driver Assigned',
    'Picked Up',
    'Out for Delivery',
    'Delivered',
    'Delivery Failed',
    'Returned',
    'Cancelled',
  ];

  /// Active statuses shown on the customer visual progress stepper.
  static const List<String> progressSteps = [
    'Pending',
    'Confirmed',
    'Preparing',
    'Ready for Pickup',
    'Driver Assigned',
    'Picked Up',
    'Out for Delivery',
    'Delivered',
  ];

  /// Statuses where live foreground driver GPS tracking is actively permitted.
  static const Set<String> gpsTrackableStatuses = {
    'Picked Up',
    'Out for Delivery',
  };

  /// Statuses considered actively in-progress for delivery dashboards.
  static const Set<String> activeDeliveryStatuses = {
    'Confirmed',
    'Preparing',
    'Ready for Pickup',
    'Driver Assigned',
    'Picked Up',
    'Out for Delivery',
  };

  /// Public tiles for low-volume interactive maps. Override the URL and
  /// attribution for a contracted provider if traffic grows. Do not prefetch.
  static const String mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  static const List<String> mapSubdomains = ['a', 'b', 'c', 'd'];
  static const String mapAttribution = String.fromEnvironment(
    'MAP_TILE_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors',
  );
  static const String mapAttributionUrl = String.fromEnvironment(
    'MAP_TILE_ATTRIBUTION_URL',
    defaultValue: 'https://www.openstreetmap.org/copyright',
  );

  /// Default Phnom Penh map center (Independence Monument / Wat Phnom area).
  static const double defaultLat = 11.5564;
  static const double defaultLng = 104.9282;

  /// Driver location older than 2 minutes is visually flagged as stale.
  static const Duration staleLocationThreshold = Duration(minutes: 2);

  /// Cambodia provinces & municipalities with Khmer labels.
  static const List<String> cambodiaProvinces = [
    'Phnom Penh (ភ្នំពេញ)',
    'Kandal (កណ្តាល)',
    'Ta Khmau (តាខ្មៅ)',
    'Siem Reap (សៀមរាប)',
    'Preah Sihanouk (ព្រះសីហនុ)',
    'Battambang (បាត់ដំបង)',
    'Kampong Cham (កំពង់ចាម)',
    'Kampong Speu (កំពង់ស្ពឺ)',
    'Kampot (កំពត)',
    'Kep (កែប)',
    'Takeo (តាកែវ)',
    'Banteay Meanchey (បន្ទាយមានជ័យ)',
    'Kampong Chhnang (កំពង់ឆ្នាំង)',
    'Kampong Thom (កំពង់ធំ)',
    'Koh Kong (កោះកុង)',
    'Kratie (ក្រចេះ)',
    'Mondulkiri (មណ្ឌលគិរី)',
    'Oddar Meanchey (ឧត្តរមានជ័យ)',
    'Pailin (ប៉ៃលិន)',
    'Preah Vihear (ព្រះវិហារ)',
    'Prey Veng (ព្រៃវែង)',
    'Pursat (ពោធិ៍សាត់)',
    'Ratanakiri (រតនគិរី)',
    'Stung Treng (ស្ទឹងត្រែង)',
    'Svay Rieng (ស្វាយរៀង)',
    'Tboung Khmum (ត្បូងឃ្មុំ)',
  ];

  static const List<String> vehicleTypes = [
    'Motorbike',
    'Tuk-Tuk / PassApp',
    'Delivery Van',
    'Car',
  ];

  /// Resolves a Cambodia province/city name into a default delivery zone ID.
  static String resolveZoneIdForProvince(String province) {
    final lower = province.trim().toLowerCase();
    if (lower.contains('phnom penh') || lower.contains('ភ្នំពេញ')) {
      return 'phnom_penh';
    }
    if (lower.contains('kandal') ||
        lower.contains('កណ្តាល') ||
        lower.contains('ta khmau') ||
        lower.contains('តាខ្មៅ') ||
        lower.contains('kampong speu') ||
        lower.contains('កំពង់ស្ពឺ')) {
      return 'nearby';
    }
    return 'provinces';
  }

  /// Maps legacy order statuses (`Processing`, `Shipping`) cleanly onto the
  /// expanded delivery workflow for backward compatibility with existing orders.
  static String normalizeStatus(String status) {
    switch (status.trim()) {
      case 'Processing':
        return 'Preparing';
      case 'Shipping':
        return 'Out for Delivery';
      default:
        return status.trim().isEmpty ? 'Pending' : status.trim();
    }
  }

  /// Strict server/client state-machine transition rules per role.
  static const Map<String, Set<String>> _adminTransitions = {
    'Pending': {'Confirmed', 'Preparing', 'Cancelled'},
    'Confirmed': {
      'Preparing',
      'Ready for Pickup',
      'Driver Assigned',
      'Cancelled'
    },
    'Preparing': {'Ready for Pickup', 'Driver Assigned', 'Cancelled'},
    'Processing': {'Ready for Pickup', 'Driver Assigned', 'Cancelled'},
    'Ready for Pickup': {'Driver Assigned', 'Cancelled'},
    'Driver Assigned': {
      'Driver Assigned',
      'Picked Up',
      'Ready for Pickup',
      'Cancelled'
    },
    'Picked Up': {'Out for Delivery', 'Delivery Failed', 'Returned'},
    'Out for Delivery': {'Delivered', 'Delivery Failed', 'Returned'},
    'Shipping': {'Delivered', 'Delivery Failed', 'Returned'},
    'Delivery Failed': {
      'Driver Assigned',
      'Ready for Pickup',
      'Returned',
      'Cancelled'
    },
    'Returned': {},
    'Delivered': {},
    'Cancelled': {},
  };

  static const Map<String, Set<String>> _driverTransitions = {
    'Driver Assigned': {'Picked Up', 'Delivery Failed'},
    'Picked Up': {'Out for Delivery', 'Delivery Failed'},
    'Out for Delivery': {'Delivered', 'Delivery Failed'},
    'Shipping': {'Delivered', 'Delivery Failed'},
  };

  /// Returns true if transitioning from [fromStatus] to [toStatus] is allowed for [role].
  static bool canTransition({
    required String fromStatus,
    required String toStatus,
    required String role,
  }) {
    if (fromStatus == toStatus && toStatus != 'Driver Assigned') return false;
    final from = fromStatus.trim();
    final to = toStatus.trim();

    if (role == 'customer') {
      return from == 'Pending' && to == 'Cancelled';
    }
    if (role == 'driver') {
      return _driverTransitions[from]?.contains(to) ?? false;
    }
    if (role == 'admin') {
      return _adminTransitions[from]?.contains(to) ?? false;
    }
    return false;
  }
}
