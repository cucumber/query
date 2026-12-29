import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import 'support/test_data.dart';

void main() {
  test('documents without a URI are indexed by identity', () {
    GherkinDocument document() =>
        GherkinDocument.fromJson({'comments': <Object>[]});
    final first = document();
    final second = document();
    final query = Query()
      ..update(Envelope(gherkinDocument: first))
      ..update(Envelope(gherkinDocument: second));
    expect(query.findLineageBy(first)?.document, same(first));
    expect(query.findLineageBy(second)?.document, same(second));
    expect(query.findLineageBy(document()), isNull);
  });

  test('only the last attempt contributes to the case totals', () {
    final query = loadQuery('retry');
    expect(query.countTestCasesStarted(), 4);
    expect(query.findAllTestCaseFinished(), hasLength(4));
    final counts = query.countMostSevereTestStepResultStatus();
    expect(counts[TestStepResultStatus.passed], 3);
    expect(counts[TestStepResultStatus.failed], 1);

    final steps = query.findAllTestStepFinished();
    expect(steps, hasLength(9));
    final attempt = query.findTestCaseStartedBy(steps[1])!;
    expect(query.findTestCaseFinishedBy(attempt)!.willBeRetried, isTrue);
    expect(query.findAllTestCaseStarted(), isNot(contains(attempt)));
  });

  test('an empty scenario has no result', () {
    final query = loadQuery('empty');
    final start = query.findAllTestCaseStarted().single;
    expect(query.findMostSevereTestStepResultBy(start), isNull);
    expect(query.countMostSevereTestStepResultStatus().values, everyElement(0));
  });

  test('lookups resolve as related messages arrive', () {
    final source = loadQuery('minimal');
    final start = source.findAllTestCaseStarted().single;
    final end = source.findAllTestCaseFinished().single;
    final testCase = source.findAllTestCases().single;
    final pickle = source.findAllPickles().single;
    final query = Query()..update(Envelope(testCaseStarted: start));
    expect(query.findTestCaseDurationBy(start), isNull);
    expect(query.findTestRunDuration(), isNull);
    expect(query.findLineageBy(start), isNull);
    expect(query.findTestStepsStartedBy(start), isEmpty);
    query.update(Envelope(testCase: testCase));
    expect(query.findPickleBy(start), isNull);
    query
      ..update(Envelope(pickle: pickle))
      ..update(Envelope(testCaseFinished: end));
    expect(query.findPickleBy(start), same(pickle));
    expect(query.findPickleBy(testCase), same(pickle));
    expect(query.findTestCaseDurationBy(start)?.nanos, 3000000);
  });

  test('durations retain nanoseconds across a second boundary', () {
    final query = Query()
      ..update(
        parseEnvelopeJson(
          '{"testRunStarted":{"timestamp":{"seconds":1,"nanos":999999999}}}',
        ),
      )
      ..update(
        parseEnvelopeJson(
          '{"testRunFinished":{"success":true,'
          '"timestamp":{"seconds":2,"nanos":2}}}',
        ),
      );
    expect(query.findTestRunDuration()?.seconds, 0);
    expect(query.findTestRunDuration()?.nanos, 3);
  });

  test('ordering is stable with equal and missing keys', () {
    final query = loadQuery('retry');
    final starts = query.findAllTestCaseStarted();
    final sorted = query.findAllTestCaseStartedOrderBy<int>(
      (_, event) => event == starts[0] || event == starts[2] ? null : 1,
      (a, b) => a.compareTo(b),
    );
    expect(sorted, [starts[1], starts[3], starts[0], starts[2]]);
    expect(query.findAllTestCaseStarted(), starts);

    final finishes = query.findAllTestCaseFinished();
    final ordered = query.findAllTestCaseFinishedOrderBy<int>(
      (_, event) => event == finishes[1] ? null : 1,
      (a, b) => a.compareTo(b),
    );
    expect(ordered, [finishes[0], finishes[2], finishes[3], finishes[1]]);
  });

  test('a rule retains both backgrounds and its enclosing feature', () {
    final query = loadQuery('rules-backgrounds');
    final pickle = query.findAllPickles().first;
    final path = query.findLineageBy(pickle)!;
    expect(path.background!.steps.first.text, 'an order for "eggs"');
    expect(path.ruleBackground!.steps.first.text, 'an order for "batteries"');
    expect(query.findLineageBy(path.rule!)!.scenario, isNull);
    expect(query.findLineageBy(path.scenario!)!.rule, same(path.rule));
    expect(query.findLineageBy(path.feature!)!.document, same(path.document));
    final document = query.findLineageBy(path.document)!;
    expect(const NamingStrategy.long().reduce(document, pickle), pickle.name);
  });

  test('example paths preserve the table and row indices', () {
    final query = loadQuery('examples-tables');
    final pickle = query.findAllPickles()[3];
    final path = query.findLineageBy(pickle)!;
    expect(query.findLineageBy(path.example!), same(path));
    expect(query.findLineageBy(path.examples!)!.examplesIndex, 1);
    expect(path.exampleIndex, 1);
    const number = NamingStrategy.short(exampleName: ExampleName.number);
    expect(number.reduce(path, pickle), '#2.2');
  });

  for (final name in ['minimal', 'examples-tables']) {
    test('$name falls back to the source location for older pickles', () {
      final query = loadQuery(name);
      final pickle = query.findAllPickles().first;
      final json = pickle.toJson()..remove('location');
      final legacy = Pickle.fromJson(json);
      expect(query.findLocationOf(legacy)?.toJson(), pickle.location!.toJson());
    });
  }

  test('results are snapshots of the index', () {
    final query = loadQuery('minimal');
    final start = query.findAllTestCaseStarted().single;
    query.findTestStepsFinishedBy(start).clear();
    expect(query.findTestStepsFinishedBy(start), hasLength(1));
  });

  test('multi-type lookups reject unrelated messages', () {
    final query = Query();
    const event = Timestamp(seconds: 0, nanos: 0);
    for (final lookup in <Object? Function(Object)>[
      query.findLineageBy,
      query.findTestCaseStartedBy,
      query.findTestCaseDurationBy,
      query.findAttachmentsBy,
      query.findHookBy,
      query.findTestStepBy,
      query.findSuggestionsBy,
      query.findTestStepsStartedBy,
      query.findTestStepsFinishedBy,
    ]) {
      expect(() => lookup(event), throwsArgumentError);
    }
  });
}
