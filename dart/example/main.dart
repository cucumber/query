import 'dart:convert';
import 'dart:io';

import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';

// dart run example/main.dart < ../testdata/src/minimal.ndjson
Future<void> main() async {
  final query = Query();
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await decodeNdjsonEnvelopes(lines).forEach(query.update);

  for (final test in query.findAllTestCaseFinished()) {
    final pickle = query.findPickleBy(test);
    final result = query.findMostSevereTestStepResultBy(test);
    stdout.writeln('${pickle?.name}: ${result?.status.value ?? 'UNKNOWN'}');
  }
}
