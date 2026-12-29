import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import '../support/test_data.dart';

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

  test('a rule retains both backgrounds and its enclosing feature', () {
    final query = loadQuery('rules-backgrounds');
    final pickle = query.findAllPickles().first;
    final path = query.findLineageBy(pickle)!;
    expect(path.background!.steps.first.text, 'an order for "eggs"');
    expect(path.ruleBackground!.steps.first.text, 'an order for "batteries"');
    expect(query.findLineageBy(path.rule!)!.scenario, isNull);
    expect(query.findLineageBy(path.scenario!)!.rule, same(path.rule));
    expect(query.findLineageBy(path.feature!)!.document, same(path.document));
  });
}
