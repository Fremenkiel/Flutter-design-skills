import 'dart:async';

import 'package:flutter_design_mcp/flutter_design_mcp.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:test/test.dart';

void main() {
  test(
    'FlutterDesignServer constructs without throwing',
    () {
      final clientToServer = StreamController<String>();
      final serverToClient = StreamController<String>();

      final channel = StreamChannel<String>(
        clientToServer.stream,
        serverToClient.sink,
      );

      final server = FlutterDesignServer(channel);

      expect(server.implementation.name, 'flutter-design-mcp');
      expect(server.implementation.version, '0.1.0');
    },
    timeout: const Timeout(Duration(seconds: 5)),
  );
}
