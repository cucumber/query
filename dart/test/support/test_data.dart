import 'dart:io';

import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

/// The shared Java acceptance fixtures.
const testData = '../testdata/src';

void expectFixtures(String suffix, List<String> expected) {
  final files = Directory(testData).listSync().whereType<File>();
  expect([
    for (final file in files)
      if (file.path.endsWith(suffix)) file.uri.pathSegments.last,
  ], unorderedEquals(expected));
}

/// Loads a complete test run.
Query loadQuery(String name) {
  final query = Query();
  for (final line in File('$testData/$name.ndjson').readAsLinesSync()) {
    if (line.trim().isNotEmpty) query.update(parseEnvelopeJson(line));
  }
  return query;
}
