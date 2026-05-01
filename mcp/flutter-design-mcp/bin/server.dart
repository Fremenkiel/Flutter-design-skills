import 'dart:io' as io;

import 'package:dart_mcp/stdio.dart';
import 'package:flutter_design_mcp/flutter_design_mcp.dart';

void main(List<String> args) {
  FlutterDesignServer(stdioChannel(input: io.stdin, output: io.stdout));
}
