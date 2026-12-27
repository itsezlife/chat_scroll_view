/// The gallery the viewer pages through: a window over the chat's media
/// list around the entry opened, its index an entry's place in the whole
/// list, loading neighbours as the reader nears an edge, and following the
/// list as it changes.
///
/// **Seam:** `ChatMediaGallery` (its `GallerySource` face and its state)
/// over a `FakeChatMediaHistory`, events through `RecordingDiagnostics`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaViewerRequest;
import 'package:mpx_ui/mpx_ui.dart' show GalleryMediaKind;

import 'chat_media_support.dart';

// One photo per message, message i holding entry 'i.0'.
List<ChatMediaEntry> _list(int count) => [
  for (var i = 0; i < count; i++) _entry(i),
];

ChatMediaEntry _entry(int messageId, [int item = 0]) => ChatMediaEntry(
  messageId: messageId,
  item: photo('$messageId.$item'),
  sender: 'sender $messageId',
  date: DateTime(2026),
);

void main() {
  late FakeChatMediaHistory history;
  late RecordingDiagnostics diagnostics;

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
  });

  ChatMediaGallery galleryAt(
    int anchor, {
    int count = 300,
    bool withHistory = true,
  }) {
    history = FakeChatMediaHistory({ChatMediaFilter.pictures: _list(count)});
    final gallery = ChatMediaGallery(
      chatId: 'chat-1',
      anchor: _entry(anchor),
      message: [_entry(anchor)],
      history: withHistory ? history : null,
    );
    addTearDown(gallery.dispose);
    return gallery;
  }

  group('the first window', () {
    test('48 each side of the entry opened; the index is its place in the '
        'whole list', () async {
      final gallery = galleryAt(150);
      await gallery.open();

      expect(history.queries.single.kind, 'around');
      expect(history.queries.single.before, 48);
      expect(history.queries.single.after, 48);
      expect(gallery.count, 300);
      expect(gallery.state.data.anchorIndex, 150);
      expect(gallery.state.data.paging, isTrue);
      expect(gallery.itemAt(150)?.id, const MediaItemId('150.0'));
      expect(gallery.indexOf(const MediaItemId('150.0')), 150);
      expect(gallery.state, isA<ChatMediaGalleryState$Idle>());

      final event = diagnostics.whereOp(ChatMediaViewerOp.viewerWindow).single;
      expect(event.correlation.chatId, 'chat-1');
      expect(event.correlation.scrollId, '150');
      expect(event.fields, {
        'filter': 'pictures',
        'load': 'around',
        'skippedBefore': 102,
        'loaded': 97,
        'skippedAfter': 101,
      });
    });

    test('entries not loaded answer null, a placeholder', () async {
      final gallery = galleryAt(150);
      await gallery.open();

      expect(gallery.itemAt(101), isNull);
      expect(gallery.itemAt(102), isNotNull);
      expect(gallery.itemAt(198), isNotNull);
      expect(gallery.itemAt(199), isNull);
    });

    test('while the list is asked, the gallery is the entry opened alone, '
        'with no counter; the list takes over when it answers', () async {
      final gallery = galleryAt(150);
      history.hold = true;
      final opening = gallery.open();

      expect(gallery.state.data.finding, isTrue);
      expect(gallery.counted, isFalse);
      expect(gallery.count, 1);
      expect(gallery.itemAt(0)?.id, const MediaItemId('150.0'));

      history.release();
      await opening;
      expect(gallery.state.data.finding, isFalse);
      expect(gallery.state.data.paging, isTrue);
      expect(gallery.counted, isTrue);
      expect(gallery.count, 300);
      expect(gallery.indexOf(const MediaItemId('150.0')), 150);
    });

    test('neighbours without the counts: indexed from the first held, no '
        'counter; the counts arrive on a change and the index is the '
        "entry's place", () async {
      final gallery = galleryAt(150);
      history.countsKnown = false;
      await gallery.open();

      expect(gallery.state.data.paging, isTrue);
      expect(gallery.counted, isFalse);
      expect(gallery.count, 97);
      expect(gallery.indexOf(const MediaItemId('150.0')), 48);

      history
        ..countsKnown = true
        ..changed();
      await pumpEventQueue();
      expect(gallery.counted, isTrue);
      expect(gallery.count, 300);
      expect(gallery.indexOf(const MediaItemId('150.0')), 150);
    });

    test(
      'without the counts, a side is not taken as exhausted: the reader '
      'near an edge loads more, and the index moves with what arrives',
      () async {
        final gallery = galleryAt(150);
        history.countsKnown = false;
        await gallery.open();

        gallery.loadAround(gallery.indexOf(const MediaItemId('102.0'))!);
        await pumpEventQueue();
        expect([for (final q in history.queries) q.kind], ['around', 'before']);
        expect(gallery.indexOf(const MediaItemId('150.0')), 96);
        expect(gallery.counted, isFalse);
      },
    );

    test('a list with no place for the entry: the message pages alone, '
        'counted', () async {
      history = FakeChatMediaHistory();
      final gallery = ChatMediaGallery(
        chatId: 'chat-1',
        anchor: _entry(7, 1),
        message: [_entry(7), _entry(7, 1)],
        history: history,
      );
      addTearDown(gallery.dispose);
      await gallery.open();

      expect(gallery.state.data.paging, isFalse);
      expect(gallery.counted, isTrue);
      expect(gallery.count, 2);
      expect(gallery.indexOf(const MediaItemId('7.1')), 1);
    });

    test('a list that fails: the message pages alone', () async {
      final gallery = galleryAt(150);
      history.failure = StateError('offline');
      await gallery.open();

      expect(gallery.state, isA<ChatMediaGalleryState$Failed>());
      expect(
        gallery.state.message,
        'Failed to load the media around message 150 of chat chat-1',
      );
      expect(gallery.state.data.paging, isFalse);
      expect(gallery.count, 1);
    });

    test('without a history the message pages alone, asking nothing', () async {
      final gallery = galleryAt(150, withHistory: false);
      await gallery.open();

      expect(history.queries, isEmpty);
      expect(gallery.count, 1);
      expect(gallery.state.data.paging, isFalse);
    });
  });

  group('neighbours', () {
    test('within 28 of an edge, 48 more on that side; the two sides load '
        'at once, and a side that is busy drops the ask', () async {
      final gallery = galleryAt(150);
      await gallery.open();
      history.hold = true;

      gallery.loadAround(125); // 23 from the older edge (102)
      gallery.loadAround(175); // 23 from the newer edge (198)
      gallery.loadAround(124); // older is busy: dropped
      gallery.loadAround(176); // newer is busy: dropped
      expect(
        [for (final q in history.queries.skip(1)) q.kind],
        ['before', 'after'],
      );
      expect(history.queries[1].item, const MediaItemId('102.0'));
      expect(history.queries[1].before, 48);
      expect(history.queries[2].item, const MediaItemId('198.0'));

      history.release();
      await pumpEventQueue();
      expect(gallery.itemAt(54), isNotNull);
      expect(gallery.itemAt(53), isNull);
      expect(gallery.itemAt(246), isNotNull);
      expect(gallery.itemAt(247), isNull);
      expect(gallery.count, 300);
      // Indexes did not move: an entry is where it was.
      expect(gallery.indexOf(const MediaItemId('150.0')), 150);
    });

    test('far from an edge, nothing loads', () async {
      final gallery = galleryAt(150);
      await gallery.open();
      gallery.loadAround(150);
      expect(history.queries, hasLength(1));
    });

    test('an exhausted side asks nothing', () async {
      final gallery = galleryAt(30, count: 60);
      await gallery.open();
      gallery
        ..loadAround(0)
        ..loadAround(59);
      expect(history.queries, hasLength(1));
      expect(gallery.state.data.skippedBefore, 0);
      expect(gallery.state.data.skippedAfter, 0);
    });
  });

  group('live changes', () {
    test(
      'an arrival after the newest raises the count; the indexes stay',
      () async {
        final gallery = galleryAt(150);
        await gallery.open();
        var told = 0;
        gallery.addListener(() => told++);

        history.lists[ChatMediaFilter.pictures]!.add(_entry(300));
        history.changed();
        await pumpEventQueue();

        expect(told, greaterThan(0));
        expect(gallery.count, 301);
        expect(gallery.indexOf(const MediaItemId('150.0')), 150);
      },
    );

    test('an arrival inside the window moves what is after it', () async {
      final gallery = galleryAt(150);
      await gallery.open();

      history.lists[ChatMediaFilter.pictures]!.insert(140, _entry(139, 1));
      history.changed();
      await pumpEventQueue();

      expect(gallery.count, 301);
      expect(gallery.indexOf(const MediaItemId('150.0')), 151);
      expect(gallery.indexOf(const MediaItemId('139.1')), 140);
    });

    test('the entry shown removed is reported, so the viewer closes', () async {
      final gallery = galleryAt(150);
      await gallery.open();
      gallery.loadAround(160);

      history.lists[ChatMediaFilter.pictures]!.removeAt(160);
      history.changed();
      await pumpEventQueue();

      expect(gallery.state.data.shownRemoved, isTrue);
    });

    test('another entry removed: the count falls, nothing closes', () async {
      final gallery = galleryAt(150);
      await gallery.open();

      history.lists[ChatMediaFilter.pictures]!.removeAt(10);
      history.changed();
      await pumpEventQueue();

      expect(gallery.count, 299);
      expect(gallery.state.data.shownRemoved, isFalse);
      expect(gallery.indexOf(const MediaItemId('150.0')), 149);
    });
  });

  test('the strip group is the held entries of one message', () async {
    history = FakeChatMediaHistory({
      ChatMediaFilter.pictures: [
        _entry(0),
        _entry(1),
        _entry(1, 1),
        _entry(1, 2),
        _entry(2),
      ],
    });
    final gallery = ChatMediaGallery(
      chatId: 'chat-1',
      anchor: _entry(1, 1),
      message: [_entry(1), _entry(1, 1), _entry(1, 2)],
      history: history,
    );
    addTearDown(gallery.dispose);
    await gallery.open();

    expect(gallery.state.data.groupOf(2), isNotNull);
    expect(gallery.state.data.groupOf(2)!.start, 1);
    expect(gallery.state.data.groupOf(2)!.length, 3);
    expect(gallery.state.data.groupOf(0)!.length, 1);
  });

  test('disposed while a load runs: its answer changes nothing and throws '
      'nothing', () async {
    history = FakeChatMediaHistory({ChatMediaFilter.pictures: _list(10)});
    final gallery = ChatMediaGallery(
      chatId: 'chat-1',
      anchor: _entry(5),
      message: [_entry(5)],
      history: history,
    );
    history.hold = true;
    unawaited(gallery.open());
    gallery.dispose();

    history.release();
    await pumpEventQueue();
    expect(gallery.state.data.paging, isTrue);
  });

  group('pictures sent as files', () {
    MediaItem document(String id, MediaForm form, {String? mimeType}) =>
        MediaItem(
          id: MediaItemId(id),
          kind: MediaItemKind.file,
          descriptor: ContentDescriptor(
            key: ContentKey.document('doc-$id'),
            mediaForm: form,
            mimeType: mimeType,
          ),
        );
    final still = document('7.0', MediaForm.still, mimeType: 'image/jpeg');
    final video = document('7.1', MediaForm.video, mimeType: 'video/mp4');
    final pdf = document('7.2', MediaForm.unknown, mimeType: 'application/pdf');
    final items = [still, video, pdf];
    MediaViewerRequest tapOn(int index) => MediaViewerRequest(
      messageId: 7,
      items: [for (final item in items) item.id],
      index: index,
      originRect: Rect.zero,
      rectOf: (_) => null,
    );

    test('a photo or a video sent as a file opens the viewer; any other '
        'file does not', () {
      expect(ChatMediaViewer.shows(tapOn(0), items), isTrue);
      expect(ChatMediaViewer.shows(tapOn(1), items), isTrue);
      expect(ChatMediaViewer.shows(tapOn(2), items), isFalse);
    });

    test('an item opened once is in no list, and the viewer that pages '
        'the chat does not show it', () {
      for (final item in [
        MediaItemFixtures.photo(id: 'p', lifetime: MediaLifetime.once),
        MediaItemFixtures.video(id: 'v', lifetime: MediaLifetime.once),
      ]) {
        expect(ChatMediaFilter.of(item), isNull);
        final request = MediaViewerRequest(
          messageId: 1,
          items: [item.id],
          index: 0,
          originRect: Rect.zero,
          rectOf: (_) => null,
        );
        expect(ChatMediaViewer.shows(request, [item]), isFalse);
      }
    });

    test('a picture sent as a file is in the chat\'s files list, the one '
        'a document opens in; any other file, and every '
        'photo, video and GIF, are not', () {
      expect(ChatMediaFilter.of(still), ChatMediaFilter.files);
      expect(ChatMediaFilter.of(video), ChatMediaFilter.files);
      expect(
        ChatMediaFilter.of(document('a', MediaForm.animatedImage)),
        ChatMediaFilter.files,
      );
      expect(ChatMediaFilter.of(pdf), isNull);
      expect(ChatMediaFilter.of(photo('p')), ChatMediaFilter.pictures);
      expect(ChatMediaFilter.of(gif('g')), ChatMediaFilter.animations);
      expect(ChatMediaFilter.files.admits(still), isTrue);
      expect(ChatMediaFilter.files.admits(pdf), isFalse);
      expect(ChatMediaFilter.pictures.admits(still), isFalse);
    });

    test('the viewer opened on a picture document pages the chat\'s '
        'picture documents, its message\'s and the others\', a video '
        'document as a video', () async {
      ChatMediaEntry entry(int messageId, MediaItem item) => ChatMediaEntry(
        messageId: messageId,
        item: item,
        sender: 'Ada',
        date: DateTime(2026),
      );
      final earlier = document('3.0', MediaForm.still, mimeType: 'image/png');
      final later = document('9.0', MediaForm.video, mimeType: 'video/mp4');
      final files = [
        entry(3, earlier),
        entry(7, still),
        entry(7, video),
        entry(9, later),
      ];
      final gallery = ChatMediaGallery(
        chatId: 'chat-1',
        anchor: entry(7, still),
        message: [entry(7, still), entry(7, video)],
        history: FakeChatMediaHistory({
          ChatMediaFilter.pictures: _list(3),
          ChatMediaFilter.files: files,
        }),
      );
      addTearDown(gallery.dispose);
      await gallery.open();
      expect(gallery.count, 4);
      expect(gallery.indexOf(still.id), 1);
      expect(gallery.itemAt(0)!.id, earlier.id);
      expect(gallery.itemAt(1)!.kind, GalleryMediaKind.photo);
      expect(gallery.itemAt(2)!.kind, GalleryMediaKind.video);
      expect(gallery.itemAt(3)!.id, later.id);
      // The strip holds the message's own documents.
      expect(gallery.groupOf(1)?.length, 2);
    });
  });
}
