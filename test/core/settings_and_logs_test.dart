import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supports/core/i18n/supports_strings.dart';
import 'package:supports/core/logs.dart';
import 'package:supports/core/settings.dart';

void main() {
  group('SupportsConfig and Logs', () {
    test('exposes canonical Asodya production portal URLs', () {
      const SupportsConfig config = SupportsConfig(developmentMode: false);

      expect(config.apiBaseUrl, 'https://api.asodya.com');
      expect(config.supportsBaseUrl, 'https://supports.asodya.com');
      expect(config.reportsBaseUrl, 'https://reports.asodya.com');
      expect(config.profileBaseUrl, 'https://profile.asodya.com');
      expect(config.asodyaBaseUrl, 'https://asodya.com');
      expect(config.appSlug, 'supports');
      expect(config.appDisplayName, 'Supports');
    });

    test('builds avatar URI strictly under /user/avatar/v1/{user_uuid_id}', () {
      const SupportsConfig config = SupportsConfig();
      final Uri uri = config.avatarUri('user-uuid-123');

      expect(
        uri.toString(),
        'https://api.asodya.com/user/avatar/v1/user-uuid-123',
      );
      expect(uri.path.contains('/apps/profile/'), isFalse);
    });

    test('builds authenticated attachment download URI cleanly', () {
      const SupportsConfig config = SupportsConfig();
      final Uri uri = config.attachmentDownloadUri('att-ref-99');

      expect(
        uri.toString(),
        'https://api.asodya.com/apps/support/v1/attachments/att-ref-99',
      );
    });

    test('logger hides debug in production and emits RFC 3339 lines in dev', () {
      final List<String> prodLines = <String>[];
      final SupportsLogger prodLogger = SupportsLogger(
        developmentMode: false,
        sink: prodLines.add,
        clock: () => DateTime.utc(2026, 12, 27, 4, 0, 0),
      );
      prodLogger.debug('core', 'hidden');
      prodLogger.info('core', 'visible');

      expect(prodLines, hasLength(1));
      expect(
        prodLines.first,
        '2026-12-27T04:00:00.000Z [INFO] [supports] [core] visible',
      );

      final List<String> devLines = <String>[];
      final SupportsLogger devLogger = SupportsLogger(
        developmentMode: true,
        sink: devLines.add,
        clock: () => DateTime.utc(2026, 12, 27, 4, 0, 0),
      );
      devLogger.debug('dal', 'trace');
      expect(devLines, hasLength(1));
      expect(devLines.first, contains('[DEBUG] [supports] [dal] trace'));
    });

    test('web/manifest.json locks Supports name and zero orange brand color', () {
      final File manifestFile = File('web/manifest.json');
      expect(manifestFile.existsSync(), isTrue);
      final Map<String, dynamic> manifest =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;

      expect(manifest['name'], 'Supports');
      expect(manifest['short_name'], 'Supports');
      expect((manifest['name'] as String).startsWith('Asodya '), isFalse);
      expect(manifest['theme_color'], '#8C52FF');
      expect(manifest['background_color'], '#0B0C10');
    });

    test('SupportsStrings exposes complete EN/PT/TH translations and locale normalization', () {
      expect(SupportsLanguage.fromCode(null), SupportsLanguage.en);
      expect(SupportsLanguage.fromCode('pt-BR'), SupportsLanguage.pt);
      expect(SupportsLanguage.fromCode('th_TH'), SupportsLanguage.th);

      final SupportsStrings en = SupportsStrings.of(SupportsLanguage.en);
      final SupportsStrings pt = SupportsStrings.of(SupportsLanguage.pt);
      final SupportsStrings th = SupportsStrings.of(SupportsLanguage.th);

      expect(en.authGateSignIn, 'Sign In');
      expect(pt.authGateSignIn, 'Entrar');
      expect(th.authGateSignIn, 'เข้าสู่ระบบ');

      expect(en.overviewTitle, isNot(pt.overviewTitle));
      expect(pt.overviewTitle, isNot(th.overviewTitle));
      expect(en.createTicketTitle, isNot(pt.createTicketTitle));
      expect(pt.createTicketTitle, isNot(th.createTicketTitle));
      expect(en.prefilledAppNotice('Tasks'), contains('Tasks'));
      expect(pt.prefilledAppNotice('Tasks'), contains('Tasks'));
      expect(th.prefilledAppNotice('Tasks'), contains('Tasks'));
    });

    test('uses zero opaque JPG assets and keeps all scene assets as transparent WebP under lib/', () {
      expect(Directory('assets').existsSync(), isFalse);
      final Directory scenesDir = Directory(
        'lib/presentation/frontend/assets/scenes',
      );
      expect(scenesDir.existsSync(), isTrue);
      final List<String> fileNames = scenesDir
          .listSync(recursive: true)
          .whereType<File>()
          .map((File f) => f.path.toLowerCase())
          .toList();
      expect(
        fileNames.any(
          (String p) => p.endsWith('.jpg') || p.endsWith('.jpeg'),
        ),
        isFalse,
      );
      expect(
        fileNames.any((String p) => p.endsWith('c1_08_support_robot_light.webp')),
        isTrue,
      );
      expect(
        fileNames.any((String p) => p.endsWith('c1_08_support_robot_dark.webp')),
        isTrue,
      );
    });
  });
}
