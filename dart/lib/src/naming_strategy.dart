import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/src/lineage.dart';

/// How to label a scenario outline row.
enum ExampleName {
  /// Use the table and row numbers (e.g. `#1.2`).
  number,

  /// Use the expanded scenario name.
  pickle,

  /// Append the expanded name when it differs from the outline.
  numberAndPickleIfParameterized,
}

/// Formats Gherkin paths for reports.
final class NamingStrategy {
  /// Joins non-empty names with ` - `.
  const NamingStrategy.long({
    this.includeFeatureName = true,
    this.exampleName = ExampleName.numberAndPickleIfParameterized,
  }) : _short = false;

  /// Uses only the innermost name.
  const NamingStrategy.short({
    this.exampleName = ExampleName.numberAndPickleIfParameterized,
  }) : includeFeatureName = true,
       _short = true;

  final bool _short;

  /// Whether a long name starts with the feature.
  final bool includeFeatureName;

  /// How to label example rows.
  final ExampleName exampleName;

  /// Formats [lineage] with the expanded name from [pickle] when available.
  String reduce(Lineage lineage, [Pickle? pickle]) {
    final names = <String>[
      if (includeFeatureName) ?lineage.feature?.name,
      ?lineage.rule?.name,
      ?lineage.scenario?.name,
      ?lineage.examples?.name,
    ];
    if (lineage.example != null) {
      final number =
          '#${lineage.examplesIndex! + 1}.${lineage.exampleIndex! + 1}';
      names.add(switch (exampleName) {
        ExampleName.pickle => pickle?.name ?? number,
        ExampleName.numberAndPickleIfParameterized
            when pickle != null && pickle.name != lineage.scenario?.name =>
          '$number: ${pickle.name}',
        _ => number,
      });
    } else if (lineage.scenario == null && pickle != null) {
      names.add(pickle.name);
    }
    if (_short) return names.lastOrNull ?? '';
    return names.where((name) => name.isNotEmpty).join(' - ');
  }
}
