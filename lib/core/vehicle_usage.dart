enum RidingPurpose {
  taxi('Ojek'),
  personal('Harian/pribadi'),
  occasional('Jarang dipakai');

  const RidingPurpose(this.label);
  final String label;
}

enum DistancePeriod {
  day('Per hari'),
  month('Per bulan');

  const DistancePeriod(this.label);
  final String label;
}

class VehicleUsage {
  const VehicleUsage({
    this.purpose,
    this.distanceKm,
    this.period = DistancePeriod.day,
  });

  final RidingPurpose? purpose;
  final int? distanceKm;
  final DistancePeriod period;

  double? get estimatedDailyKm {
    final km = distanceKm;
    if (km == null || km <= 0) return null;
    return period == DistancePeriod.month ? km / 30 : km.toDouble();
  }

  Map<String, Object> toMap() => {
    'purpose': ?purpose?.name,
    'distanceKm': ?distanceKm,
    if (distanceKm != null) 'period': period.name,
  };

  factory VehicleUsage.fromMap(Object? value) {
    if (value is! Map<String, Object?>) return const VehicleUsage();
    final purpose = RidingPurpose.values
        .where((p) => p.name == value['purpose'])
        .firstOrNull;
    final period = DistancePeriod.values
        .where((p) => p.name == value['period'])
        .firstOrNull;
    final km = value['distanceKm'];
    return VehicleUsage(
      purpose: purpose,
      distanceKm: period != null && km is int && km > 0 ? km : null,
      period: period ?? DistancePeriod.day,
    );
  }
}
