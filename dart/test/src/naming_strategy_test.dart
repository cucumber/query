import 'package:cucumber_query/cucumber_query.dart';
import 'package:test/test.dart';

import '../support/test_data.dart';

void main() {
  test('a document lineage falls back to the pickle name', () {
    final query = loadQuery('minimal');
    final pickle = query.findAllPickles().single;
    final path = query.findLineageBy(pickle)!;
    final document = query.findLineageBy(path.document)!;
    expect(const NamingStrategy.long().reduce(document, pickle), pickle.name);
  });
}
