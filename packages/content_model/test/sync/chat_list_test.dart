import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

DateTime _at(int minute) => DateTime.utc(2026, 1, 1, 0, minute);

CachedChatId _id(int n) => CachedChatId('chat.$n');

ChatSummary _summary(
  int n, {
  int? top,
  int unread = 0,
  ChatFolder folder = ChatFolder.main,
  int? pinned,
}) => ChatSummary(
  chat: _id(n),
  title: 'title',
  unreadCount: unread,
  folder: folder,
  pinnedRank: pinned,
  topMessage: ChatTopMessage(
    id: top ?? n,
    sender: 'peer',
    date: _at(top ?? n),
    preview: MessagePreview.text('p'),
    outgoing: false,
  ),
);

CachedMessage _row(int id) => CachedMessage(
  id: id,
  sender: 'peer',
  createdAt: _at(id),
  updatedAt: _at(id),
  body: 'b',
);

final class _H {
  _H(this.async, {List<ChatSummary> server = const []}) {
    server.forEach(source.putChat);
    engine = SyncEngine(source: source, store: store);
    list = ChatList(engine: engine, store: store, source: source, pageSize: 2)
      ..addListener(() => notified++);
  }

  final FakeAsync async;
  final FakeSyncSource source = FakeSyncSource(date: _at(0));
  final FakeSyncStore store = FakeSyncStore();
  late final SyncEngine engine;
  late final ChatList list;
  int notified = 0;

  List<CachedChatId> get order => [for (final s in list.value) s.chat];

  void flush() => async.flushMicrotasks();
}

void main() {
  test('shows the cached list before any network, in order', () {
    fakeAsync((async) {
      final h = _H(async);
      h.store.apply(
        SyncApplication(
          state: SyncState(pts: 0, date: _at(0)),
          chats: [_summary(1), _summary(3), _summary(2, pinned: 0)],
        ),
      );
      h.flush();
      h.source.gate.pause();

      h.list.load();
      h.flush();

      expect(h.order, [_id(2), _id(3), _id(1)]);
      expect(h.source.chatPageRequests, isEmpty);
    });
  });

  test('follows the engine: a new message moves its chat up', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1), _summary(2)]);
      h.list.load();
      h.engine.launched();
      h.flush();
      expect(h.order, [_id(2), _id(1)]);

      h.source.append([
        SyncUpdate.newMessage(
          _id(1),
          _row(10),
          preview: MessagePreview.text('ten'),
        ),
      ]);
      h.flush();

      expect(h.order, [_id(1), _id(2)]);
      expect(h.list.value.first.unreadCount, 1);
    });
  });

  test('a chat removed leaves the list', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1), _summary(2)]);
      h.engine.launched();
      h.flush();

      h.source.append([SyncUpdate.chatRemoved(_id(1))]);
      h.flush();

      expect(h.order, [_id(2)]);
    });
  });

  test('a chat an update names that the list lacks is fetched, inserted', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1)]);
      h.engine.launched();
      h.flush();
      h.source.putChat(_summary(5, top: 20, unread: 1));

      h.source.append([
        SyncUpdate.newMessage(
          _id(5),
          _row(20),
          preview: MessagePreview.text('x'),
        ),
      ]);
      h.flush();

      expect(h.order, [_id(5), _id(1)]);
      expect(h.list.value.first, _summary(5, top: 20, unread: 1));
    });
  });

  test('pages to the end when no page brings a chat it lacks', () {
    fakeAsync((async) {
      final h = _H(async, server: [for (var n = 1; n <= 5; n++) _summary(n)]);
      h.engine.launched();
      h.flush();
      // The engine's first page already brought every chat: the pages add
      // none, so the list walks to the end.
      expect(h.order, hasLength(5));

      int? added;
      h.list.loadMore().then((n) => added = n);
      h.flush();

      expect(added, 0);
      expect(h.list.hasMore, isFalse);
      expect(h.source.chatPageRequests, [
        null,
        null,
        const PageToken('2'),
        const PageToken('4'),
      ]);
    });
  });

  test('a page adds the chats the list lacks and the engine stores them', () {
    fakeAsync((async) {
      final h = _H(async);
      h.engine.launched();
      h.flush();
      for (var n = 1; n <= 3; n++) {
        h.source.putChat(_summary(n));
      }

      int? added;
      h.list.loadMore().then((n) => added = n);
      h.flush();

      expect(added, 2);
      expect(h.order, [_id(3), _id(2)]);
      expect(h.list.hasMore, isTrue);
      expect(h.store.applied.last.chats, [_summary(3), _summary(2)]);

      h.list.loadMore().then((n) => added = n);
      h.flush();
      expect(added, 1);
      expect(h.list.hasMore, isFalse);
      expect(h.order, [_id(3), _id(2), _id(1)]);
    });
  });

  test('a page keeps a chat the list has: the log keeps it current', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1)]);
      h.engine.launched();
      h.flush();
      h.source.append([SyncUpdate.readInbox(_id(1), maxId: 1, stillUnread: 0)]);
      h.flush();
      final current = h.list.value.single;
      h.source.putChat(_summary(1, unread: 9));

      h.list.loadMore();
      h.flush();

      expect(h.list.value.single, current);
    });
  });

  test('one page request at a time', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1)]);
      h.source.gate.pause();

      final first = h.list.loadMore();
      final second = h.list.loadMore();
      h.flush();

      expect(identical(first, second), isTrue);
      expect(h.source.chatPageRequests, [null]);
    });
  });

  test('a folder view holds its own chats and notifies on its changes', () {
    fakeAsync((async) {
      final h = _H(
        async,
        server: [
          _summary(1),
          _summary(2, folder: ChatFolder.archive),
          _summary(3),
        ],
      );
      final main = h.list.folder(ChatFolder.main);
      final archive = h.list.folder(ChatFolder.archive);
      var archiveNotified = 0;
      archive.addListener(() => archiveNotified++);
      h.engine.launched();
      h.flush();
      expect([for (final s in main.value) s.chat], [_id(3), _id(1)]);
      expect([for (final s in archive.value) s.chat], [_id(2)]);
      expect(archiveNotified, 1);

      h.source.append([
        SyncUpdate.newMessage(
          _id(1),
          _row(9),
          preview: MessagePreview.text('x'),
        ),
      ]);
      h.flush();

      expect([for (final s in main.value) s.chat], [_id(1), _id(3)]);
      expect(archiveNotified, 1);
      expect(identical(h.list.folder(ChatFolder.main), main), isTrue);
    });
  });

  test('notifies once per change, never for an equal list', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1)]);
      h.engine.launched();
      h.flush();
      final before = h.notified;

      h.source.append([const SyncUpdate.unknown('future')]);
      h.flush();

      expect(h.notified, before);
    });
  });

  test('after dispose it hears nothing', () {
    fakeAsync((async) {
      final h = _H(async, server: [_summary(1)]);
      h.engine.launched();
      h.flush();
      h.list.dispose();

      h.source.append([
        SyncUpdate.newMessage(
          _id(1),
          _row(9),
          preview: MessagePreview.text('x'),
        ),
      ]);
      h.flush();

      expect(h.list.value.single.topMessage?.id, 1);
    });
  });

  test('reads the stored filters, then follows the engine\'s', () {
    fakeAsync((async) {
      final h = _H(async);
      final stored = ChatFilters([
        ChatFilter(id: const ChatFilterId(1), title: 'Stored'),
      ]);
      final heard = ChatFilters([
        ChatFilter(id: const ChatFilterId(2), title: 'Heard'),
      ]);
      h.store.apply(
        SyncApplication(
          state: SyncState(pts: 0, date: _at(0)),
          filters: stored,
        ),
      );
      h.flush();
      var changes = 0;
      h.list.filters.addListener(() => changes++);

      h.list.load();
      h.flush();
      expect(h.list.filters.value, stored);

      h.engine.launched();
      h.flush();
      h.source.append([SyncUpdate.filters(heard)]);
      h.flush();
      expect(h.list.filters.value, heard);
      expect(changes, 2);

      h.source.append([SyncUpdate.filters(heard)]);
      h.flush();
      expect(changes, 2, reason: 'equal filters do not notify');
    });
  });
}
