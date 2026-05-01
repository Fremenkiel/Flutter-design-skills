import 'package:flutter_design_mcp/support/brief_parser.dart';
import 'package:test/test.dart';

void main() {
  group('BriefParser.parse — calm-spatial.md', () {
    late Brief brief;

    setUpAll(() async {
      brief = await BriefParser.parse(
        'test/fixtures/briefs/calm-spatial.md',
      );
    });

    test('extracts feature slug', () {
      expect(brief.featureSlug, 'journal');
    });

    test('extracts philosophy', () {
      expect(brief.philosophy, 'Calm / Spatial');
    });

    test('extracts brand seed and treats null secondary/tertiary as null', () {
      expect(brief.seedColor, '#5C7A8A');
      expect(brief.seedSecondary, isNull);
      expect(brief.seedTertiary, isNull);
    });

    test('treats philosophy overrides "none" as empty map', () {
      expect(brief.philosophyOverrides, isEmpty);
    });

    test('extracts engineering choices', () {
      expect(brief.stateMgmt, 'riverpod');
      expect(brief.dataSource, 'fixtures');
      expect(brief.formFactors, ['compact', 'medium']);
      expect(brief.locales, ['en']);
    });

    test('extracts accessibility defaults', () {
      expect(brief.accessibilityLevel, 'AA');
      expect(brief.touchTargetMinDp, 48);
      expect(brief.accessibilityWaivers, isEmpty);
    });

    test('extracts dynamic color flag', () {
      expect(brief.dynamicColor, isFalse);
    });
  });

  group('BriefParser.parse — density-first.md', () {
    late Brief brief;

    setUpAll(() async {
      brief = await BriefParser.parse(
        'test/fixtures/briefs/density-first.md',
      );
    });

    test('extracts secondary seed when present', () {
      expect(brief.seedSecondary, '#1A4FBC');
      expect(brief.seedTertiary, isNull);
    });

    test('parses philosophy_overrides into a map keyed by dimension', () {
      expect(brief.philosophyOverrides, hasLength(1));
      expect(
        brief.philosophyOverrides['density.visual'],
        contains('compact'),
      );
    });

    test('extracts AAA + lower touch-target minimum', () {
      expect(brief.accessibilityLevel, 'AAA');
      expect(brief.touchTargetMinDp, 44);
    });

    test('parses YAML waiver block into structured list', () {
      expect(brief.accessibilityWaivers, hasLength(1));
      expect(
        brief.accessibilityWaivers.first.screen,
        'lib/features/trader/widgets/tick_dot.dart',
      );
      expect(brief.accessibilityWaivers.first.rule, 'touch_target_minimum');
    });

    test('parses comma-separated form factors and locales', () {
      expect(brief.formFactors, ['compact', 'medium', 'expanded']);
      expect(brief.locales, ['en', 'de']);
    });
  });

  group('BriefParser.parse — invalid', () {
    test('throws BriefParseException naming the missing field', () {
      expect(
        () => BriefParser.parse(
          'test/fixtures/briefs/invalid-missing-philosophy.md',
        ),
        throwsA(
          isA<BriefParseException>().having(
            (e) => e.field,
            'field',
            'philosophy',
          ),
        ),
      );
    });
  });
}
