class ParentUser {
  final int id;
  final String username;
  final String email;
  final String fullName;
  final String phone;
  final String language;

  ParentUser({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.language,
  });

  factory ParentUser.fromJson(Map<String, dynamic> json) {
    return ParentUser(
      id: json['id'] as int,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      language: json['language'] as String? ?? 'tk',
    );
  }
}

class ChildProfile {
  final int id;
  final String name;
  final int? age;
  final String avatarColor;
  final String pairingCode;
  final bool isPaired;
  final bool isOnline;
  final double? lastLatitude;
  final double? lastLongitude;
  final double lastSpeedKmh;
  final int? batteryLevel;
  final bool isCharging;
  final DateTime? lastSeen;
  final int unreadAlertsCount;

  ChildProfile({
    required this.id,
    required this.name,
    this.age,
    required this.avatarColor,
    required this.pairingCode,
    required this.isPaired,
    required this.isOnline,
    this.lastLatitude,
    this.lastLongitude,
    required this.lastSpeedKmh,
    this.batteryLevel,
    required this.isCharging,
    this.lastSeen,
    required this.unreadAlertsCount,
  });

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    return ChildProfile(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      age: json['age'] as int?,
      avatarColor: json['avatar_color'] as String? ?? '#2563EB',
      pairingCode: json['pairing_code'] as String? ?? '',
      isPaired: json['is_paired'] as bool? ?? false,
      isOnline: json['is_online'] as bool? ?? false,
      lastLatitude: (json['last_latitude'] as num?)?.toDouble(),
      lastLongitude: (json['last_longitude'] as num?)?.toDouble(),
      lastSpeedKmh: (json['last_speed_kmh'] as num?)?.toDouble() ?? 0.0,
      batteryLevel: json['battery_level'] as int?,
      isCharging: json['is_charging'] as bool? ?? false,
      lastSeen: json['last_seen'] != null
          ? DateTime.tryParse(json['last_seen'] as String)
          : null,
      unreadAlertsCount: json['unread_alerts_count'] as int? ?? 0,
    );
  }

  ChildProfile copyWithLocation({
    required double latitude,
    required double longitude,
    double? speedKmh,
    int? batteryLevel,
    bool? isCharging,
    DateTime? lastSeen,
  }) {
    return ChildProfile(
      id: id,
      name: name,
      age: age,
      avatarColor: avatarColor,
      pairingCode: pairingCode,
      isPaired: true,
      isOnline: true,
      lastLatitude: latitude,
      lastLongitude: longitude,
      lastSpeedKmh: speedKmh ?? lastSpeedKmh,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isCharging: isCharging ?? this.isCharging,
      lastSeen: lastSeen ?? DateTime.now(),
      unreadAlertsCount: unreadAlertsCount,
    );
  }
}

class SafeZone {
  final int id;
  final int childId;
  final String name;
  final double centerLatitude;
  final double centerLongitude;
  final int radiusMeters;
  final bool notifyOnEnter;
  final bool notifyOnExit;
  final bool isActive;
  final bool? isChildInside;

  SafeZone({
    required this.id,
    required this.childId,
    required this.name,
    required this.centerLatitude,
    required this.centerLongitude,
    required this.radiusMeters,
    required this.notifyOnEnter,
    required this.notifyOnExit,
    required this.isActive,
    this.isChildInside,
  });

  factory SafeZone.fromJson(Map<String, dynamic> json) {
    return SafeZone(
      id: json['id'] as int,
      childId: json['child'] as int,
      name: json['name'] as String? ?? '',
      centerLatitude: (json['center_latitude'] as num).toDouble(),
      centerLongitude: (json['center_longitude'] as num).toDouble(),
      radiusMeters: json['radius_meters'] as int? ?? 150,
      notifyOnEnter: json['notify_on_enter'] as bool? ?? true,
      notifyOnExit: json['notify_on_exit'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
      isChildInside: json['is_child_inside'] as bool?,
    );
  }
}

class LocationPoint {
  final int id;
  final double latitude;
  final double longitude;
  final double speedKmh;
  final int? batteryLevel;
  final DateTime recordedAt;

  LocationPoint({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    this.batteryLevel,
    required this.recordedAt,
  });

  factory LocationPoint.fromJson(Map<String, dynamic> json) {
    return LocationPoint(
      id: json['id'] as int,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      speedKmh: (json['speed_kmh'] as num?)?.toDouble() ?? 0.0,
      batteryLevel: json['battery_level'] as int?,
      recordedAt:
          DateTime.tryParse(json['recorded_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class AlertItem {
  final int id;
  final int childId;
  final String childName;
  final String alertType;
  final String severity;
  final String titleEn;
  final String titleTk;
  final String messageEn;
  final String messageTk;
  final double? latitude;
  final double? longitude;
  final bool isRead;
  final DateTime createdAt;

  AlertItem({
    required this.id,
    required this.childId,
    required this.childName,
    required this.alertType,
    required this.severity,
    required this.titleEn,
    required this.titleTk,
    required this.messageEn,
    required this.messageTk,
    this.latitude,
    this.longitude,
    required this.isRead,
    required this.createdAt,
  });

  String titleFor(String lang) => lang == 'tk' ? titleTk : titleEn;
  String messageFor(String lang) => lang == 'tk' ? messageTk : messageEn;

  factory AlertItem.fromJson(Map<String, dynamic> json) {
    return AlertItem(
      id: json['id'] as int,
      childId: (json['child'] ?? json['child_id']) as int,
      childName: json['child_name'] as String? ?? '',
      alertType: json['alert_type'] as String? ?? 'INFO',
      severity: json['severity'] as String? ?? 'INFO',
      titleEn: json['title_en'] as String? ?? '',
      titleTk: json['title_tk'] as String? ?? '',
      messageEn: json['message_en'] as String? ?? '',
      messageTk: json['message_tk'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      isRead: json['is_read'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
