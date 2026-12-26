import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/version_formatter.dart';

/// Remote DAL loader for deployment `version.json` per Rule 29.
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
    if (origin.hasScheme &&
        (origin.scheme == 'http' || origin.scheme == 'https')) {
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
