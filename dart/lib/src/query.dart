import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/src/lineage.dart';

/// Indexes Cucumber Messages for one test run.
///
/// Pass each envelope to [update]. Missing messages yield `null` or an empty
/// list. Unsupported message types in lookups throw [ArgumentError].
final class Query {
  /// Creates an empty index.
  Query();

  final _gherkin = GherkinIndex();
  final _pickles = <String, Pickle>{};
  final _pickleSteps = <String, PickleStep>{};
  final _definitions = <String, StepDefinition>{};
  final _hooks = <String, Hook>{};
  final _cases = <String, TestCase>{};
  final _steps = <String, TestStep>{};
  final _caseStarts = <String, TestCaseStarted>{};
  final _caseFinishes = <String, TestCaseFinished>{};
  final _hookStarts = <String, TestRunHookStarted>{};
  final _hookFinishes = <String, TestRunHookFinished>{};
  final _stepStarts = <String, List<TestStepStarted>>{};
  final _stepFinishes = <String, List<TestStepFinished>>{};
  final _stepAttachments = <(String, String), List<Attachment>>{};
  final _hookAttachments = <String, List<Attachment>>{};
  final _suggestions = <String, List<Suggestion>>{};
  final _undefined = <UndefinedParameterType>[];
  Meta? _meta;
  TestRunStarted? _runStart;
  TestRunFinished? _runFinish;

  /// Adds the messages in [envelope] to the index.
  void update(Envelope envelope) {
    if (envelope.meta case final meta?) _meta = meta;
    if (envelope.testRunStarted case final start?) _runStart = start;
    if (envelope.testRunFinished case final finish?) _runFinish = finish;
    if (envelope.gherkinDocument case final document?) {
      _gherkin.add(document);
    }
    if (envelope.pickle case final pickle?) {
      _pickles[pickle.id] = pickle;
      for (final step in pickle.steps) {
        _pickleSteps[step.id] = step;
      }
    }
    if (envelope.stepDefinition case final definition?) {
      _definitions[definition.id] = definition;
    }
    if (envelope.hook case final hook?) _hooks[hook.id] = hook;
    if (envelope.testRunHookStarted case final start?) {
      _hookStarts[start.id] = start;
    }
    if (envelope.testRunHookFinished case final finish?) {
      _hookFinishes[finish.testRunHookStartedId] = finish;
    }
    if (envelope.testCase case final testCase?) {
      _cases[testCase.id] = testCase;
      for (final step in testCase.testSteps) {
        _steps[step.id] = step;
      }
    }
    if (envelope.testCaseStarted case final start?) {
      _caseStarts[start.id] = start;
    }
    if (envelope.testCaseFinished case final finish?) {
      _caseFinishes[finish.testCaseStartedId] = finish;
    }
    if (envelope.testStepStarted case final start?) {
      (_stepStarts[start.testCaseStartedId] ??= []).add(start);
    }
    if (envelope.testStepFinished case final finish?) {
      (_stepFinishes[finish.testCaseStartedId] ??= []).add(finish);
    }
    if (envelope.attachment case final attachment?) {
      if (attachment.testRunHookStartedId case final id?) {
        (_hookAttachments[id] ??= []).add(attachment);
      }
      if (attachment case Attachment(
        testCaseStartedId: final id?,
        testStepId: final step?,
      )) {
        (_stepAttachments[(id, step)] ??= []).add(attachment);
      }
    }
    if (envelope.suggestion case final suggestion?) {
      (_suggestions[suggestion.pickleStepId] ??= []).add(suggestion);
    }
    if (envelope.undefinedParameterType case final type?) {
      _undefined.add(type);
    }
  }

  /// The implementation and environment that produced the messages.
  Meta? findMeta() => _meta;

  /// The start of the run.
  TestRunStarted? findTestRunStarted() => _runStart;

  /// The end of the run.
  TestRunFinished? findTestRunFinished() => _runFinish;

  /// Elapsed time between the start and end of the run.
  Duration? findTestRunDuration() =>
      _between(_runStart?.timestamp, _runFinish?.timestamp);

  /// All compiled scenarios in message order.
  List<Pickle> findAllPickles() => _pickles.values.toList();

  /// All compiled steps in message order.
  List<PickleStep> findAllPickleSteps() => _pickleSteps.values.toList();

  /// All step definitions including unused ones.
  List<StepDefinition> findAllStepDefinitions() => _definitions.values.toList();

  /// All test cases regardless of execution status.
  List<TestCase> findAllTestCases() => _cases.values.toList();

  /// All test steps including hooks.
  List<TestStep> findAllTestSteps() => _steps.values.toList();

  /// Step starts grouped by test case attempt.
  List<TestStepStarted> findAllTestStepStarted() =>
      _stepStarts.values.expand((steps) => steps).toList();

  /// Step finishes grouped by test case attempt.
  List<TestStepFinished> findAllTestStepFinished() =>
      _stepFinishes.values.expand((steps) => steps).toList();

  /// All run hook starts.
  List<TestRunHookStarted> findAllTestRunHookStarted() =>
      _hookStarts.values.toList();

  /// All run hook finishes.
  List<TestRunHookFinished> findAllTestRunHookFinished() =>
      _hookFinishes.values.toList();

  /// Undefined parameter types in message order.
  List<UndefinedParameterType> findAllUndefinedParameterTypes() =>
      _undefined.toList();

  /// Test case starts excluding attempts marked for retry.
  List<TestCaseStarted> findAllTestCaseStarted() => [
    for (final start in _caseStarts.values)
      if (!(_caseFinishes[start.id]?.willBeRetried ?? false)) start,
  ];

  /// Test case finishes excluding attempts marked for retry.
  List<TestCaseFinished> findAllTestCaseFinished() =>
      _caseFinishes.values.where((end) => !end.willBeRetried).toList();

  /// Stably sorts starts by [key] with missing keys last.
  List<TestCaseStarted> findAllTestCaseStartedOrderBy<T extends Object>(
    T? Function(Query, TestCaseStarted) key,
    Comparator<T> compare,
  ) => _ordered(findAllTestCaseStarted(), key, compare);

  /// Stably sorts finishes by [key] with missing keys last.
  List<TestCaseFinished> findAllTestCaseFinishedOrderBy<T extends Object>(
    T? Function(Query, TestCaseFinished) key,
    Comparator<T> compare,
  ) => _ordered(findAllTestCaseFinished(), key, compare);

  List<E> _ordered<E, T extends Object>(
    List<E> events,
    T? Function(Query, E) key,
    Comparator<T> compare,
  ) {
    final keys = [for (final event in events) key(this, event)];
    final indices = List.generate(events.length, (i) => i)
      ..sort((i, j) {
        final result = switch ((keys[i], keys[j])) {
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
          (final a?, final b?) => compare(a, b),
        };
        return result == 0 ? i.compareTo(j) : result;
      });
    return [for (final index in indices) events[index]];
  }

  /// Number of cases in [findAllTestCaseStarted].
  int countTestCasesStarted() => findAllTestCaseStarted().length;

  /// Counts each attempt in [findAllTestCaseStarted] by its worst result.
  Map<TestStepResultStatus, int> countMostSevereTestStepResultStatus() {
    final counts = {
      for (final status in TestStepResultStatus.values) status: 0,
    };
    for (final start in findAllTestCaseStarted()) {
      final status = findMostSevereTestStepResultBy(start)?.status;
      if (status != null) counts[status] = counts[status]! + 1;
    }
    return counts;
  }

  /// The most severe result for a case start or finish in Messages enum order.
  TestStepResult? findMostSevereTestStepResultBy(Object event) {
    TestStepResult? worst;
    for (final step in findTestStepsFinishedBy(event)) {
      final result = step.testStepResult;
      if (worst == null || result.status.index > worst.status.index) {
        worst = result;
      }
    }
    return worst;
  }

  /// The attempt that produced a case finish or a step start or finish.
  TestCaseStarted? findTestCaseStartedBy(Object event) =>
      _caseStarts[switch (event) {
        TestCaseFinished(:final testCaseStartedId) ||
        TestStepStarted(:final testCaseStartedId) ||
        TestStepFinished(:final testCaseStartedId) => testCaseStartedId,
        _ => throw ArgumentError.value(event, 'event'),
      }];

  /// The finish of this attempt even if marked for retry.
  TestCaseFinished? findTestCaseFinishedBy(TestCaseStarted start) =>
      _caseFinishes[start.id];

  /// The test case for a case or step start or finish.
  TestCase? findTestCaseBy(Object event) {
    final start = event is TestCaseStarted
        ? event
        : findTestCaseStartedBy(event);
    return _cases[start?.testCaseId];
  }

  /// Elapsed time for a test case start or finish.
  Duration? findTestCaseDurationBy(Object event) => switch (event) {
    TestCaseStarted() => _between(
      event.timestamp,
      findTestCaseFinishedBy(event)?.timestamp,
    ),
    TestCaseFinished() => _between(
      findTestCaseStartedBy(event)?.timestamp,
      event.timestamp,
    ),
    _ => throw ArgumentError.value(event, 'event'),
  };

  /// The start of a run hook.
  TestRunHookStarted? findTestRunHookStartedBy(TestRunHookFinished finish) =>
      _hookStarts[finish.testRunHookStartedId];

  /// The finish of a run hook.
  TestRunHookFinished? findTestRunHookFinishedBy(TestRunHookStarted start) =>
      _hookFinishes[start.id];

  /// Attachments for a finished test step or run hook.
  List<Attachment> findAttachmentsBy(Object event) => switch (event) {
    TestStepFinished() =>
      _stepAttachments[(event.testCaseStartedId, event.testStepId)]?.toList() ??
          [],
    TestRunHookFinished() =>
      _hookAttachments[event.testRunHookStartedId]?.toList() ?? [],
    _ => throw ArgumentError.value(event, 'event'),
  };

  /// The hook for a test step or a run hook start or finish.
  Hook? findHookBy(Object event) =>
      _hooks[switch (event) {
        TestStep() => event.hookId,
        TestRunHookStarted() => event.hookId,
        TestRunHookFinished() => findTestRunHookStartedBy(event)?.hookId,
        _ => throw ArgumentError.value(event, 'event'),
      }];

  /// The test step for a step start or finish.
  TestStep? findTestStepBy(Object event) =>
      _steps[switch (event) {
        TestStepStarted(:final testStepId) ||
        TestStepFinished(:final testStepId) => testStepId,
        _ => throw ArgumentError.value(event, 'event'),
      }];

  /// Step starts for a test case start or finish.
  List<TestStepStarted> findTestStepsStartedBy(Object event) =>
      _stepStarts[_attemptId(event)]?.toList() ?? [];

  /// Step finishes for a test case start or finish.
  List<TestStepFinished> findTestStepsFinishedBy(Object event) =>
      _stepFinishes[_attemptId(event)]?.toList() ?? [];

  /// Completed steps paired with their test steps in finish order.
  List<(TestStepFinished, TestStep)> findTestStepFinishedAndTestStepBy(
    TestCaseStarted start,
  ) => [
    for (final finish in findTestStepsFinishedBy(start))
      if (findTestStepBy(finish) case final step?) (finish, step),
  ];

  /// The pickle for a test case or a case or step event.
  Pickle? findPickleBy(Object event) {
    final testCase = event is TestCase ? event : findTestCaseBy(event);
    return _pickles[testCase?.pickleId];
  }

  /// The compiled step or `null` for a hook.
  PickleStep? findPickleStepBy(TestStep step) =>
      _pickleSteps[step.pickleStepId];

  /// The Gherkin step that produced [step].
  Step? findStepBy(PickleStep step) =>
      _gherkin.steps[step.astNodeIds.firstOrNull];

  /// Matching definitions in the order recorded on [step].
  List<StepDefinition> findStepDefinitionsBy(TestStep step) => [
    for (final id in step.stepDefinitionIds ?? const <String>[])
      ?_definitions[id],
  ];

  /// The matching definition if [step] references exactly one.
  StepDefinition? findUnambiguousStepDefinitionBy(TestStep step) {
    final ids = step.stepDefinitionIds;
    return ids != null && ids.length == 1 ? _definitions[ids.single] : null;
  }

  /// Suggestions for a pickle step or all steps of a pickle.
  List<Suggestion> findSuggestionsBy(Object item) => switch (item) {
    PickleStep() => _suggestions[item.id]?.toList() ?? [],
    Pickle() => item.steps.expand(findSuggestionsBy).toList(),
    _ => throw ArgumentError.value(item, 'item'),
  };

  /// The path to a document, feature, rule, scenario, examples table,
  /// example row, pickle, or test case start or finish.
  Lineage? findLineageBy(Object item) {
    if (item is TestCaseStarted || item is TestCaseFinished) {
      final pickle = findPickleBy(item);
      return pickle == null ? null : _gherkin.find(pickle);
    }
    return _gherkin.find(item);
  }

  /// The pickle location or its example row or scenario location.
  Location? findLocationOf(Pickle pickle) {
    if (pickle.location != null) return pickle.location;
    final lineage = findLineageBy(pickle);
    return lineage?.example?.location ?? lineage?.scenario?.location;
  }
}

String _attemptId(Object event) => switch (event) {
  TestCaseStarted() => event.id,
  TestCaseFinished() => event.testCaseStartedId,
  _ => throw ArgumentError.value(event, 'event'),
};

Duration? _between(Timestamp? start, Timestamp? end) {
  if (start == null || end == null) return null;
  final nanos = end.nanos - start.nanos;
  return Duration(
    seconds: end.seconds - start.seconds - (nanos < 0 ? 1 : 0),
    nanos: nanos % 1000000000,
  );
}
