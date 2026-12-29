/// Find related Cucumber Messages in a test run.
///
/// Pass each envelope to `Query.update` to look up scenarios, results,
/// attachments, and Gherkin source locations as the run progresses.
library;

export 'src/lineage.dart' show Lineage;
export 'src/naming_strategy.dart' show ExampleName, NamingStrategy;
export 'src/query.dart' show Query;
