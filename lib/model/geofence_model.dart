class Geofence {
  final String employeeGroup;
  final bool enabled;
  final double latitude;
  final double longitude;
  final double radiusMeters;

  Geofence({
    required this.employeeGroup,
    required this.enabled,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  factory Geofence.fromJson(Map<String, dynamic> json) {
    return Geofence(
      employeeGroup: json['employee_group']?.toString() ?? '',
      enabled: json['enabled'] == true || json['enabled'] == 1,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      radiusMeters: ((json['radius_meters'] ?? json['radius']) as num?)
          ?.toDouble() ??
          0.0,
    );
  }
}

class EmployeeGeofencing {
  final bool hasGeofencing;
  final List<Geofence> enabledGeofences;

  EmployeeGeofencing({
    required this.hasGeofencing,
    required this.enabledGeofences,
  });

  factory EmployeeGeofencing.fromJson(Map<String, dynamic> json) {
    final msg = (json['message'] ?? json) as Map<String, dynamic>;
    final list = (msg['enabled_geofences'] as List?) ?? [];
    return EmployeeGeofencing(
      hasGeofencing: msg['has_geofencing'] == true,
      enabledGeofences: list
          .map((e) => Geofence.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  /// No restriction applies.
  bool get isRestricted => hasGeofencing && enabledGeofences.isNotEmpty;
}