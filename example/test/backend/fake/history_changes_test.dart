import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime.utc(2026, 12);

  group('a change', () {
    test('round-trips through its stored form', () {
      const codec = HistoryChangeCodec();
      final changes = [
        const HistoryChange.deleted(),
        HistoryChange.revised(editedAt: at, body: 'b'),
        HistoryChange.revised(
          editedAt: at,
          removedItems: const {'item:1', 'item:2'},
        ),
        HistoryChange.revised(
          editedAt: at,
          media: const {
            'item:1': {
              'key': 'k',
              'sizes': [1, 2],
            },
          },
        ),
      ];

      for (final change in changes) {
        expect(codec.decode(codec.encode(change)), change);
      }
    });

    test('a stored form missing a field or of an unknown kind throws a '
        'FormatException naming it', () {
      const codec = HistoryChangeCodec();
      Matcher naming(String field) => throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(field),
        ),
      );

      expect(() => codec.decode(const {}), naming('kind'));
      expect(() => codec.decode(const {'kind': 'moved'}), naming('kind'));
      expect(() => codec.decode(const {'kind': 'revised'}), naming('editedAt'));
      expect(
        () => codec.decode(const {
          'kind': 'revised',
          'editedAt': 1,
          'removedItems': [1],
        }),
        naming('removedItems'),
      );
      for (final media in [
        1,
        {'item:1': 1},
      ]) {
        expect(
          () =>
              codec.decode({'kind': 'revised', 'editedAt': 1, 'media': media}),
          naming('media'),
        );
      }
    });

    test('new media stay over later edits; a removed item is out, and back '
        'once an edit brings it again', () {
      const first = {'n': 1};
      const second = {'n': 2};
      final changes = HistoryChanges();
      HistoryChange$Revised after(HistoryChange change) {
        changes.record(1, change);
        return changes.all[1]! as HistoryChange$Revised;
      }

      after(
        HistoryChange.revised(
          editedAt: at,
          media: const {'item:a': first, 'item:b': first},
        ),
      );
      expect(after(HistoryChange.revised(editedAt: at, body: 'x')).media, {
        'item:a': first,
        'item:b': first,
      });
      final removed = after(
        HistoryChange.revised(editedAt: at, removedItems: const {'item:a'}),
      );
      expect(removed.media, {'item:b': first});
      expect(removed.removedItems, {'item:a'});
      final again = after(
        HistoryChange.revised(editedAt: at, media: const {'item:a': second}),
      );
      expect(again.media, {'item:b': first, 'item:a': second});
      expect(again.removedItems, isEmpty);
    });

    test('a delete wins over any edit; a later edit keeps the earlier text '
        'it does not replace and adds its removed items', () {
      final changes = HistoryChanges()
        ..record(1, HistoryChange.revised(editedAt: at, body: 'first'))
        ..record(
          1,
          HistoryChange.revised(
            editedAt: at.add(const Duration(minutes: 1)),
            removedItems: const {'item:a'},
          ),
        )
        ..record(2, HistoryChange.revised(editedAt: at, body: 'x'))
        ..record(2, const HistoryChange.deleted())
        ..record(2, HistoryChange.revised(editedAt: at, body: 'y'));

      expect(
        changes.all[1],
        HistoryChange.revised(
          editedAt: at.add(const Duration(minutes: 1)),
          body: 'first',
          removedItems: const {'item:a'},
        ),
      );
      expect(changes.isDeleted(2), isTrue);
    });
  });

  group('a source following the kept changes', () {
    late CommentsDataSource source;
    late int newest;

    setUp(() async {
      source = await CommentsDataSource.load(tailMedia: SeedMediaMessages.all);
      newest = source.newestKnownId!;
    });

    tearDown(() => source.dispose());

    ChatMessage$User? read(List<IChatMessage> messages, int id) =>
        switch (messages.where((message) => message.id == id).firstOrNull) {
          final ChatMessage$User message => message,
          _ => null,
        };

    test('leaves a deleted message out of the open window, every fetch and '
        'every scan, and ends the chat before a deleted newest one', () async {
      // The newest shipped album of more than one item.
      final shipped = (await source.openWindow(
        0,
        newest - 1,
      )).lastWhere((message) => message.media.length > 1);
      final album = shipped.id;
      final removed = shipped.media.first.id;
      source.followHistoryChanges(
        HistoryChanges({
          newest: const HistoryChange.deleted(),
          3: const HistoryChange.deleted(),
          album: HistoryChange.revised(
            editedAt: at,
            body: 'edited caption',
            removedItems: {'$removed'},
          ),
        }),
      );

      expect(source.newestKnownId, newest - 1);
      final chunk = album - album % 64;
      for (final messages in [
        await source.openWindow(album - 5, newest),
        await source.fetchRange(fromId: chunk, toId: chunk + 63),
        await source.messagesBetween(album - 5, newest),
      ]) {
        expect(read(messages, newest), isNull);
        final edited = read(messages, album)!;
        expect(edited.content, 'edited caption');
        expect(edited.updatedAt, at.toLocal());
        expect(edited.media.map((item) => item.id), [
          for (final item in shipped.media)
            if (item.id != removed) item.id,
        ]);
      }
      expect(read(await source.messagesBetween(0, 10), 3), isNull);
      expect(read(await source.messagesBetween(0, 10), 4), isNotNull);
    });

    test('a change the server records later shows on the next read', () async {
      final changes = HistoryChanges();
      source.followHistoryChanges(changes);
      expect(read(await source.messagesBetween(0, 10), 7), isNotNull);

      changes.record(7, const HistoryChange.deleted());

      expect(read(await source.messagesBetween(0, 10), 7), isNull);
    });
  });
}
