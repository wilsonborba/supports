import 'dart:convert';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../logs.dart';
import '../settings.dart';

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
  String get formattedLabel => formatAsodyaVersionLabel(
    version: version,
    deployedAt: deployedAt,
  );

  /// Parses Flutter `version.json` fields (`app_name`, `version`,
  /// `build_number`, `package_name`, `deployed_at`) with strict string typing.
  factory AppVersionInfo.fromJson(
    Map<String, dynamic> json, {
    required SupportsConfig fallbackConfig,
  }) {
    final String rawVersion = _asString(json['version']) ??
        fallbackConfig.fallbackVersion;
    final String normalizedVersion = normalizeAsodyaVersion(rawVersion);
    final String buildNumber = _asString(json['build_number']) ??
        fallbackConfig.fallbackBuildNumber;
    final String appName = _asString(json['app_name']) ??
        fallbackConfig.appSlug;
    final String packageName = _asString(json['package_name']) ??
        fallbackConfig.appSlug;
    final String rawDeployedAt = _asString(json['deployed_at']) ??
        fallbackConfig.fallbackDeployedAtIso;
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
  factory AppVersionInfo.fallback([SupportsConfig config = defaultSupportsConfig]) {
    final DateTime parsed = parseDeployedAtTimestamp(
      config.fallbackDeployedAtIso,
      fallbackIso: '2026-12-27T04:00:00+07:00',
    );
    return AppVersionInfo(
      appName: config.appSlug,
      version: normalizeAsodyaVersion(config.fallbackVersion),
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

/// Formats canonical single-line Rule 29 display text:
/// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
String formatSupportVersionLine({
  required String version,
  required DateTime deployedAt,
}) {
  return formatAsodyaVersionLabel(version: version, deployedAt: deployedAt);
}

/// Loads `version.json` from the deployment base URL per Rule 29.
class VersionLoader {
  VersionLoader({
    http.Client? client,
    SupportsConfig config = defaultSupportsConfig,
    Uri Function()? baseUriResolver,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _config = config,
       _baseUriResolver = baseUriResolver ?? _defaultBaseUri;

  final http.Client _client;
  final bool _ownsClient;
  final SupportsConfig _config;
  final Uri Function() _baseUriResolver;

  static Uri _defaultBaseUri() => Uri.base;

  /// Resolves the `version.json` URI relative to the deployment origin.
  Uri resolveVersionUri([Uri? baseUri]) {
    final Uri origin = baseUri ?? _baseUriResolver();
    if (origin.hasScheme && (origin.scheme == 'http' || origin.scheme == 'https')) {
      return origin.resolve(_config.versionJsonPath);
    }
    return _config.supportsPortalUri.resolve(_config.versionJsonPath);
  }

  /// Fetches and parses `version.json`, falling back safely when unavailable.
  Future<AppVersionInfo> load({Uri? versionUri}) async {
    final Uri target = versionUri ?? resolveVersionUri();
    try {
      final http.Response response = await _client
          .get(
            target,
            headers: const <String, String>{
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        logWarning(
          'version_loader',
          'version.json returned HTTP ${response.statusCode}; using fallback.',
        );
        return AppVersionInfo.fallback(_config);
      }
      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        logWarning(
          'version_loader',
          'version.json payload is not a JSON object; using fallback.',
        );
        return AppVersionInfo.fallback(_config);
      }
      return AppVersionInfo.fromJson(
        Map<String, dynamic>.from(decoded),
        fallbackConfig: _config,
      );
    } catch (error) {
      logWarning(
        'version_loader',
        'Failed to load version.json ($error); using fallback.',
      );
      return AppVersionInfo.fallback(_config);
    }
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
