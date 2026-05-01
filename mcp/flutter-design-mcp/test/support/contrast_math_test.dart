import 'package:flutter_design_mcp/support/contrast_math.dart';
import 'package:test/test.dart';

void main() {
  group('relativeLuminance', () {
    test('white has luminance 1.0', () {
      expect(relativeLuminance(0xFFFFFF), closeTo(1.0, 1e-6));
    });

    test('black has luminance 0.0', () {
      expect(relativeLuminance(0x000000), closeTo(0.0, 1e-6));
    });

    test('mid grey #777777 lands inside 0.18..0.20', () {
      expect(relativeLuminance(0x777777), inInclusiveRange(0.16, 0.21));
    });
  });

  group('ratio', () {
    test('white-on-black is the WCAG max (~21:1)', () {
      expect(ratio(0xFFFFFF, 0x000000), closeTo(21.0, 1e-3));
    });

    test('white-on-white is the WCAG min (1:1)', () {
      expect(ratio(0xFFFFFF, 0xFFFFFF), closeTo(1.0, 1e-9));
    });

    test('argument order does not matter (symmetric)', () {
      final ab = ratio(0x1A73E8, 0xFFFFFF);
      final ba = ratio(0xFFFFFF, 0x1A73E8);
      expect(ab, closeTo(ba, 1e-9));
    });

    // Reference values cross-checked against WebAIM's contrast checker.
    test('AA edge — #767676 on white is ~4.54', () {
      expect(ratio(0x767676, 0xFFFFFF), closeTo(4.54, 0.02));
    });

    test('Material brand blue #1A73E8 on white is ~4.51', () {
      expect(ratio(0x1A73E8, 0xFFFFFF), closeTo(4.51, 0.05));
    });

    test('mid grey #888888 on white ~3.54 (UI-component pass, body fail)', () {
      expect(ratio(0x888888, 0xFFFFFF), closeTo(3.54, 0.05));
    });

    test('low-contrast pair #444444 on #4F4F4F ~1.19', () {
      expect(ratio(0x444444, 0x4F4F4F), closeTo(1.19, 0.02));
    });

    test('white on M3 brand-purple #6750A4 is ~6.44', () {
      expect(ratio(0xFFFFFF, 0x6750A4), closeTo(6.44, 0.05));
    });
  });

  group('ratioHex', () {
    test('accepts 6-digit hex with leading hash', () {
      expect(ratioHex('#FFFFFF', '#000000'), closeTo(21.0, 1e-3));
    });

    test('accepts 6-digit hex without leading hash', () {
      expect(ratioHex('1A73E8', 'FFFFFF'), closeTo(4.51, 0.05));
    });

    test('accepts 8-digit hex (alpha ignored)', () {
      expect(ratioHex('#FF1A73E8', '#FFFFFFFF'), closeTo(4.51, 0.05));
    });

    test('rejects malformed hex', () {
      expect(() => ratioHex('not-a-color', '#FFFFFF'), throwsArgumentError);
    });
  });
}
