import 'package:cucumber_messages/cucumber_messages.dart';

/// The path from a Gherkin document to one of its nodes.
final class Lineage {
  const Lineage._(
    this.document, {
    this.feature,
    this.rule,
    this.scenario,
    this.examples,
    this.examplesIndex,
    this.example,
    this.exampleIndex,
  });

  /// The source document.
  final GherkinDocument document;

  /// The enclosing feature.
  final Feature? feature;

  /// The feature's background.
  Background? get background =>
      feature?.children.map((c) => c.background).nonNulls.firstOrNull;

  /// The enclosing rule.
  final Rule? rule;

  /// The rule's background.
  Background? get ruleBackground =>
      rule?.children.map((c) => c.background).nonNulls.firstOrNull;

  /// The scenario or scenario outline.
  final Scenario? scenario;

  /// The examples table.
  final Examples? examples;

  /// Zero-based index of [examples] in the scenario.
  final int? examplesIndex;

  /// The example row.
  final TableRow? example;

  /// Zero-based index of [example] in the table body.
  final int? exampleIndex;
}

/// Indexes Gherkin nodes and steps as documents arrive.
final class GherkinIndex {
  final _documentsByUri = <String, Lineage>{};
  final _documentsWithoutUri = Map<GherkinDocument, Lineage>.identity();
  final _features = Map<Feature, Lineage>.identity();
  final _nodesById = <String, Lineage>{};

  /// Scenario and background steps by AST node ID.
  final stepsById = <String, Step>{};

  /// Looks up an AST node or the deepest node of a pickle.
  Lineage? find(Object node) => switch (node) {
    GherkinDocument(uri: final uri?) => _documentsByUri[uri],
    GherkinDocument() => _documentsWithoutUri[node],
    Feature() => _features[node],
    Rule(:final id) ||
    Scenario(:final id) ||
    Examples(:final id) ||
    TableRow(:final id) => _nodesById[id],
    Pickle() => _nodesById[node.astNodeIds.lastOrNull],
    _ => throw ArgumentError.value(
      node,
      'item',
      'Expected GherkinDocument, Feature, Rule, Scenario, Examples, '
          'TableRow, Pickle, TestCaseStarted, or TestCaseFinished',
    ),
  };

  /// Adds a document and its descendants.
  void add(GherkinDocument document) {
    if (document.uri case final uri?) {
      _documentsByUri[uri] = Lineage._(document);
    } else {
      _documentsWithoutUri[document] = Lineage._(document);
    }
    final feature = document.feature;
    if (feature == null) return;
    _features[feature] = Lineage._(document, feature: feature);
    for (final child in feature.children) {
      _addSteps(child.background?.steps);
      if (child.scenario case final scenario?) {
        _addScenario(document, feature, null, scenario);
      }
      if (child.rule case final rule?) {
        _nodesById[rule.id] = Lineage._(document, feature: feature, rule: rule);
        for (final item in rule.children) {
          _addSteps(item.background?.steps);
          if (item.scenario case final scenario?) {
            _addScenario(document, feature, rule, scenario);
          }
        }
      }
    }
  }

  void _addSteps(List<Step>? items) {
    for (final step in items ?? const <Step>[]) {
      stepsById[step.id] = step;
    }
  }

  void _addScenario(
    GherkinDocument document,
    Feature feature,
    Rule? rule,
    Scenario scenario,
  ) {
    Lineage path([int? table, int? row]) {
      final examples = table == null ? null : scenario.examples[table];
      return Lineage._(
        document,
        feature: feature,
        rule: rule,
        scenario: scenario,
        examples: examples,
        examplesIndex: table,
        example: row == null ? null : examples!.tableBody[row],
        exampleIndex: row,
      );
    }

    _addSteps(scenario.steps);
    _nodesById[scenario.id] = path();
    for (final (i, examples) in scenario.examples.indexed) {
      _nodesById[examples.id] = path(i);
      for (final (j, row) in examples.tableBody.indexed) {
        _nodesById[row.id] = path(i, j);
      }
    }
  }
}
