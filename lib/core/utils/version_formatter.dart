import 'package:meta/meta.dart';

import '../settings.dart';

const String _middleDot = '\u00B7';
const Duration _ictOffset = Duration(hours: 7);

final RegExp _forbiddenVersionPrefixPattern = RegExp(
  r'^(release|version|deploy|deployed|updated|build)\b',
  caseSensitive: false,
);

/// Pure Dart Rule 29 version normalizer.
///
/// Strips one optional leading `v`/`V` and rejects empty strings, line breaks,
/// or forbidden prefix labels (`Release`, `Version`, `Deploy`, `Deployed`,
/// `Updated`, `Build`).
String normalizeSupportVersion(String version) {
  final String trimmed = version.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(version, 'version', 'Version must not be empty.');
  }
  if (trimmed.contains('\n') || trimmed.contains('\r')) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not contain line breaks.',
    );
  }
  if (_forbiddenVersionPrefixPattern.hasMatch(trimmed)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  final String normalized = (trimmed.startsWith('v') || trimmed.startsWith('V'))
      ? trimmed.substring(1).trim()
      : trimmed;
  if (normalized.isEmpty) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must contain a version number after the v prefix.',
    );
  }
  if (_forbiddenVersionPrefixPattern.hasMatch(normalized)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  return normalized;
}

/// Formats [deployedAt] strictly in ICT (`Asia/Bangkok`, `UTC+07:00`) as
/// `YYYY-MM-DD HH:mm:ss ICT`.
String formatSupportIctTimestamp(DateTime deployedAt) {
  final DateTime ict = deployedAt.toUtc().add(_ictOffset);
  final String year = ict.year.toString().padLeft(4, '0');
  final String month = ict.month.toString().padLeft(2, '0');
  final String day = ict.day.toString().padLeft(2, '0');
  final String hour = ict.hour.toString().padLeft(2, '0');
  final String minute = ict.minute.toString().padLeft(2, '0');
  final String second = ict.second.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute:$second ICT';
}

/// Pure Dart Rule 29 single-line formatter:
/// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
String formatSupportVersionLine({
  required String version,
  required DateTime deployedAt,
}) {
  final String normalized = normalizeSupportVersion(version);
  return 'v$normalized $_middleDot ${formatSupportIctTimestamp(deployedAt)}';
}

/// Parses an RFC 3339 or ICT timestamp string into a UTC [DateTime].
DateTime parseDeployedAtTimestamp(
  String raw, {
  String fallbackIso = '2026-12-27T04:00:00+07:00',
}) {
  final String normalized = raw
      .trim()
      .replaceFirst(RegExp(r'\s+ICT$', caseSensitive: false), '+07:00')
      .replaceFirst(RegExp(r'\s+\+07$'), '+07:00');
  final DateTime? parsed = DateTime.tryParse(normalized);
  if (parsed != null) {
    return parsed.toUtc();
  }
  return DateTime.parse(fallbackIso).toUtc();
}

/// Machine-readable Rule 29 application version and deployment metadata.
@immutable
class AppVersionInfo {
  const AppVersionInfo({
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.packageName,
    required this.deployedAt,
    required this.deployedAtIso,
  });

  final String appName;
  final String version;
  final String buildNumber;
  final String packageName;
  final DateTime deployedAt;
  final String deployedAtIso;

  /// Canonical Rule 29 single-line display string:
  /// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
  String get formattedLabel => formatSupportVersionLine(
    version: version,
    deployedAt: deployedAt,
  );

  /// Parses Flutter `version.json` fields (`app_name`, `version`,
  /// `build_number`, `package_name`, `deployed_at`) with strict string typing.
  factory AppVersionInfo.fromJson(
    Map<String, dynamic> json, {
    required SupportsConfig fallbackConfig,
  }) {
    final String rawVersion =
        _asString(json['version']) ?? fallbackConfig.fallbackVersion;
    final String normalizedVersion = normalizeSupportVersion(rawVersion);
    final String buildNumber =
        _asString(json['build_number']) ?? fallbackConfig.fallbackBuildNumber;
    final String appName =
        _asString(json['app_name']) ?? fallbackConfig.appSlug;
    final String packageName =
        _asString(json['package_name']) ?? fallbackConfig.appSlug;
    final String rawDeployedAt =
        _asString(json['deployed_at']) ?? fallbackConfig.fallbackDeployedAtIso;
    final DateTime parsedDeployedAt = parseDeployedAtTimestamp(
      rawDeployedAt,
      fallbackIso: fallbackConfig.fallbackDeployedAtIso,
    );

    return AppVersionInfo(
      appName: appName,
      version: normalizedVersion,
      buildNumber: buildNumber,
      packageName: packageName,
      deployedAt: parsedDeployedAt,
      deployedAtIso: rawDeployedAt,
    );
  }

  /// Creates fallback metadata from compile-time configuration.
  factory AppVersionInfo.fallback([
    SupportsConfig config = defaultSupportsConfig,
  ]) {
    final DateTime parsed = parseDeployedAtTimestamp(
      config.fallbackDeployedAtIso,
      fallbackIso: '2026-12-27T04:00:00+07:00',
    );
    return AppVersionInfo(
      appName: config.appSlug,
      version: normalizeSupportVersion(config.fallbackVersion),
      buildNumber: config.fallbackBuildNumber,
      packageName: config.appSlug,
      deployedAt: parsed,
      deployedAtIso: config.fallbackDeployedAtIso,
    );
  }

  Map<String, String> toJson() => <String, String>{
    'app_name': appName,
    'version': version,
    'build_number': buildNumber,
    'package_name': packageName,
    'deployed_at': deployedAtIso,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AppVersionInfo &&
        other.appName == appName &&
        other.version == version &&
        other.buildNumber == buildNumber &&
        other.packageName == packageName &&
        other.deployedAt.isAtSameMomentAs(deployedAt) &&
        other.deployedAtIso == deployedAtIso;
  }

  @override
  int get hashCode => Object.hash(
    appName,
    version,
    buildNumber,
    packageName,
    deployedAt.toUtc(),
    deployedAtIso,
  );

  static String? _asString(dynamic value) {
    if (value == null) {
      return null;
    }
    final String text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}
