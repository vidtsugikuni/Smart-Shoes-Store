/// Configurable delivery pricing zone stored in `delivery_zones/{zoneId}`.
class DeliveryZone {
  final String id;
  final String name;
  final String description;
  final double fee;
  final double freeShippingThreshold;
  final bool active;

  const DeliveryZone({
    required this.id,
    required this.name,
    this.description = '',
    required this.fee,
    this.freeShippingThreshold = 80.0,
    this.active = true,
  });

  static const List<DeliveryZone> defaults = [
    DeliveryZone(
      id: 'phnom_penh',
      name: 'Phnom Penh',
      description: 'Same-day / next-day delivery inside Phnom Penh city',
      fee: 1.50,
      freeShippingThreshold: 80.0,
    ),
    DeliveryZone(
      id: 'nearby',
      name: 'Nearby Areas',
      description: 'Ta Khmau, Kandal, and Kampong Speu outskirts',
      fee: 2.50,
      freeShippingThreshold: 80.0,
    ),
    DeliveryZone(
      id: 'provinces',
      name: 'Other Provinces',
      description: 'Siem Reap, Sihanoukville, Battambang & all 24 provinces',
      fee: 3.00,
      freeShippingThreshold: 80.0,
    ),
  ];

  DeliveryZone copyWith({
    String? name,
    String? description,
    double? fee,
    double? freeShippingThreshold,
    bool? active,
  }) =>
      DeliveryZone(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        fee: fee ?? this.fee,
        freeShippingThreshold:
            freeShippingThreshold ?? this.freeShippingThreshold,
        active: active ?? this.active,
      );

  factory DeliveryZone.fromMap(String id, Map<String, dynamic> map) {
    return DeliveryZone(
      id: id,
      name: (map['name'] ?? id).toString(),
      description: (map['description'] ?? '').toString(),
      fee: (map['fee'] as num? ?? 1.50).toDouble(),
      freeShippingThreshold:
          (map['freeShippingThreshold'] as num? ?? 80.0).toDouble(),
      active: map['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'description': description.trim(),
        'fee': double.parse(fee.toStringAsFixed(2)),
        'freeShippingThreshold':
            double.parse(freeShippingThreshold.toStringAsFixed(2)),
        'active': active,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
}
