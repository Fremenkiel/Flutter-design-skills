import 'dart:io';

import 'package:flutter_design_mcp/support/template_renderer.dart';
import 'package:test/test.dart';

void main() {
  group('TemplateRenderer.render (strict)', () {
    test('substitutes a single key', () {
      final out = const TemplateRenderer().render(
        'Hello {{NAME}}!',
        {'NAME': 'world'},
      );
      expect(out, 'Hello world!');
    });

    test('substitutes multiple keys', () {
      final out = const TemplateRenderer().render(
        '{{A}}-{{B}}-{{A}}',
        {'A': 'foo', 'B': 'bar'},
      );
      expect(out, 'foo-bar-foo');
    });

    test('does not re-process substituted values that contain {{', () {
      final out = const TemplateRenderer().render(
        'x={{X}}',
        {'X': '{{NESTED}}'},
      );
      // {{NESTED}} in the value must stay literal, not re-evaluated.
      expect(out, 'x={{NESTED}}');
    });

    test('throws on unknown key in strict mode', () {
      expect(
        () => const TemplateRenderer().render('hi {{MISSING}}', const {}),
        throwsA(
          isA<MissingTemplateValueException>().having(
            (e) => e.key,
            'key',
            'MISSING',
          ),
        ),
      );
    });

    test('empty template returns empty string', () {
      expect(const TemplateRenderer().render('', const {}), '');
    });

    test('template with no markers returns input unchanged', () {
      expect(
        const TemplateRenderer().render('plain text', {'X': 'y'}),
        'plain text',
      );
    });
  });

  group('TemplateRenderer.render (loose)', () {
    test('preserves unknown keys verbatim', () {
      final out = const TemplateRenderer(strict: false).render(
        '{{KNOWN}} / {{UNKNOWN}}',
        {'KNOWN': 'k'},
      );
      expect(out, 'k / {{UNKNOWN}}');
    });
  });

  group('TemplateRenderer.renderFile', () {
    test('reads + renders a template file', () {
      final tmp = File('${Directory.systemTemp.path}/tpl_test_${pid}_a.txt');
      tmp.writeAsStringSync('seed={{SEED}}');
      addTearDown(() => tmp.deleteSync());

      final out = TemplateRenderer.renderFile(tmp.path, {'SEED': '#1A73E8'});
      expect(out, 'seed=#1A73E8');
    });
  });
}
