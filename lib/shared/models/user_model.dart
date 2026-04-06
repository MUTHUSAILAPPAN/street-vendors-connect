import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  resident,
  vendor,
}

extension UserRoleX on UserRole {
  String get value {
    switch (this) {
      case UserRole.resident:
        return 'resident';
      case UserRole.vendor:
        return 'vendor';
    }
  }

  String get label {
    switch (this) {
      case UserRole.resident:
        return 'Resident';
      case UserRole.vendor:
        return 'Street Vendor';
    }
  }

  static UserRole fromValue(String? value) {
    if (value == UserRole.vendor.value) {
      return UserRole.vendor;
    }
    if (value == 'customer') {
      return UserRole.resident;
    }
    return UserRole.resident;
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.phone,
    required this.role,
    required this.createdAt,
    required this.profileCompleted,
    this.displayName,
    this.lastLoginAt,
    this.residentProfile,
    this.vendorProfile,
  });

  final String id;
  final String phone;
  final String? displayName;
  final UserRole role;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
  final bool profileCompleted;
  final Map<String, dynamic>? residentProfile;
  final Map<String, dynamic>? vendorProfile;

  factory UserModel.fromMap(String id, Map<String, dynamic> data) {
    return UserModel(
      id: id,
      phone: (data['phone'] as String?) ?? '',
      displayName: data['displayName'] as String?,
      role: UserRoleX.fromValue(data['role'] as String?),
      createdAt: _parseDate(data['createdAt']),
      lastLoginAt: _parseDate(data['lastLoginAt']),
      profileCompleted: (data['profileCompleted'] as bool?) ?? false,
      residentProfile: (data['residentProfile'] as Map?)?.cast<String, dynamic>(),
      vendorProfile: (data['vendorProfile'] as Map?)?.cast<String, dynamic>(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'phone': phone,
      'displayName': displayName,
      'role': role.value,
      'createdAt': createdAt,
      'lastLoginAt': lastLoginAt,
      'profileCompleted': profileCompleted,
      'residentProfile': residentProfile,
      'vendorProfile': vendorProfile,
    };
  }

  UserModel copyWith({
    String? id,
    String? phone,
    String? displayName,
    UserRole? role,
    DateTime? createdAt,
    DateTime? lastLoginAt,
    bool? profileCompleted,
    Map<String, dynamic>? residentProfile,
    Map<String, dynamic>? vendorProfile,
  }) {
    return UserModel(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      residentProfile: residentProfile ?? this.residentProfile,
      vendorProfile: vendorProfile ?? this.vendorProfile,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is DateTime) {
      return value;
    }
    if (value is Timestamp) {
      return value.toDate();
    }
    return null;
  }
}
