import 'package:chat_scroll_view_example/src/backend/fake/fixtures/discussion_authors.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/legacy_senders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the imported discussion has the two sides the bundled one has', () {
    for (final author in ['Hixie', 'gnprice', 'jmagman', 'Nobody', '']) {
      expect(
        LegacySenders.areTheImporter(author),
        DiscussionAuthors.isDemoUser(author),
        reason: author,
      );
    }
    expect(LegacySenders.areTheImporter('Hixie'), isTrue);
    expect(LegacySenders.areTheImporter('Nobody'), isFalse);
  });
}
