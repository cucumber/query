import 'dart:io';

import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import 'support/test_data.dart';

const _sources = ['minimal', 'rules', 'examples-tables'];

const _strategies = {
  'long': NamingStrategy.long(),
  'long-exclude-feature-name': NamingStrategy.long(includeFeatureName: false),
  'long-with-pickle-name': NamingStrategy.long(exampleName: ExampleName.pickle),
  'long-with-pickle-name-if-parameterized': NamingStrategy.long(),
  'short': NamingStrategy.short(),
};

void main() {
  test('covers all naming fixtures', () {
    expectFixtures('.txt', [
      for (final source in _sources)
        for (final name in _strategies.keys)
          '$source.naming-strategy.$name.txt',
    ]);
  });

  for (final source in _sources) {
    group(source, () {
      for (final MapEntry(key: name, value: strategy) in _strategies.entries) {
        test(name, () {
          final query = loadQuery(source);
          final file = File('$testData/$source.naming-strategy.$name.txt');
          expect([
            for (final pickle in query.findAllPickles())
              if (query.findLineageBy(pickle) case final lineage?)
                strategy.reduce(lineage, pickle),
          ], file.readAsLinesSync());
        });
      }
    });
  }
}
