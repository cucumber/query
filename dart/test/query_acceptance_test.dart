import 'dart:convert';
import 'dart:io';

import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import 'support/test_data.dart';

const _sources = [
  'all-statuses',
  'attachments',
  'backgrounds',
  'empty',
  'examples-tables',
  'global-hooks-attachments',
  'global-hooks',
  'hooks',
  'minimal',
  'rules-backgrounds',
  'rules',
  'unknown-parameter-type',
];

void main() {
  test('covers all query fixtures', () {
    expectFixtures('.results.json', [
      for (final source in _sources)
        for (final method in _queries.keys) '$source.$method.results.json',
    ]);
  });

  for (final source in _sources) {
    group(source, () {
      for (final MapEntry(key: method, value: run) in _queries.entries) {
        test(method, () {
          final file = File('$testData/$source.$method.results.json');
          final actual = run(loadQuery(source));
          expect(actual, jsonDecode(file.readAsStringSync()));
        });
      }
    });
  }
}

final _queries = <String, Object? Function(Query)>{
  'countMostSevereTestStepResultStatus': (q) => {
    for (final entry in q.countMostSevereTestStepResultStatus().entries)
      entry.key.value: entry.value,
  },
  'countTestCasesStarted': (q) => q.countTestCasesStarted(),
  'findAllPickles': (q) => q.findAllPickles().length,
  'findAllPickleSteps': (q) => q.findAllPickleSteps().length,
  'findAllStepDefinitions': (q) => q.findAllStepDefinitions().length,
  'findAllTestCaseStarted': (q) => q.findAllTestCaseStarted().length,
  'findAllTestCaseStartedOrderBy': (q) => [
    for (final start in q.findAllTestCaseStartedOrderBy(
      (query, event) => query.findPickleBy(event),
      _reversePickle,
    ))
      start.id,
  ],
  'findAllTestCaseFinished': (q) => q.findAllTestCaseFinished().length,
  'findAllTestCaseFinishedOrderBy': (q) => [
    for (final end in q.findAllTestCaseFinishedOrderBy(
      (query, event) => query.findPickleBy(event),
      _reversePickle,
    ))
      end.testCaseStartedId,
  ],
  'findAllTestRunHookStarted': (q) => q.findAllTestRunHookStarted().length,
  'findAllTestRunHookFinished': (q) => q.findAllTestRunHookFinished().length,
  'findAllTestSteps': (q) => q.findAllTestSteps().length,
  'findAllTestStepStarted': (q) => q.findAllTestStepStarted().length,
  'findAllTestStepFinished': (q) => q.findAllTestStepFinished().length,
  'findAllTestCases': (q) => q.findAllTestCases().length,
  'findAllUndefinedParameterTypes': (q) => [
    for (final type in q.findAllUndefinedParameterTypes())
      [type.name, type.expression],
  ],
  'findAttachmentsBy': (q) => {
    'testStepFinished': [
      for (final start in q.findAllTestCaseStarted())
        for (final end in q.findTestStepsFinishedBy(start))
          for (final a in q.findAttachmentsBy(end))
            [
              a.testStepId,
              a.testCaseStartedId,
              a.mediaType,
              a.contentEncoding.value,
            ],
    ],
    'testRunHookFinished': [
      for (final end in q.findAllTestRunHookFinished())
        for (final a in q.findAttachmentsBy(end))
          [a.testRunHookStartedId, a.mediaType, a.contentEncoding.value],
    ],
  },
  'findHookBy': (q) {
    List<String> hooks(List<Object> items) => [
      for (final item in items) ?q.findHookBy(item)?.id,
    ];
    return {
      'testStep': hooks(q.findAllTestSteps()),
      'testRunHookStarted': hooks(q.findAllTestRunHookStarted()),
      'testRunHookFinished': hooks(q.findAllTestRunHookFinished()),
    };
  },
  'findLineageBy': (q) {
    List<String> names(List<Object> items) => [
      for (final item in items)
        if (q.findLineageBy(item) case final lineage?)
          const NamingStrategy.long().reduce(lineage),
    ];
    return {
      'testCaseStarted': names(q.findAllTestCaseStarted()),
      'testCaseFinished': names(q.findAllTestCaseFinished()),
      'pickle': names(q.findAllPickles()),
    };
  },
  'findLocationOf': (q) => [
    for (final p in q.findAllPickles()) ?q.findLocationOf(p)?.toJson(),
  ],
  'findMeta': (q) => q.findMeta()?.implementation.name,
  'findMostSevereTestStepResultBy': (q) => {
    'testCaseStarted': [
      for (final start in q.findAllTestCaseStarted())
        ?q.findMostSevereTestStepResultBy(start)?.status.value,
    ],
    'testCaseFinished': [
      for (final end in q.findAllTestCaseFinished())
        ?q.findMostSevereTestStepResultBy(end)?.status.value,
    ],
  },
  'findPickleBy': (q) => {
    ..._cases(q, (event) => q.findPickleBy(event)?.name),
    ..._stepEvents(q, (event) => q.findPickleBy(event)?.name),
  },
  'findPickleStepBy': (q) => [
    for (final step in q.findAllTestSteps()) ?q.findPickleStepBy(step)?.text,
  ],
  'findStepBy': (q) => [
    for (final step in q.findAllPickleSteps()) q.findStepBy(step)?.text,
  ],
  'findStepDefinitionsBy': (q) => [
    for (final step in q.findAllTestSteps())
      [for (final definition in q.findStepDefinitionsBy(step)) definition.id],
  ],
  'findSuggestionsBy': (q) {
    List<String> suggestions(List<Object> items) => [
      for (final item in items)
        for (final suggestion in q.findSuggestionsBy(item)) suggestion.id,
    ];
    return {
      'pickleStep': suggestions(q.findAllPickleSteps()),
      'pickle': suggestions(q.findAllPickles()),
    };
  },
  'findUnambiguousStepDefinitionBy': (q) => [
    for (final step in q.findAllTestSteps())
      ?q.findUnambiguousStepDefinitionBy(step)?.id,
  ],
  'findTestCaseStartedBy': (q) => {
    'testCaseFinished': [
      for (final end in q.findAllTestCaseFinished())
        q.findTestCaseStartedBy(end)?.id,
    ],
    ..._stepEvents(q, (event) => q.findTestCaseStartedBy(event)?.id),
  },
  'findTestCaseBy': (q) => {
    ..._cases(q, (event) => q.findTestCaseBy(event)?.id),
    ..._stepEvents(q, (event) => q.findTestCaseBy(event)?.id),
  },
  'findTestCaseDurationBy': (q) =>
      _cases(q, (event) => q.findTestCaseDurationBy(event)?.toJson()),
  'findTestCaseFinishedBy': (q) => [
    for (final start in q.findAllTestCaseStarted())
      q.findTestCaseFinishedBy(start)?.testCaseStartedId,
  ],
  'findTestRunDuration': (q) => q.findTestRunDuration()?.toJson(),
  'findTestRunFinished': (q) => q.findTestRunFinished()?.toJson(),
  'findTestRunStarted': (q) => q.findTestRunStarted()?.toJson(),
  'findTestStepsStartedBy': (q) => _cases(
    q,
    (event) => [
      for (final step in q.findTestStepsStartedBy(event)) step.testStepId,
    ],
  ),
  'findTestStepsFinishedBy': (q) => _cases(
    q,
    (event) => [
      for (final step in q.findTestStepsFinishedBy(event)) step.testStepId,
    ],
  ),
  'findTestRunHookFinishedBy': (q) => [
    for (final start in q.findAllTestRunHookStarted())
      q.findTestRunHookFinishedBy(start)?.testRunHookStartedId,
  ],
  'findTestRunHookStartedBy': (q) => [
    for (final end in q.findAllTestRunHookFinished())
      q.findTestRunHookStartedBy(end)?.id,
  ],
  'findTestStepBy': (q) => {
    'testStepStarted': [
      for (final start in q.findAllTestCaseStarted())
        for (final step in q.findTestStepsStartedBy(start))
          q.findTestStepBy(step)?.id,
    ],
    'testStepFinished': [
      for (final start in q.findAllTestCaseStarted())
        for (final step in q.findTestStepsFinishedBy(start))
          q.findTestStepBy(step)?.id,
    ],
  },
  'findTestStepFinishedAndTestStepBy': (q) => [
    for (final start in q.findAllTestCaseStarted())
      for (final (end, step) in q.findTestStepFinishedAndTestStepBy(start))
        [end.testStepId, step.id],
  ],
};

Map<String, Object> _cases(Query q, Object? Function(Object) lookup) => {
  'testCaseStarted': q.findAllTestCaseStarted().map(lookup).toList(),
  'testCaseFinished': q.findAllTestCaseFinished().map(lookup).toList(),
};

Map<String, Object> _stepEvents(Query q, Object? Function(Object) lookup) => {
  'testStepStarted': q.findAllTestStepStarted().map(lookup).toList(),
  'testStepFinished': q.findAllTestStepFinished().map(lookup).toList(),
};

int _reversePickle(Pickle a, Pickle b) {
  final uri = b.uri.compareTo(a.uri);
  if (uri != 0) return uri;
  final line = b.location!.line.compareTo(a.location!.line);
  if (line != 0) return line;
  return (b.location!.column ?? 0).compareTo(a.location!.column ?? 0);
}
