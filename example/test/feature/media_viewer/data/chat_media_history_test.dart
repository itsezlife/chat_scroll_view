/// The demo chat's media lists: the comments and the media messages after
/// them, read as the viewer reads them, and the search that reads the same
/// archive.
///
/// **Seam:** `ScanningChatMediaHistory` over the demo's `CommentsDataSource`
/// and `GeneratedChatDataSource` (both `ChatMessageArchive`s), with
/// `ChatMediaEntries.of`; `ChatMessageSearch.allIds` over the same sources.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_search.dart';
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the comments and media dataset', () {
    late CommentsDataSource source;
    late ScanningChatMediaHistory history;
    late int first;

    setUpAll(() async {
      source = await CommentsDataSource.load(
        tailMedia: SeedMediaMessages.all,
        fetchDelay: Duration.zero,
      );
      history = ScanningChatMediaHistory(
        source: source,
        entriesOf: ChatMediaEntries.of,
      );
      first = source.manifest.totalMessages;
    });

    tearDownAll(() {
      history.dispose();
      source.dispose();
    });

    test('29 photos and videos and one GIF, the albums flattened; files '
        'and link previews in neither list', () async {
      // The counts, once the whole chat is indexed.
      await history.whenIndexed();
      final pictures = await history.around(
        first,
        MediaItemId('$first.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
        after: 0,
      );
      expect(pictures!.skippedBefore, 0);
      expect(pictures.fullCount, 29);

      // The album of ten is the ninth media message; thirteen pictures are
      // before it.
      final ten = await history.around(
        first + 8,
        MediaItemId('${first + 8}.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
        after: 9,
      );
      expect(ten!.skippedBefore, 13);
      expect(ten.entries.map((e) => e.messageId).toSet(), {first + 8});
      expect(ten.entries.first.caption, 'Ten at once.');

      final gifs = await history.around(
        first + 4,
        MediaItemId('${first + 4}.0'),
        filter: ChatMediaFilter.animations,
      );
      expect(gifs!.fullCount, 1);
    });

    test('a photo sent at the tail is the newest picture', () async {
      final id = source.nextInsertId;
      source.insertMessage(
        ChatMessage$User(
          id: id,
          sender: 'Ada',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: '',
          media: [
            MediaItem(
              id: MediaItemId('$id.0'),
              descriptor: BundledPhotos.harbour.descriptor,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      await history.whenIndexed();

      final sent = await history.around(
        id,
        MediaItemId('$id.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
        after: 0,
      );
      expect(sent!.skippedBefore, 29);
      expect(sent.skippedAfter, 0);
      expect(sent.entries.single.sender, 'Ada');
    });
  });

  group('search', () {
    test('reads the whole archive: hits in rows the viewport never '
        'loaded', () async {
      final source = GeneratedChatDataSource(
        messageCount: 600,
        style: GeneratedMessageStyle.lorem,
      );
      addTearDown(source.dispose);

      final hits = await ChatMessageSearch.allIds(
        source,
        'Message 555:',
        isCancelled: () => false,
      );

      expect(hits, [555]);
    });
  });
}
