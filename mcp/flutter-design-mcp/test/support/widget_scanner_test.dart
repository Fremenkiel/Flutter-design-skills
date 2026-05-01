import 'package:flutter_design_mcp/support/widget_scanner.dart';
import 'package:test/test.dart';

void main() {
  late WidgetScanner scanner;

  setUp(() {
    scanner = WidgetScanner(minDp: 48);
  });

  test('IconButton in 32dp SizedBox produces one fail finding', () async {
    final findings = await scanner.scanFile(
      'test/fixtures/widgets/shrunken_icon_button.dart',
    );
    expect(findings, hasLength(1));
    final f = findings.single;
    expect(f.severity, Severity.fail);
    expect(f.widget, 'IconButton');
    expect(f.declaredWidthDp, 32);
    expect(f.declaredHeightDp, 32);
  });

  test('Default IconButton with no constraints produces no findings', () async {
    final findings = await scanner.scanFile(
      'test/fixtures/widgets/compliant_icon_button.dart',
    );
    expect(findings, isEmpty);
  });

  test('GestureDetector inside Expanded produces one unverified finding',
      () async {
    final findings = await scanner.scanFile(
      'test/fixtures/widgets/unverified_gesture_detector.dart',
    );
    expect(findings, hasLength(1));
    final f = findings.single;
    expect(f.severity, Severity.unverified);
    expect(f.widget, 'GestureDetector');
    expect(f.declaredWidthDp, isNull);
    expect(f.declaredHeightDp, isNull);
  });
}
