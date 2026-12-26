import 'package:asodya_ui/domain/models/asodya_app_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supports/domain/models/support_enums.dart';
import 'package:supports/domain/models/support_prefill.dart';
import 'package:supports/domain/services/support_prefill_parser.dart';

void main() {
  group('SupportPrefillParser', () {
    test('parses ?app=tasks and optional metadata query parameters', () {
      final Uri uri = Uri.parse(
        'https://supports.asodya.com/?app=Tasks&subject=Sync+issue&category=bug&priority=high',
      );

      final SupportPrefill prefill = SupportPrefillParser.parseUri(uri);

      expect(prefill.hasPrefill, isTrue);
      expect(prefill.sourceApp, 'tasks');
      expect(prefill.knownAppId, AsodyaAppId.tasks);
      expect(prefill.sourceAppDisplayName, 'Tasks');
      expect(prefill.subject, 'Sync issue');
      expect(prefill.category, SupportCategory.bug);
      expect(prefill.priority, SupportPriority.high);
    });

    test('maps canonical aliases to catalog slugs', () {
      expect(
        SupportPrefillParser.parseUri(
          Uri.parse('https://supports.asodya.com/?app=oryza-elo'),
        ).sourceApp,
        'oryzelo',
      );
      expect(
        SupportPrefillParser.parseUri(
          Uri.parse('https://supports.asodya.com/?app=asodya-domain'),
        ).sourceApp,
        'domain',
      );
    });

    test('rejects invalid or unsafe app slugs', () {
      expect(SupportPrefillParser.normalizeAppSlug('a'), isNull);
      expect(SupportPrefillParser.normalizeAppSlug('../admin'), isNull);
      expect(SupportPrefillParser.normalizeAppSlug('app with spaces'), isNull);
      expect(SupportPrefillParser.normalizeAppSlug('x' * 65), isNull);
    });

    test('supports fragment query fallback and JSON round-trip', () {
      final Uri uri = Uri.parse(
        'https://supports.asodya.com/#/?app=cortex&category=feature&priority=urgent',
      );

      final SupportPrefill parsed = SupportPrefillParser.parseUri(uri);
      final SupportPrefill restored = SupportPrefill.fromJson(parsed.toJson());

      expect(restored, parsed);
      expect(restored.sourceApp, 'cortex');
      expect(restored.category, SupportCategory.feature);
      expect(restored.priority, SupportPriority.urgent);
      expect(restored.toQueryParameters(), <String, String>{
        'app': 'cortex',
        'category': 'feature',
        'priority': 'urgent',
      });
    });

    test('strips control characters and bounds subject length to 200', () {
      final String raw = 'Hello\nWorld\t${'x' * 250}';
      final String? normalized = SupportPrefillParser.normalizeSubject(raw);

      expect(normalized, isNotNull);
      expect(normalized!.length, lessThanOrEqualTo(200));
      expect(normalized.contains('\n'), isFalse);
    });
  });
}
