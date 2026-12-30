import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import '../support/test_data.dart';

void main() {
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

  test('older pickles fall back to the example row location', () {
    final query = loadQuery('examples-tables');
    final pickle = query.findAllPickles().first;
    final json = pickle.toJson()..remove('location');
    final legacy = Pickle.fromJson(json);
    expect(query.findLocationOf(legacy)?.toJson(), pickle.location!.toJson());
  });

  test('lookup errors list the types accepted by the public method', () {
    final query = Query();
    const types =
        'TestCaseStarted, TestCaseFinished, '
        'TestStepStarted, or TestStepFinished';
    Matcher rejects(String expected) => throwsA(
      isA<ArgumentError>().having((e) => e.message, 'message', expected),
    );
    expect(() => query.findTestCaseBy(42), rejects('Expected $types'));
    expect(() => query.findPickleBy(42), rejects('Expected TestCase, $types'));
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
