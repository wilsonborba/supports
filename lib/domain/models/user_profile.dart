import 'package:meta/meta.dart';

import '../../core/settings.dart';
import '../../core/utils/collection_equals.dart';

/// Pure Dart representation of the user's shared Asodya theme preference.
enum UserThemePreference {
  system('system'),
  light('light'),
  dark('dark');

  const UserThemePreference(this.apiValue);

  final String apiValue;

  static UserThemePreference parse(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'light':
        return UserThemePreference.light;
      case 'dark':
        return UserThemePreference.dark;
      default:
        return UserThemePreference.system;
    }
  }
}

/// Connected application activity summary returned by `GET /user/profile/v1/`.
@immutable
class ConnectedAppSummary {
  const ConnectedAppSummary({
    required this.appId,
    required this.name,
    required this.isActive,
    this.origin,
    this.hasActivity = false,
    this.sessionCount = 0,
    this.lastSeenAt,
  });

  final String appId;
  final String name;
  final bool isActive;
  final String? origin;
  final bool hasActivity;
  final int sessionCount;
  final DateTime? lastSeenAt;

  factory ConnectedAppSummary.fromJson(Map<String, dynamic> json) {
    return ConnectedAppSummary(
      appId: (json['app_id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      isActive: json['is_active'] as bool? ?? false,
      origin: json['origin'] as String?,
      hasActivity: json['has_activity'] as bool? ?? false,
      sessionCount: (json['session_count'] as num?)?.toInt() ?? 0,
      lastSeenAt: _parseOptionalDateTime(json['last_seen_at']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'app_id': appId,
    'name': name,
    'is_active': isActive,
    'origin': origin,
    'has_activity': hasActivity,
    'session_count': sessionCount,
    'last_seen_at': lastSeenAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ConnectedAppSummary &&
        other.appId == appId &&
        other.name == name &&
        other.isActive == isActive &&
        other.origin == origin &&
        other.hasActivity == hasActivity &&
        other.sessionCount == sessionCount &&
        other.lastSeenAt == lastSeenAt;
  }

  @override
  int get hashCode => Object.hash(
    appId,
    name,
    isActive,
    origin,
    hasActivity,
    sessionCount,
    lastSeenAt,
  );
}

/// Immutable user profile model matching `GET /user/profile/v1/` in `api_for_apps`.
@immutable
class UserProfile {
  UserProfile({
    required this.userUuidId,
    required this.email,
    this.username,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.accessLevel = 0,
    this.isActive = true,
    this.lastLogin,
    this.dateJoined,
    this.avatarReference,
    this.avatarUrl,
    this.bio,
    this.addressLine,
    this.city,
    this.stateRegion,
    this.postalCode,
    this.countryCode,
    this.timezone,
    this.locale,
    this.themeModePreference = 'system',
    this.minimal3dMode = false,
    this.updatedAt,
    List<ConnectedAppSummary> connectedApps = const <ConnectedAppSummary>[],
  }) : connectedApps = List<ConnectedAppSummary>.unmodifiable(connectedApps);

  final String userUuidId;
  final String email;
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final int accessLevel;
  final bool isActive;
  final DateTime? lastLogin;
  final DateTime? dateJoined;
  final String? avatarReference;
  final String? avatarUrl;
  final String? bio;
  final String? addressLine;
  final String? city;
  final String? stateRegion;
  final String? postalCode;
  final String? countryCode;
  final String? timezone;
  final String? locale;
  final String themeModePreference;
  final bool minimal3dMode;
  final DateTime? updatedAt;
  final List<ConnectedAppSummary> connectedApps;

  bool get isAdmin => accessLevel == 1;

  bool get hasAvatar =>
      (avatarReference != null && avatarReference!.trim().isNotEmpty) ||
      (avatarUrl != null && avatarUrl!.trim().isNotEmpty);

  /// Pure Dart theme preference derived from `theme_mode`.
  UserThemePreference get themePreference =>
      UserThemePreference.parse(themeModePreference);

  /// Best human-readable display name for UI headers and avatar menus.
  String get displayName {
    final String full = <String>[
      if (firstName != null && firstName!.trim().isNotEmpty) firstName!.trim(),
      if (lastName != null && lastName!.trim().isNotEmpty) lastName!.trim(),
    ].join(' ');
    if (full.isNotEmpty) {
      return full;
    }
    if (username != null && username!.trim().isNotEmpty) {
      return username!.trim();
    }
    return email;
  }

  /// Up to two uppercase initials for avatar fallback rendering.
  String get initials {
    final List<String> tokens = displayName
        .split(RegExp(r'[\s@._-]+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return 'U';
    }
    if (tokens.length == 1) {
      return tokens.first.substring(0, 1).toUpperCase();
    }
    return '${tokens.first[0]}${tokens[1][0]}'.toUpperCase();
  }

  /// Resolves the absolute avatar image URI strictly under
  /// `/user/avatar/v1/{user_uuid_id}`.
  Uri? resolvedAvatarUri([SupportsConfig config = defaultSupportsConfig]) {
    if (!hasAvatar || userUuidId.trim().isEmpty) {
      return null;
    }
    final String? raw = avatarUrl?.trim();
    if (raw != null && raw.isNotEmpty) {
      if (raw.startsWith('/user/avatar/v1/')) {
        return config.apiUri(raw);
      }
      final Uri? parsed = Uri.tryParse(raw);
      if (parsed != null &&
          parsed.hasScheme &&
          parsed.path.startsWith('/user/avatar/v1/')) {
        return parsed;
      }
    }
    return config.avatarUri(userUuidId);
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final List<ConnectedAppSummary> apps = <ConnectedAppSummary>[];
    final dynamic rawApps = json['connected_apps'];
    if (rawApps is List) {
      for (final dynamic item in rawApps) {
        if (item is Map) {
          apps.add(
            ConnectedAppSummary.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return UserProfile(
      userUuidId: (json['user_uuid_id'] as String? ?? '').trim(),
      email: (json['email'] as String? ?? '').trim(),
      username: json['username'] as String?,
      firstName: json['first_name'] as String?,
      lastName: json['last_name'] as String?,
      phoneNumber: json['phone_number'] as String?,
      accessLevel: (json['access_level'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      lastLogin: _parseOptionalDateTime(json['last_login']),
      dateJoined: _parseOptionalDateTime(json['date_joined']),
      avatarReference: json['avatar_reference'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      addressLine: json['address_line'] as String?,
      city: json['city'] as String?,
      stateRegion: json['state_region'] as String?,
      postalCode: json['postal_code'] as String?,
      countryCode: json['country_code'] as String?,
      timezone: json['timezone'] as String?,
      locale: json['locale'] as String?,
      themeModePreference:
          (json['theme_mode'] as String? ?? 'system').trim().toLowerCase(),
      minimal3dMode: json['minimal_3d_mode'] as bool? ?? false,
      updatedAt: _parseOptionalDateTime(json['updated_at']),
      connectedApps: apps,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'user_uuid_id': userUuidId,
    'email': email,
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'phone_number': phoneNumber,
    'access_level': accessLevel,
    'is_active': isActive,
    'last_login': lastLogin?.toUtc().toIso8601String(),
    'date_joined': dateJoined?.toUtc().toIso8601String(),
    'avatar_reference': avatarReference,
    'avatar_url': avatarUrl,
    'bio': bio,
    'address_line': addressLine,
    'city': city,
    'state_region': stateRegion,
    'postal_code': postalCode,
    'country_code': countryCode,
    'timezone': timezone,
    'locale': locale,
    'theme_mode': themeModePreference,
    'minimal_3d_mode': minimal3dMode,
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'connected_apps': connectedApps.map((ConnectedAppSummary e) => e.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is UserProfile &&
        other.userUuidId == userUuidId &&
        other.email == email &&
        other.username == username &&
        other.firstName == firstName &&
        other.lastName == lastName &&
        other.phoneNumber == phoneNumber &&
        other.accessLevel == accessLevel &&
        other.isActive == isActive &&
        other.lastLogin == lastLogin &&
        other.dateJoined == dateJoined &&
        other.avatarReference == avatarReference &&
        other.avatarUrl == avatarUrl &&
        other.bio == bio &&
        other.addressLine == addressLine &&
        other.city == city &&
        other.stateRegion == stateRegion &&
        other.postalCode == postalCode &&
        other.countryCode == countryCode &&
        other.timezone == timezone &&
        other.locale == locale &&
        other.themeModePreference == themeModePreference &&
        other.minimal3dMode == minimal3dMode &&
        other.updatedAt == updatedAt &&
        listsEqual(other.connectedApps, connectedApps);
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    userUuidId,
    email,
    username,
    firstName,
    lastName,
    phoneNumber,
    accessLevel,
    isActive,
    lastLogin,
    dateJoined,
    avatarReference,
    avatarUrl,
    bio,
    addressLine,
    city,
    stateRegion,
    postalCode,
    countryCode,
    timezone,
    locale,
    themeModePreference,
    minimal3dMode,
    updatedAt,
    Object.hashAll(connectedApps),
  ]);
}

DateTime? _parseOptionalDateTime(dynamic raw) {
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is String && raw.trim().isNotEmpty) {
    return DateTime.tryParse(raw.trim())?.toUtc();
  }
  return null;
}
