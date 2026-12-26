import 'dart:io';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reports_view/reports_view.dart';
import 'package:supports/core/utils/observable_controller.dart';
import 'package:supports/presentation/frontend/handlers/observable_listenable.dart';
import 'package:supports/presentation/frontend/handlers/support_app_catalog.dart';
import 'package:supports/presentation/frontend/handlers/support_reports_adapter.dart';

class _TestObservable extends SupportsObservable {}

void main() {
  group('Canonical DDD purity and presentation guards', () {
    test('lib/core/ and lib/domain/ stay 100% pure Dart with zero UI or http imports', () {
      final List<String> forbiddenPrefixes = <String>[
        'package:flutter/',
        'package:asodya_ui/',
        'package:reports_view/',
        'package:http/',
      ];

      final List<Directory> directories = <Directory>[
        Directory('lib/core'),
        Directory('lib/domain'),
      ];

      for (final Directory dir in directories) {
        expect(dir.existsSync(), isTrue);
        for (final FileSystemEntity entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) {
            continue;
          }
          final String source = entity.readAsStringSync();
          for (final String forbidden in forbiddenPrefixes) {
            expect(
              source.contains("import '$forbidden") ||
                  source.contains('import "$forbidden'),
              isFalse,
              reason: '${entity.path} must not import $forbidden',
            );
          }
        }
      }
    });

    test('ObservableListenable implements value equality to prevent listener churn', () {
      final _TestObservable obsA = _TestObservable();
      final _TestObservable obsB = _TestObservable();

      final ObservableListenable w1 = ObservableListenable(obsA);
      final ObservableListenable w2 = ObservableListenable(obsA);
      final ObservableListenable w3 = ObservableListenable(obsB);

      expect(w1, equals(w2));
      expect(w1.hashCode, equals(w2.hashCode));
      expect(w1, isNot(equals(w3)));
    });

    test('SupportReportsAdapter builds Asodya ReportPalette with zero Orange in series', () {
      const Set<int> orangeHexValues = <int>{
        0xFFFF9100,
        0xFFD95B00,
        0xFFF97316,
        0xFFEA580C,
      };
      for (final AsodyaColorTokens tokens in <AsodyaColorTokens>[
        AsodyaColors.darkTokens,
        AsodyaColors.lightTokens,
      ]) {
        final ReportPalette palette = SupportReportsAdapter.buildReportPalette(
          tokens,
        );
        expect(palette.series, hasLength(ReportPalette.slots));
        for (final Color c in palette.series) {
          expect(orangeHexValues.contains(c.toARGB32()), isFalse);
        }
      }
    });

    test('SupportAppCatalog maps known aliases and custom slugs cleanly', () {
      expect(SupportAppCatalog.resolveAppId('tasks'), AsodyaAppId.tasks);
      expect(SupportAppCatalog.resolveAppId('domain'), AsodyaAppId.asodya);
      expect(SupportAppCatalog.resolveAppId('oryza-elo'), AsodyaAppId.oryzelo);
      expect(SupportAppCatalog.resolveAppId('unknown_app'), isNull);
      expect(
        SupportAppCatalog.optionsIncluding(<String>['custom_tool'])
            .any((SupportAppOption o) => o.slug == 'custom_tool'),
        isTrue,
      );
    });
  });
}
