import 'package:flutter_design_mcp/support/philosophy_library.dart';
import 'package:test/test.dart';

const _yamlPath = '../../references/philosophy-library.yaml';

void main() {
  late PhilosophyLibrary library;

  setUpAll(() async {
    library = await PhilosophyLibrary.loadFromPath(_yamlPath);
  });

  test('all 12 philosophies load', () {
    expect(library.knownNames, hasLength(12));
    expect(
      library.knownNames,
      containsAll([
        'Dieter Rams',
        'Swiss / International',
        'Brutalist',
        'Editorial',
        'Japanese Minimalism',
        'Scandinavian',
        'Material You',
        'Material You Expressive',
        'Calm / Spatial',
        'Density-First',
        'Storytelling',
        'Tactile / Glass',
      ]),
    );
  });

  test('resolve("Calm / Spatial") returns expected fields', () {
    final p = library.resolve('Calm / Spatial');
    expect(p.name, 'Calm / Spatial');
    expect(p.spacing.baseDp, 8);
    expect(p.spacing.curve, 'spacious');
    expect(p.spacing.values['xxxl'], 144);
    expect(p.motion.durationsMs['standard'], 350);
    expect(p.color.contrastLevel, 0.0);
    expect(p.density.visual, 'comfortable');
    expect(p.mobileRating, 'strong');
  });

  test('resolve("Density-First") returns higher contrast level', () {
    final p = library.resolve('Density-First');
    expect(p.color.contrastLevel, 0.5);
    expect(p.density.visual, 'compact');
    expect(p.spacing.curve, 'tight');
  });

  test('resolve unknown throws with known names listed', () {
    expect(
      () => library.resolve('NotARealPhilosophy'),
      throwsA(
        isA<UnknownPhilosophyException>()
            .having((e) => e.name, 'name', 'NotARealPhilosophy')
            .having(
              (e) => e.toString(),
              'toString includes known names',
              contains('Calm / Spatial'),
            ),
      ),
    );
  });

  group('contrastLevelForAccessibility', () {
    test('AA returns the philosophy contrast level unchanged', () {
      final p = library.resolve('Dieter Rams');
      expect(
        PhilosophyLibrary.contrastLevelForAccessibility(p, 'AA'),
        p.color.contrastLevel,
      );
    });

    test('AAA upgrades to max(0.5, level + 0.5)', () {
      final dieter = library.resolve('Dieter Rams'); // 0.0
      expect(
        PhilosophyLibrary.contrastLevelForAccessibility(dieter, 'AAA'),
        0.5,
      );

      final density = library.resolve('Density-First'); // 0.5
      expect(
        PhilosophyLibrary.contrastLevelForAccessibility(density, 'AAA'),
        1.0,
      );

      final japanese = library.resolve('Japanese Minimalism'); // -0.5
      expect(
        PhilosophyLibrary.contrastLevelForAccessibility(japanese, 'AAA'),
        0.5,
      );
    });

    test('rejects unknown level', () {
      final p = library.resolve('Dieter Rams');
      expect(
        () => PhilosophyLibrary.contrastLevelForAccessibility(p, 'AAAA'),
        throwsArgumentError,
      );
    });
  });
}
