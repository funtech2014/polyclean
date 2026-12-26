import '../../core/utils/date_utils.dart';

/// Model representing a user (student, staff, or admin).
class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String matricOrStaffId;
  final String? department;
  final String role;
  final String? photoUrl;
  final String? gender;
  final bool isActive;
  final String? fcmToken;
  final DateTime? lastSeenAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  // PolyClean Daily Reminder & Location Fields
  final bool dailyRemindersOn;
  final String? lastRemindedOn;
  final bool backgroundLocationGranted;
  final double? lastLocationAccuracy;
  final double? lastLat;
  final double? lastLng;
  final DateTime? lastLocationAt;
  final bool locationOptIn;
  final String? campusId;
  final bool campusSetManually;
  final List<String>? fcmTokens;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.matricOrStaffId,
    this.department,
    required this.role,
    this.photoUrl,
    this.gender,
    this.isActive = true,
    this.fcmToken,
    this.lastSeenAt,
    required this.createdAt,
    this.updatedAt,
    this.dailyRemindersOn = true,
    this.lastRemindedOn,
    this.backgroundLocationGranted = false,
    this.lastLocationAccuracy,
    this.lastLat,
    this.lastLng,
    this.lastLocationAt,
    this.locationOptIn = false,
    this.campusId,
    this.campusSetManually = false,
    this.fcmTokens,
  });

  /// Factory constructor to create a UserModel from a Firestore map.
  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: id,
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      matricOrStaffId: map['matricOrStaffId'] ?? '',
      department: map['department'],
      role: map['role'] ?? 'user',
      photoUrl: map['photoUrl'],
      gender: map['gender'],
      isActive: map['isActive'] ?? true,
      fcmToken: map['fcmToken'],
      lastSeenAt: AppDateUtils.parseDateTime(map['lastSeenAt']),
      createdAt: AppDateUtils.parseDateTime(map['createdAt']) ?? DateTime.now(),
      updatedAt: AppDateUtils.parseDateTime(map['updatedAt']),
      dailyRemindersOn: map['dailyRemindersOn'] ?? true,
      lastRemindedOn: map['lastRemindedOn'],
      backgroundLocationGranted: map['backgroundLocationGranted'] ?? false,
      lastLocationAccuracy: (map['lastLocationAccuracy'] as num?)?.toDouble(),
      lastLat: (map['lastLat'] as num?)?.toDouble(),
      lastLng: (map['lastLng'] as num?)?.toDouble(),
      lastLocationAt: AppDateUtils.parseDateTime(map['lastLocationAt']),
      locationOptIn: map['locationOptIn'] ?? false,
      campusId: map['campusId'],
      campusSetManually: map['campusSetManually'] ?? false,
      fcmTokens: map['fcmTokens'] != null
          ? List<String>.from(map['fcmTokens'])
          : null,
    );
  }

  /// Converts the UserModel instance to a map for Firestore.
  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'matricOrStaffId': matricOrStaffId,
      'department': department,
      'role': role,
      'photoUrl': photoUrl,
      'gender': gender,
      'isActive': isActive,
      'fcmToken': fcmToken,
      'lastSeenAt': lastSeenAt != null
          ? AppDateUtils.toTimestamp(lastSeenAt)
          : null,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
      'updatedAt': updatedAt != null
          ? AppDateUtils.toTimestamp(updatedAt)
          : null,
      'dailyRemindersOn': dailyRemindersOn,
      'lastRemindedOn': lastRemindedOn,
      'backgroundLocationGranted': backgroundLocationGranted,
      'lastLocationAccuracy': lastLocationAccuracy,
      'lastLat': lastLat,
      'lastLng': lastLng,
      'lastLocationAt': lastLocationAt != null
          ? AppDateUtils.toTimestamp(lastLocationAt)
          : null,
      'locationOptIn': locationOptIn,
      'campusId': campusId,
      'campusSetManually': campusSetManually,
      'fcmTokens': fcmTokens,
    };
  }

  /// Creates a copy of the UserModel with replaced fields.
  UserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phone,
    String? matricOrStaffId,
    String? department,
    String? role,
    String? photoUrl,
    String? gender,
    bool? isActive,
    String? fcmToken,
    DateTime? lastSeenAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? dailyRemindersOn,
    String? lastRemindedOn,
    bool? backgroundLocationGranted,
    double? lastLocationAccuracy,
    double? lastLat,
    double? lastLng,
    DateTime? lastLocationAt,
    bool? locationOptIn,
    String? campusId,
    bool? campusSetManually,
    List<String>? fcmTokens,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      matricOrStaffId: matricOrStaffId ?? this.matricOrStaffId,
      department: department ?? this.department,
      role: role ?? this.role,
      photoUrl: photoUrl ?? this.photoUrl,
      gender: gender ?? this.gender,
      isActive: isActive ?? this.isActive,
      fcmToken: fcmToken ?? this.fcmToken,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      dailyRemindersOn: dailyRemindersOn ?? this.dailyRemindersOn,
      lastRemindedOn: lastRemindedOn ?? this.lastRemindedOn,
      backgroundLocationGranted:
          backgroundLocationGranted ?? this.backgroundLocationGranted,
      lastLocationAccuracy: lastLocationAccuracy ?? this.lastLocationAccuracy,
      lastLat: lastLat ?? this.lastLat,
      lastLng: lastLng ?? this.lastLng,
      lastLocationAt: lastLocationAt ?? this.lastLocationAt,
      locationOptIn: locationOptIn ?? this.locationOptIn,
      campusId: campusId ?? this.campusId,
      campusSetManually: campusSetManually ?? this.campusSetManually,
      fcmTokens: fcmTokens ?? this.fcmTokens,
    );
  }
}
