import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

/// Writes each screen's frame summary to build/perf.json.
Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null) return;
    await File('build/perf.json').create(recursive: true);
    await File(
      'build/perf.json',
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  },
);
