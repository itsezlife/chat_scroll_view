/// The user's sent files, as the Files page lists and searches them.
///
/// **Seam:** [SentDocumentHistory] through the two contracts it implements
/// (`RecentFiles`, `FileSearchSource`), over the message cache's fake.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/sent_document_history.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

const _me = SelfUser(UserId(1), 'me');
const _work = CachedChatId('work');
const _home = CachedChatId('home');
const _codec = ChatMessageCacheCodec();

MediaItem _item(
  String name, {
  MediaItemKind kind = MediaItemKind.file,
  int? size = 1000,
  bool picture = false,
}) => MediaItem(
  id: MediaItemId(name),
  kind: kind,
  descriptor: ContentDescriptor(
    key: ContentKey.document(name),
    fileName: name,
    byteSize: size,
    thumbnail: picture ? const ThumbnailRef('t') : null,
  ),
);

CachedMessage _message(
  int id,
  DateTime at,
  List<MediaItem> media, {
  SelfUser sender = _me,
}) => _codec.encode(
  ChatMessage$User(
    id: id,
    sender: sender.name,
    senderId: sender.id,
    createdAt: at,
    updatedAt: at,
    content: '',
    media: media,
  ),
);

void main() {
  late FakeMessageCache cache;
  // The files on the device, by media key: '/sent/<name>' unless moved here.
  late Map<MediaKey, String?> places;

  setUp(() {
    cache = FakeMessageCache();
    places = {};
  });

  SentDocumentHistory sent() => SentDocumentHistory(
    cache: cache,
    user: () => _me,
    rowOf: _codec.decode,
    pathOf: (key) async =>
        places.containsKey(key) ? places[key] : '/sent/${key.encoded}',
    monthOf: (date) => '${date.year}-${date.month}',
  );

  // The names a whole reading of [files] gives.
  Future<List<String>> names(
    SentDocumentHistory files, {
    FileSort sort = FileSort.date,
  }) async => switch (await files.page(limit: 100, sort: sort)) {
    RecentFilesOutcome$Page(:final files) => [for (final f in files) f.name],
    _ => const [],
  };

  Future<void> putFive() async {
    await cache.put(_work, [
      _message(1, DateTime(2026, 1, 5), [_item('delta.pdf')]),
      _message(2, DateTime(2026, 3, 5), [_item('alpha.pdf')]),
      _message(3, DateTime(2026, 5, 5), [_item('echo.pdf')]),
    ]);
    await cache.put(_home, [
      _message(1, DateTime(2026, 2, 5), [_item('charlie.pdf')]),
      _message(2, DateTime(2026, 4, 5), [_item('bravo.pdf')]),
    ]);
  }

  RecentFilesContract.run(() async {
    cache = FakeMessageCache();
    places = {};
    await putFive();
    return RecentFilesHarness(
      files: sent(),
      arrangeNothing: cache.clear,
      arrangeFailure: () async => cache.failure = Exception('no storage'),
    );
  });

  FileSearchContract.run(() async {
    cache = FakeMessageCache();
    places = {};
    await cache.put(_work, [
      for (var i = 1; i <= 50; i++)
        _message(i, DateTime(2026, 1, i), [_item('report $i.pdf')]),
    ]);
    return FileSearchHarness(
      source: sent(),
      found: FileSearchQuery('report'),
      unknown: FileSearchQuery('invoice'),
      arrangeFailure: () async => cache.failure = Exception('no storage'),
    );
  });

  test('the files of every chat come newest first, sent, dated by their '
      'message', () async {
    await putFive();
    final files = sent();
    expect(files.kind, RecentFilesKind.sent);
    expect(await names(files), [
      'echo.pdf',
      'bravo.pdf',
      'alpha.pdf',
      'charlie.pdf',
      'delta.pdf',
    ]);
    final page = await files.page(limit: 1) as RecentFilesOutcome$Page;
    expect(page.files.single.modified?.toLocal(), DateTime(2026, 5, 5));
    expect(page.files.single.size, 1000);
  });

  test('only files the user sent: not media, not a peer\'s, not a deleted '
      'message\'s, not one without a size', () async {
    await cache.put(_work, [
      _message(1, DateTime(2026), [
        _item('photo.jpg', kind: MediaItemKind.photo),
        _item('mine.pdf'),
        _item('second.pdf'),
        _item('unknown.pdf', size: null),
      ]),
      _message(2, DateTime(2026), [
        _item('theirs.pdf'),
      ], sender: const SelfUser(UserId(2), 'me')),
      _message(3, DateTime(2026), [_item('deleted.pdf')]),
    ]);
    await cache.delete(_work, [3]);
    expect(await names(sent()), ['mine.pdf', 'second.pdf']);
  });

  test('a file no longer on the device is left out, one sent twice is '
      'listed once, at its last send', () async {
    await cache.put(_work, [
      _message(1, DateTime(2026, 1, 1), [_item('first.pdf')]),
      _message(2, DateTime(2026, 1, 2), [_item('gone.pdf')]),
      _message(3, DateTime(2026, 1, 3), [_item('again.pdf')]),
    ]);
    final keyOf = <String, MediaKey>{
      for (final name in ['first.pdf', 'gone.pdf', 'again.pdf'])
        name: ContentKey.document(name).mediaKey,
    };
    places = {
      keyOf['first.pdf']!: '/same',
      keyOf['gone.pdf']!: null,
      keyOf['again.pdf']!: '/same',
    };
    expect(await names(sent()), ['again.pdf']);
  });

  test('a message that does not decode costs its own files only', () async {
    await cache.put(_work, [
      _message(1, DateTime(2026), [_item('good.pdf')]),
      CachedMessage(
        id: 2,
        sender: _me.name,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        body: 'not json',
      ),
    ]);
    expect(await names(sent()), ['good.pdf']);
  });

  test(
    'a file sent while a reading runs does not repeat or drop one',
    () async {
      await putFive();
      final files = sent();
      final first = await files.page(limit: 2) as RecentFilesOutcome$Page;
      await cache.put(_work, [
        _message(4, DateTime(2026, 6), [_item('new.pdf')]),
      ]);
      // Read again from the start, as a refresh does.
      await files.page(limit: 2);
      final next =
          await files.page(limit: 2, cursor: first.next)
              as RecentFilesOutcome$Page;
      expect(
        [for (final f in next.files) f.name],
        ['alpha.pdf', 'charlie.pdf'],
      );
    },
  );

  test('a search matches names, in sections by month, newest first', () async {
    await cache.put(_work, [
      _message(1, DateTime(2026, 1, 5), [_item('Report A.pdf')]),
      _message(2, DateTime(2026, 2, 5), [_item('notes.txt')]),
      _message(3, DateTime(2026, 3, 5), [_item('report b.pdf')]),
      _message(4, DateTime(2026, 3, 6), [_item('Отчёт report.pdf')]),
    ]);
    final page =
        await sent().search(FileSearchQuery('REPORT'))
            as FileSearchOutcome$Page;
    expect(
      [
        for (final section in page.sections)
          (section.header, [for (final f in section.files) f.name]),
      ].toString(),
      [
        ('2026-3', ['Отчёт report.pdf', 'report b.pdf']),
        ('2026-1', ['Report A.pdf']),
      ].toString(),
    );
  });

  test('letters typed one after another read the messages once', () async {
    await putFive();
    final files = sent();
    await files.page(limit: 10);
    final reads = cache.readCount;
    await files.search(FileSearchQuery('a'));
    await files.search(FileSearchQuery('al'));
    expect(cache.readCount, reads);
  });

  test('a file with a picture names it', () async {
    await cache.put(_work, [
      _message(1, DateTime(2026), [
        _item('photo.png', picture: true),
        _item('plain.pdf'),
      ]),
    ]);
    final files = sent();
    final page = await files.page(limit: 10) as RecentFilesOutcome$Page;
    expect(
      {for (final file in page.files) file.name: files.pictureOf(file)},
      {
        'photo.png': const ContentKey.document('photo.png').mediaKey,
        'plain.pdf': null,
      },
    );
  });
}
