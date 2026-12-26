import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/core/settings.dart';
import 'package:supports/core/utils/version_formatter.dart';
import 'package:supports/dal/remote/version_loader.dart';

void main() {
  group('Pure Dart Rule 29 version_formatter', () {
    test('formats single-line ICT label from UTC DateTime', () {
      final String formatted = formatSupportVersionLine(
        version: 'v0.3.0',
        deployedAt: DateTime.utc(2026, 12, 15, 11, 40, 28),
      );
      expect(formatted, 'v0.3.0 \u00B7 2026-12-15 18:40:28 ICT');
    });

    test('rejects forbidden prefix labels and line breaks', () {
      expect(() => normalizeSupportVersion('Release 1.0.0'), throwsArgumentError);
      expect(() => normalizeSupportVersion('Version 1.0.0'), throwsArgumentError);
      expect(() => normalizeSupportVersion('Build 1.0.0'), throwsArgumentError);
      expect(() => normalizeSupportVersion('1.0.0\n2.0.0'), throwsArgumentError);
      expect(() => normalizeSupportVersion(''), throwsArgumentError);
    });
  });

  group('DAL VersionLoader', () {
    test('loads version.json and formats single-line ICT label', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.toString(), 'https://supports.asodya.com/version.json');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'app_name': 'supports',
            'version': '0.2.1',
            'build_number': '12',
            'package_name': 'supports',
            'deployed_at': '2026-12-27T01:30:45Z',
          }),
          200,
        );
      });

      final VersionLoader loader = VersionLoader(
        client: client,
        baseUriResolver: () => Uri.parse('https://supports.asodya.com/?app=tasks'),
      );

      final AppVersionInfo info = await loader.load();

      expect(info.appName, 'supports');
      expect(info.version, '0.2.1');
      expect(info.buildNumber, '12');
      expect(info.packageName, 'supports');
      expect(info.formattedLabel, 'v0.2.1 \u00B7 2026-12-27 08:30:45 ICT');
      expect(info.formattedLabel.contains('\n'), isFalse);
    });

    test('falls back cleanly when version.json returns HTTP 404', () async {
      final MockClient client = MockClient(
        (_) async => http.Response('Not Found', 404),
      );
      const SupportsConfig config = SupportsConfig(
        fallbackVersion: '0.1.0',
        fallbackBuildNumber: '1',
        fallbackDeployedAtIso: '2026-12-27T04:00:00+07:00',
      );
      final VersionLoader loader = VersionLoader(
        client: client,
        config: config,
        baseUriResolver: () => Uri.parse('https://supports.asodya.com/'),
      );

      final AppVersionInfo info = await loader.load();

      expect(info.version, '0.1.0');
      expect(info.buildNumber, '1');
      expect(info.formattedLabel, 'v0.1.0 \u00B7 2026-12-27 04:00:00 ICT');
    });

    test('committed web/version.json satisfies Rule 29 string fields and format', () {
      final File file = File('web/version.json');
      expect(file.existsSync(), isTrue);

      final Map<String, dynamic> decoded =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

      expect(decoded['app_name'], isA<String>());
      expect(decoded['version'], isA<String>());
      expect(decoded['build_number'], isA<String>());
      expect(decoded['package_name'], isA<String>());
      expect(decoded['deployed_at'], isA<String>());

      final AppVersionInfo info = AppVersionInfo.fromJson(
        decoded,
        fallbackConfig: defaultSupportsConfig,
      );
      expect(
        RegExp(r'^v[0-9]+\.[0-9]+\.[0-9]+ \u00B7 [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2} ICT$')
            .hasMatch(info.formattedLabel),
        isTrue,
      );
    });
  });
}
