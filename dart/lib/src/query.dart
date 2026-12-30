import 'package:cucumber_messages/cucumber_messages.dart' hide Duration;
import 'package:cucumber_messages/cucumber_messages.dart'
    as messages
    show Duration;
import 'package:cucumber_query/src/lineage.dart';

/// Indexes Cucumber Messages for one test run.
///
/// Pass each envelope to [update]. Missing messages yield `null` or an empty
/// list. Unsupported message types in lookups throw [ArgumentError].
final class Query {
  /// Creates an empty index.
  Query();

  final _gherkin = GherkinIndex();
  final _picklesById = <String, Pickle>{};
  final _pickleStepsById = <String, PickleStep>{};
  final _stepDefinitionsById = <String, StepDefinition>{};
  final _hooksById = <String, Hook>{};
  final _testCasesById = <String, TestCase>{};
  final _testStepsById = <String, TestStep>{};
  final _testCaseStartedById = <String, TestCaseStarted>{};
  final _testCaseFinishedByStartedId = <String, TestCaseFinished>{};
  final _testRunHookStartedById = <String, TestRunHookStarted>{};
  final _testRunHookFinishedByStartedId = <String, TestRunHookFinished>{};
  final _stepStartsByAttemptId = <String, List<TestStepStarted>>{};
  final _stepFinishesByAttemptId = <String, List<TestStepFinished>>{};
  final _attachmentsByAttemptAndStepId = <(String, String), List<Attachment>>{};
  final _attachmentsByHookStartedId = <String, List<Attachment>>{};
  final _suggestionsByPickleStepId = <String, List<Suggestion>>{};
  final _undefinedParameterTypes = <UndefinedParameterType>[];
  Meta? _meta;
  TestRunStarted? _testRunStarted;
  TestRunFinished? _testRunFinished;

  /// Adds the messages in [envelope] to the index.
  void update(Envelope envelope) {
    if (envelope.meta case final meta?) _meta = meta;
    if (envelope.testRunStarted case final start?) _testRunStarted = start;
    if (envelope.testRunFinished case final finish?) _testRunFinished = finish;
    if (envelope.gherkinDocument case final document?) {
      _gherkin.add(document);
    }
    if (envelope.pickle case final pickle?) {
      _picklesById[pickle.id] = pickle;
      for (final step in pickle.steps) {
        _pickleStepsById[step.id] = step;
      }
    }
    if (envelope.stepDefinition case final definition?) {
      _stepDefinitionsById[definition.id] = definition;
    }
    if (envelope.hook case final hook?) _hooksById[hook.id] = hook;
    if (envelope.testRunHookStarted case final start?) {
      _testRunHookStartedById[start.id] = start;
    }
    if (envelope.testRunHookFinished case final finish?) {
      _testRunHookFinishedByStartedId[finish.testRunHookStartedId] = finish;
    }
    if (envelope.testCase case final testCase?) {
      _testCasesById[testCase.id] = testCase;
      for (final step in testCase.testSteps) {
        _testStepsById[step.id] = step;
      }
    }
    if (envelope.testCaseStarted case final start?) {
      _testCaseStartedById[start.id] = start;
    }
    if (envelope.testCaseFinished case final finish?) {
      _testCaseFinishedByStartedId[finish.testCaseStartedId] = finish;
    }
    if (envelope.testStepStarted case final start?) {
      (_stepStartsByAttemptId[start.testCaseStartedId] ??= []).add(start);
    }
    if (envelope.testStepFinished case final finish?) {
      (_stepFinishesByAttemptId[finish.testCaseStartedId] ??= []).add(finish);
    }
    if (envelope.attachment case final attachment?) {
      if (attachment.testRunHookStartedId case final id?) {
        (_attachmentsByHookStartedId[id] ??= []).add(attachment);
      }
      if (attachment case Attachment(
        testCaseStartedId: final id?,
        testStepId: final step?,
      )) {
        (_attachmentsByAttemptAndStepId[(id, step)] ??= []).add(attachment);
      }
    }
    if (envelope.suggestion case final suggestion?) {
      (_suggestionsByPickleStepId[suggestion.pickleStepId] ??= []).add(
        suggestion,
      );
    }
    if (envelope.undefinedParameterType case final type?) {
      _undefinedParameterTypes.add(type);
    }
  }

  /// The implementation and environment that produced the messages.
  Meta? findMeta() => _meta;

  /// The start of the run.
  TestRunStarted? findTestRunStarted() => _testRunStarted;

  /// The end of the run.
  TestRunFinished? findTestRunFinished() => _testRunFinished;

  /// Elapsed time as a nanosecond-precision [messages.Duration].
  ///
  /// Returns `null` until both run events arrive. Use
  /// [durationMessageToDuration] to convert to a Dart [Duration].
  messages.Duration? findTestRunDuration() =>
      _between(_testRunStarted?.timestamp, _testRunFinished?.timestamp);

  /// All compiled scenarios in message order.
  List<Pickle> findAllPickles() => _picklesById.values.toList();

  /// All compiled steps in message order.
  List<PickleStep> findAllPickleSteps() => _pickleStepsById.values.toList();

  /// All step definitions including unused ones.
  List<StepDefinition> findAllStepDefinitions() =>
      _stepDefinitionsById.values.toList();

  /// All test cases regardless of execution status.
  List<TestCase> findAllTestCases() => _testCasesById.values.toList();

  /// All test steps including hooks.
  List<TestStep> findAllTestSteps() => _testStepsById.values.toList();

  /// Step starts grouped by test case attempt.
  List<TestStepStarted> findAllTestStepStarted() =>
      _stepStartsByAttemptId.values.expand((steps) => steps).toList();

  /// Step finishes grouped by test case attempt.
  List<TestStepFinished> findAllTestStepFinished() =>
      _stepFinishesByAttemptId.values.expand((steps) => steps).toList();

  /// All run hook starts.
  List<TestRunHookStarted> findAllTestRunHookStarted() =>
      _testRunHookStartedById.values.toList();

  /// All run hook finishes.
  List<TestRunHookFinished> findAllTestRunHookFinished() =>
      _testRunHookFinishedByStartedId.values.toList();

  /// Undefined parameter types in message order.
  List<UndefinedParameterType> findAllUndefinedParameterTypes() =>
      _undefinedParameterTypes.toList();

  Iterable<TestCaseStarted> get _includedAttempts =>
      _testCaseStartedById.values.where(
        (start) => !(findTestCaseFinishedBy(start)?.willBeRetried ?? false),
      );

  /// Test case starts excluding attempts marked for retry.
  List<TestCaseStarted> findAllTestCaseStarted() => _includedAttempts.toList();

  /// Test case finishes excluding attempts marked for retry.
  List<TestCaseFinished> findAllTestCaseFinished() =>
      _testCaseFinishedByStartedId.values
          .where((end) => !end.willBeRetried)
          .toList();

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
  int countTestCasesStarted() => _includedAttempts.length;

  /// Counts each attempt in [findAllTestCaseStarted] by its worst result.
  Map<TestStepResultStatus, int> countMostSevereTestStepResultStatus() {
    final counts = {
      for (final status in TestStepResultStatus.values) status: 0,
    };
    for (final start in _includedAttempts) {
      final status = findMostSevereTestStepResultBy(start)?.status;
      if (status != null) counts[status] = counts[status]! + 1;
    }
    return counts;
  }

  /// The most severe result in Messages enum order, or `null` if none.
  ///
  /// Ties keep the first result. A [TestCaseFinished] needs its indexed start.
  /// Throws [ArgumentError] unless [event] is a [TestCaseStarted] or
  /// [TestCaseFinished].
  TestStepResult? findMostSevereTestStepResultBy(Object event) {
    TestStepResult? worst;
    for (final step in _finishedSteps(event)) {
      final result = step.testStepResult;
      if (worst == null || result.status.index > worst.status.index) {
        worst = result;
      }
    }
    return worst;
  }

  /// The attempt that produced a case finish or a step start or finish.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestCaseFinished],
  /// [TestStepStarted], or [TestStepFinished].
  TestCaseStarted? findTestCaseStartedBy(Object event) =>
      _testCaseStartedById[switch (event) {
        TestCaseFinished(:final testCaseStartedId) ||
        TestStepStarted(:final testCaseStartedId) ||
        TestStepFinished(:final testCaseStartedId) => testCaseStartedId,
        _ => throw ArgumentError.value(
          event,
          'event',
          'Expected TestCaseFinished, TestStepStarted, or TestStepFinished',
        ),
      }];

  /// The finish of this attempt even if marked for retry.
  TestCaseFinished? findTestCaseFinishedBy(TestCaseStarted start) =>
      _testCaseFinishedByStartedId[start.id];

  /// The test case for a case or step start or finish.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestCaseStarted],
  /// [TestCaseFinished], [TestStepStarted], or [TestStepFinished].
  TestCase? findTestCaseBy(Object event) => switch (event) {
    TestCaseStarted() => _testCasesById[event.testCaseId],
    TestCaseFinished() || TestStepStarted() || TestStepFinished() =>
      _testCasesById[findTestCaseStartedBy(event)?.testCaseId],
    _ => throw ArgumentError.value(
      event,
      'event',
      'Expected TestCaseStarted, TestCaseFinished, '
          'TestStepStarted, or TestStepFinished',
    ),
  };

  TestCaseStarted? _attempt(Object event) => switch (event) {
    TestCaseStarted() => event,
    TestCaseFinished() => findTestCaseStartedBy(event),
    _ => throw ArgumentError.value(
      event,
      'event',
      'Expected TestCaseStarted or TestCaseFinished',
    ),
  };

  /// Elapsed time for one attempt as a [messages.Duration] in nanoseconds.
  ///
  /// Requires an indexed finish and, for a finish lookup, its indexed start.
  /// Use [durationMessageToDuration] to convert to a Dart [Duration].
  /// Throws [ArgumentError] unless [event] is a [TestCaseStarted] or
  /// [TestCaseFinished].
  messages.Duration? findTestCaseDurationBy(Object event) {
    final start = _attempt(event);
    if (start == null) return null;
    return _between(start.timestamp, findTestCaseFinishedBy(start)?.timestamp);
  }

  /// The start of a run hook.
  TestRunHookStarted? findTestRunHookStartedBy(TestRunHookFinished finish) =>
      _testRunHookStartedById[finish.testRunHookStartedId];

  /// The finish of a run hook.
  TestRunHookFinished? findTestRunHookFinishedBy(TestRunHookStarted start) =>
      _testRunHookFinishedByStartedId[start.id];

  /// Attachments for a finished test step or run hook.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestStepFinished] or
  /// [TestRunHookFinished].
  List<Attachment> findAttachmentsBy(Object event) {
    final attachments = switch (event) {
      TestStepFinished(:final testCaseStartedId, :final testStepId) =>
        _attachmentsByAttemptAndStepId[(testCaseStartedId, testStepId)],
      TestRunHookFinished() =>
        _attachmentsByHookStartedId[event.testRunHookStartedId],
      _ => throw ArgumentError.value(
        event,
        'event',
        'Expected TestStepFinished or TestRunHookFinished',
      ),
    };
    return attachments?.toList() ?? [];
  }

  /// The hook for a test step or a run hook start or finish.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestStep],
  /// [TestRunHookStarted], or [TestRunHookFinished].
  Hook? findHookBy(Object event) =>
      _hooksById[switch (event) {
        TestStep() => event.hookId,
        TestRunHookStarted() => event.hookId,
        TestRunHookFinished() => findTestRunHookStartedBy(event)?.hookId,
        _ => throw ArgumentError.value(
          event,
          'event',
          'Expected TestStep, TestRunHookStarted, or TestRunHookFinished',
        ),
      }];

  /// The test step for a step start or finish.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestStepStarted] or
  /// [TestStepFinished].
  TestStep? findTestStepBy(Object event) =>
      _testStepsById[switch (event) {
        TestStepStarted(:final testStepId) ||
        TestStepFinished(:final testStepId) => testStepId,
        _ => throw ArgumentError.value(
          event,
          'event',
          'Expected TestStepStarted or TestStepFinished',
        ),
      }];

  /// Step starts for a test case start or finish.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestCaseStarted] or
  /// [TestCaseFinished].
  List<TestStepStarted> findTestStepsStartedBy(Object event) =>
      _stepStartsByAttemptId[_attemptId(event)]?.toList() ?? [];

  Iterable<TestStepFinished> _finishedSteps(Object event) =>
      _stepFinishesByAttemptId[_attempt(event)?.id] ?? const [];

  /// Step finishes for a test case start or finish.
  ///
  /// Returns an empty list for a finish whose start has not arrived.
  /// Throws [ArgumentError] unless [event] is a [TestCaseStarted] or
  /// [TestCaseFinished].
  List<TestStepFinished> findTestStepsFinishedBy(Object event) =>
      _finishedSteps(event).toList();

  /// Completed steps paired with their test steps in finish order.
  List<(TestStepFinished, TestStep)> findTestStepFinishedAndTestStepBy(
    TestCaseStarted start,
  ) => [
    for (final finish in _finishedSteps(start))
      if (findTestStepBy(finish) case final step?) (finish, step),
  ];

  /// The pickle for a test case or a case or step event.
  ///
  /// Throws [ArgumentError] unless [event] is a [TestCase], [TestCaseStarted],
  /// [TestCaseFinished], [TestStepStarted], or [TestStepFinished].
  Pickle? findPickleBy(Object event) => switch (event) {
    TestCase() => _picklesById[event.pickleId],
    TestCaseStarted() ||
    TestCaseFinished() ||
    TestStepStarted() ||
    TestStepFinished() => _picklesById[findTestCaseBy(event)?.pickleId],
    _ => throw ArgumentError.value(
      event,
      'event',
      'Expected TestCase, TestCaseStarted, TestCaseFinished, '
          'TestStepStarted, or TestStepFinished',
    ),
  };

  /// The compiled step or `null` for a hook.
  PickleStep? findPickleStepBy(TestStep step) =>
      _pickleStepsById[step.pickleStepId];

  /// The Gherkin step that produced [step].
  Step? findStepBy(PickleStep step) =>
      _gherkin.stepsById[step.astNodeIds.firstOrNull];

  /// Matching definitions in the order recorded on [step].
  List<StepDefinition> findStepDefinitionsBy(TestStep step) => [
    for (final id in step.stepDefinitionIds ?? const <String>[])
      ?_stepDefinitionsById[id],
  ];

  /// The matching definition if [step] references exactly one.
  StepDefinition? findUnambiguousStepDefinitionBy(TestStep step) {
    final ids = step.stepDefinitionIds;
    return ids != null && ids.length == 1
        ? _stepDefinitionsById[ids.single]
        : null;
  }

  /// Suggestions for a pickle step or all steps of a pickle.
  ///
  /// Throws [ArgumentError] unless [item] is a [PickleStep] or [Pickle].
  List<Suggestion> findSuggestionsBy(Object item) => switch (item) {
    PickleStep() => _suggestionsForStep(item).toList(),
    Pickle() => item.steps.expand(_suggestionsForStep).toList(),
    _ => throw ArgumentError.value(
      item,
      'item',
      'Expected PickleStep or Pickle',
    ),
  };

  Iterable<Suggestion> _suggestionsForStep(PickleStep step) =>
      _suggestionsByPickleStepId[step.id] ?? const [];

  /// The Gherkin path to [item], or `null` if unavailable.
  ///
  /// Features are matched by object identity. Gherkin documents are matched
  /// by URI, or by object identity when no URI is available.
  /// Throws [ArgumentError] unless [item] is a [GherkinDocument], [Feature],
  /// [Rule], [Scenario], [Examples], [TableRow], [Pickle], [TestCaseStarted],
  /// or [TestCaseFinished].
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
  _ => throw ArgumentError.value(
    event,
    'event',
    'Expected TestCaseStarted or TestCaseFinished',
  ),
};

messages.Duration? _between(Timestamp? start, Timestamp? end) {
  if (start == null || end == null) return null;
  final nanos = end.nanos - start.nanos;
  return messages.Duration(
    seconds: end.seconds - start.seconds - (nanos < 0 ? 1 : 0),
    nanos: nanos % 1000000000,
  );
}
