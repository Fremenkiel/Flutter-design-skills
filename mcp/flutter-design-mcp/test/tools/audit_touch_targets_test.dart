import 'dart:convert';

import 'package:dart_mcp/server.dart';
import 'package:flutter_design_mcp/tools/audit_touch_targets.dart';
import 'package:test/test.dart';

CallToolRequest _req(Map<String, Object?> args) =>
    CallToolRequest(name: 'audit_touch_targets', arguments: args);

Map<String, Object?> _decode(CallToolResult r) =>
    jsonDecode((r.content.first as TextContent).text) as Map<String, Object?>;

void main() {
  late AuditTouchTargetsTool tool;

  setUp(() {
    tool = AuditTouchTargetsTool();
  });

  test('scans a directory and emits a fail finding for the shrunken button',
      () async {
    final result = await tool.call(
      _req({
        'paths': ['test/fixtures/widgets'],
        'minimum_dp': 48,
      }),
    );
    final payload = _decode(result);
    expect(payload['status'], 'fail');
    final findings = payload['findings'] as List;
    final fails =
        findings.where((f) => (f as Map)['severity'] == 'fail').toList();
    expect(fails, hasLength(1));
    expect((fails.single as Map)['widget'], 'IconButton');

    final summary = payload['summary'] as Map;
    expect(summary['scanned_files'], 3);
  });

  test('include_unverified=false drops unverified findings', () async {
    final withUnverified = _decode(
      await tool.call(
        _req({
          'paths': ['test/fixtures/widgets'],
        }),
      ),
    );
    final withoutUnverified = _decode(
      await tool.call(
        _req({
          'paths': ['test/fixtures/widgets'],
          'include_unverified': false,
        }),
      ),
    );
    final beforeCount = (withUnverified['findings'] as List).length;
    final afterCount = (withoutUnverified['findings'] as List).length;
    expect(afterCount, lessThan(beforeCount));
  });

  test('waivers skip the file and record a waived finding', () async {
    final result = await tool.call(
      _req({
        'paths': ['test/fixtures/widgets'],
        'waivers': [
          {
            'path': 'test/fixtures/widgets/shrunken_icon_button.dart',
            'reason': 'demo fixture, not real',
          },
        ],
      }),
    );
    final payload = _decode(result);
    expect(payload['status'], 'pass');
    final findings = payload['findings'] as List;
    final waived = findings.where((f) => (f as Map)['severity'] == 'waived');
    expect(waived, hasLength(1));
  });

  test('rejects out-of-range minimum_dp', () async {
    final result = await tool.call(
      _req({
        'paths': ['test/fixtures/widgets'],
        'minimum_dp': 200,
      }),
    );
    expect(result.isError ?? false, isTrue);
  });
}
