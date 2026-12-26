/// A sent message's media replaced through the outbox's outbox and its
/// in-process server: the new media shows at once in its place, is applied
/// with the text as one, and a failed upload, a refusal and Cancel editing
/// bring back the version before; over restarts and bursts, with the files
/// of each version kept for as long as something reads them.
///
/// **Seam:** `AppOutbox.chat(...)` bound to a generated chat, over
/// `FakeOutboxTransfers` (the engine's jobs, which outlive a run) and one
/// `ChatServer$Fake`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
const _history = 20;

AttachItem _edited(String id, String file) {
  final key = EditedKeys.keyOf(RecipeAssetId(file)).encoded;
  return AttachItems.photo(id).copyWith(
    edits: ItemEdits(recipe: Uint8List.fromList([1]), files: [EditFile(file)]),
    derived: DerivedOutput(
      localKey: key,
      thumbnailKey: key,
      dimensions: const AttachDimensions(300, 200),
    ),
  );
}

AttachItem _editedVideo(String id) {
  final (cover, overlay) = (
    EditFile('$id-cover.jpg'),
    EditFile('$id-overlay.png'),
  );
  return AttachItems.video(id).copyWith(
    edits: ItemEdits(
      recipe: Uint8List.fromList([1]),
      files: [cover, overlay],
      overlay: overlay,
    ),
    derived: DerivedOutput(
      thumbnailKey: EditedKeys.keyOf(RecipeAssetId(cover.name)).encoded,
      dimensions: const AttachDimensions(300, 200),
    ),
  );
}

PublishSource _source(String id) => PublishSource.prepare(
  PreparationInput('library:$id'),
  const PreparationIntent.file(),
);

const _uploadFailed = PublishJobState.failed(
  stage: PublishStage.upload,
  reason: PublishFailureReason('network'),
  retryable: true,
);

void main() {
  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late OutgoingMedia media;
  late AppOutbox outbox;
  late GeneratedChatDataSource source;
  late ValueNotifier<bool> cut;
  late int rejections;
  late List<MediaKey> letGo;
  late List<String> filesLetGo;

  Future<OutboxChat> boot() async {
    media = OutgoingMedia();
    outbox =
        TestOutbox.over(
            transfers,
            server: server,
            media: media,
            networkCut: cut,
            onMediaLetGo: letGo.addAll,
          )
          ..onEditFilesLetGo = (files) {
            filesLetGo.addAll(files.map((file) => file.name));
          };
    final bound = outbox.chat(_chat);
    source = GeneratedChatDataSource(messageCount: _history);
    bound.addNoticeListener((notice) {
      if (notice case OutboxNotice$EditSettled(
        settlement: EditSettlement$Rejected(),
      )) {
        rejections++;
      }
    });
    await bound.bind(source).restore();
    await pumpEventQueue();
    return bound;
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    cut = ValueNotifier(false);
    rejections = 0;
    letGo = [];
    filesLetGo = [];
  });
  tearDown(() => outbox.dispose());

  ChatMessage$User row([int id = _history]) =>
      source.getMessage(id)! as ChatMessage$User;

  List<PublishJobSnapshot> editJobs() => [
    for (final job in transfers.jobs)
      if (job.publisher == ChatEdits.publisherId &&
          job.state is! PublishJobState$Completed)
        job,
  ];

  Future<void> uploaded() async {
    transfers.setState(
      editJobs().single.id,
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
  }

  /// An album of three photos with a caption, delivered.
  Future<OutboxChat> album() async {
    final bound = await boot();
    final items = [
      for (final id in ['a', 'b', 'c']) _edited(id, '$id.jpg'),
    ];
    bound.sendPlanned(
      [PlannedSend.group(items, form: SendForm.media)],
      bodies: ['caption'],
      sources: {for (final item in items) item.id: _source('${item.id}')},
    );
    await pumpEventQueue();
    transfers.setState(
      transfers.jobs.single.id,
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
    expect(bound.binding.isSendingAt(_history), isFalse);
    return bound;
  }

  Map<String, Map<String, Object?>> stored(OutboxChat bound) =>
      server.messageAt(_chat, bound.binding.serverIdOf(_history))!.media;

  List<String> storedFiles(OutboxChat bound) => [
    for (final item in stored(bound).values)
      const OutgoingMediaItemCodec().decode(item).source!.editedFile!.value,
  ];

  PendingEditOutcome? replace(
    OutboxChat bound,
    int index,
    String id, {
    String? body,
  }) => bound.replaceMedia(
    _history,
    _edited(id, '$id.jpg'),
    replacing: row().media[index].id,
    body: body,
    source: _source(id),
  );

  Future<Set<String>> named() async => {
    for (final file in await SentEdits(
      transfers: transfers,
      messages: TestOutbox.messagesOn(server, media),
      media: media,
    ).files())
      file.name,
  };

  test('the new media shows at once in its place, and is applied with the '
      'caption as one; the date stays', () async {
    final bound = await album();
    final before = row();
    final sentAt = server.history(_chat).last.sentAt;

    replace(bound, 1, 'x', body: 'new caption');
    expect(row().content, 'new caption');
    expect(
      row().media.map((item) => item.id),
      before.media.map((item) => item.id),
    );
    expect(row().media[1], isNot(before.media[1]));
    expect(row().media[0], before.media[0]);
    expect(row().createdAt, before.createdAt);
    expect(bound.binding.isEditPendingAt(_history), isTrue);
    expect(
      editJobs().single.items.single.key.contentKey,
      row().media[1].descriptor.key,
      reason: "the cell's status control follows the edit's upload",
    );
    expect(storedFiles(bound), ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(server.history(_chat).last.body, 'caption');

    await uploaded();
    expect(storedFiles(bound), ['a.jpg', 'x.jpg', 'c.jpg']);
    expect(server.history(_chat).last.body, 'new caption');
    expect(server.history(_chat).last.sentAt, sentAt);
    expect(bound.binding.isEditPendingAt(_history), isFalse);
    expect(row().createdAt, before.createdAt);
    expect(rejections, 0);
    expect(filesLetGo, ['b.jpg'], reason: 'the replaced item');
  });

  test('a spoiler goes with the text, shows at once and is kept by the '
      'server, the other items as they were', () async {
    final bound = await album();
    final before = row();
    bound.edit(_history, 'caption', spoilers: {before.media[1].id: true});
    expect(row().media.map((item) => item.spoiler), [false, true, false]);
    await pumpEventQueue();
    expect(bound.binding.isEditPendingAt(_history), isFalse);
    expect(row().media.map((item) => item.spoiler), [false, true, false]);
    expect(storedFiles(bound), ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(
      server
          .history(_chat)
          .last
          .media
          .values
          .map((item) => const OutgoingMediaItemCodec().decode(item).spoiler),
      [false, true, false],
    );
  });

  test('a refused edit takes its spoiler back', () async {
    final bound = await album();
    server.script(_chat, ChatServerScript.rejectEdit);
    bound.edit(_history, 'caption', spoilers: {row().media[1].id: true});
    await pumpEventQueue();
    expect(row().media.any((item) => item.spoiler), isFalse);
  });

  test('a replaced file stays while a surface over the chat holds the files, '
      'and goes once the last hold is let go', () async {
    final bound = await album();
    final viewer = outbox.holdFiles();
    final editor = outbox.holdFiles();

    replace(bound, 1, 'x');
    await pumpEventQueue();
    await uploaded();
    expect(storedFiles(bound), ['a.jpg', 'x.jpg', 'c.jpg']);
    expect(filesLetGo, isEmpty);

    editor();
    editor();
    expect(filesLetGo, isEmpty, reason: 'the viewer still holds them');
    viewer();
    expect(filesLetGo, ['b.jpg']);
    expect(letGo, hasLength(1));
  });

  for (final (name, end, told) in [
    (
      'a failed upload',
      (OutboxChat _) => transfers.setState(editJobs().single.id, _uploadFailed),
      1,
    ),
    (
      'a refusal',
      (OutboxChat _) {
        server.script(_chat, ChatServerScript.rejectEdit);
        transfers.setState(
          editJobs().single.id,
          const PublishJobState.publishing(),
        );
      },
      1,
    ),
    (
      'Cancel editing',
      (OutboxChat bound) {
        expect(
          bound.binding.cancelEditAt(_history),
          PendingEditCancelOutcome.cancelled,
        );
      },
      0,
    ),
  ]) {
    test('$name brings back the media, the caption and the place in the '
        'album, told $told times, and leaves no job', () async {
      final bound = await album();
      final before = row();
      replace(bound, 1, 'x', body: 'new caption');
      await pumpEventQueue();

      end(bound);
      await pumpEventQueue();

      expect(row().media, before.media);
      expect(row().content, 'caption');
      expect(row().updatedAt, before.updatedAt);
      expect(bound.binding.isEditPendingAt(_history), isFalse);
      expect(rejections, told);
      expect(editJobs(), isEmpty);
      expect(storedFiles(bound), ['a.jpg', 'b.jpg', 'c.jpg']);
      expect(filesLetGo, ['x.jpg'], reason: 'the lost item alone');
      expect(letGo, hasLength(1));
      expect(await named(), {'a.jpg', 'b.jpg', 'c.jpg'});
    });
  }

  test('an edited video an edit brings keeps every file its job reads, and '
      'takes them all with it on a cancel', () async {
    final bound = await album();
    bound.replaceMedia(
      _history,
      _editedVideo('v'),
      replacing: row().media[1].id,
      source: _source('v'),
    );
    await pumpEventQueue();
    expect(row().media[1].kind, MediaItemKind.video);
    expect(await named(), containsAll(['v-cover.jpg', 'v-overlay.png']));

    await outbox.dispose();
    final again = await boot();
    expect(await named(), containsAll(['v-cover.jpg', 'v-overlay.png']));
    again.binding.cancelEditAt(_history);
    await pumpEventQueue();
    expect(filesLetGo, unorderedEquals(['v-cover.jpg', 'v-overlay.png']));
    expect(await named(), {'a.jpg', 'b.jpg', 'c.jpg'});
  });

  for (final step in <PublishJobState>[
    const PublishJobState.preparing(),
    const PublishJobState.uploading(),
    const PublishJobState.publishing(),
  ]) {
    test('a restart while $step shows the edit again and applies it '
        'once', () async {
      final bound = await album();
      cut.value = true;
      replace(bound, 1, 'x', body: 'new caption');
      transfers.setState(editJobs().single.id, step);
      await pumpEventQueue();
      await outbox.dispose();

      final again = await boot();
      expect(again.binding.isEditPendingAt(_history), isTrue);
      expect(row().content, 'new caption');
      expect(row().media, hasLength(3));
      expect(
        media.sources.map((source) => source.editedFile?.value),
        contains('x.jpg'),
        reason: 'its cells read it',
      );

      cut.value = false;
      expect(await named(), {'a.jpg', 'b.jpg', 'c.jpg', 'x.jpg'});
      await uploaded();
      expect(again.binding.isEditPendingAt(_history), isFalse);
      expect(storedFiles(again), ['a.jpg', 'x.jpg', 'c.jpg']);
      expect(rejections, 0);
      expect(filesLetGo, ['b.jpg']);
    });
  }

  test('a cancel after a restart brings back the version before', () async {
    final bound = await album();
    final ids = [for (final item in row().media) item.id];
    replace(bound, 1, 'x', body: 'new caption');
    await pumpEventQueue();
    await outbox.dispose();

    final again = await boot();
    again.binding.cancelEditAt(_history);
    await pumpEventQueue();
    expect(row().content, 'caption');
    expect([for (final item in row().media) item.id], ids);
    expect(await named(), {'a.jpg', 'b.jpg', 'c.jpg'});
  });

  test('a burst of replacements leaves one job with the last one, and the '
      'files of the others go', () async {
    final bound = await album();
    final before = row();
    for (final id in ['x', 'y', 'z']) {
      replace(bound, 1, id);
    }
    await pumpEventQueue();
    expect(editJobs(), hasLength(1));
    expect(editJobs().single.items, hasLength(1));
    expect(filesLetGo, unorderedEquals(['x.jpg', 'y.jpg']));

    bound.binding.cancelEditAt(_history);
    await pumpEventQueue();
    expect(row().media, before.media);
    expect(filesLetGo, unorderedEquals(['x.jpg', 'y.jpg', 'z.jpg']));
  });

  test('two items of an album replaced one after another go as one edit, '
      'also when a restart is between them', () async {
    var bound = await album();
    replace(bound, 0, 'x');
    await pumpEventQueue();
    await outbox.dispose();
    bound = await boot();

    replace(bound, 2, 'y');
    await pumpEventQueue();
    expect(editJobs().single.items, hasLength(2));
    await uploaded();
    expect(storedFiles(bound), ['x.jpg', 'b.jpg', 'y.jpg']);
    expect(filesLetGo, unorderedEquals(['a.jpg', 'c.jpg']));
  });

  test('a text edit over a replacement on its way keeps the new media, and '
      'uploads nothing again', () async {
    final bound = await album();
    final before = row();
    replace(bound, 1, 'x');
    await pumpEventQueue();
    final shown = row().media;

    bound.edit(_history, 'only the text');
    await pumpEventQueue();
    expect(row().media, shown);
    expect(editJobs(), hasLength(1));

    await uploaded();
    expect(storedFiles(bound), ['a.jpg', 'x.jpg', 'c.jpg']);
    expect(server.history(_chat).last.body, 'only the text');
    expect(row().media[0], before.media[0]);
  });

  test('a text edit on its own leaves the media alone, and its refusal '
      'too', () async {
    final bound = await album();
    final before = row();
    server.script(_chat, ChatServerScript.rejectEdit);
    bound.edit(_history, 'only the text');
    expect(row().media, before.media);
    await pumpEventQueue();
    expect(row().media, before.media);
    expect(row().content, 'caption');
    expect(letGo, isEmpty);
    expect(filesLetGo, isEmpty);
  });

  test('an album item deleted while another is replaced stays out, applied '
      'or reverted', () async {
    for (final isApplied in [true, false]) {
      transfers = FakeOutboxTransfers();
      server = ChatServer$Fake(
        seed: TestAccount.seed,
        peerDelay: Duration.zero,
      );
      final bound = await album();
      final gone = row().media[0].id;
      replace(bound, 1, 'x');
      bound.removeItem(_history, gone);
      expect(row().media, hasLength(2));
      if (isApplied) {
        await uploaded();
      } else {
        bound.binding.cancelEditAt(_history);
        await pumpEventQueue();
      }
      expect(row().media.map((item) => item.id), isNot(contains(gone)));
      expect(storedFiles(bound), [
        if (isApplied) 'x.jpg' else 'b.jpg',
        'c.jpg',
      ]);
      if (isApplied) await outbox.dispose();
    }
  });

  test('an item the server did not take out is back where it was; one it did '
      'stays out', () async {
    final bound = await album();
    final shown = [for (final item in row().media) item.id];

    cut.value = true;
    bound.removeItem(_history, shown[1]);
    expect(row().media.map((item) => item.id), [shown[0], shown[2]]);
    await pumpEventQueue();
    expect(row().media.map((item) => item.id), shown);

    cut.value = false;
    server.requests.refusals[ChatServerRequest.removeItem] = 'no';
    bound.removeItem(_history, shown[1]);
    await pumpEventQueue();
    expect(row().media.map((item) => item.id), shown);

    server.requests.refusals.clear();
    bound.removeItem(_history, shown[1]);
    await pumpEventQueue();
    expect(row().media.map((item) => item.id), [shown[0], shown[2]]);
    expect(storedFiles(bound), ['a.jpg', 'c.jpg']);
  });

  test('deleting the item an edit brings cancels the edit first', () async {
    final bound = await album();
    replace(bound, 1, 'x');
    await pumpEventQueue();
    bound.removeItem(_history, row().media[1].id);
    await pumpEventQueue();
    expect(editJobs(), isEmpty);
    expect(storedFiles(bound), ['a.jpg', 'c.jpg']);
    expect(row().media, hasLength(2));
  });

  test('a text message gets its first item, and loses it again on a '
      'cancel', () async {
    final bound = await boot();
    bound.sendText('words');
    await pumpEventQueue();
    PendingEditOutcome? add() => bound.replaceMedia(
      _history,
      _edited('x', 'x.jpg'),
      source: _source('x'),
    );

    expect(add(), isNotNull);
    expect(row().media, hasLength(1));
    bound.binding.cancelEditAt(_history);
    await pumpEventQueue();
    expect(row().media, isEmpty);
    expect(row().content, 'words');

    add();
    await pumpEventQueue();
    await uploaded();
    expect(storedFiles(bound), ['x.jpg']);
    expect(row().media, hasLength(1));
  });

  test('a shipped message takes the new media in the history changes, over '
      'a restart, and the sweep keeps its file', () async {
    Future<ChatMessage$User> shipped() async =>
        (await source.messagesBetween(3, 3)).single as ChatMessage$User;

    final bound = await boot();
    source.upsertMessage(await shipped());
    final before = await shipped();
    expect(
      bound.replaceMedia(
        3,
        _edited('x', 'x.jpg'),
        replacing: before.media.firstOrNull?.id,
        source: _source('x'),
      ),
      isNotNull,
    );
    await uploaded();
    final edited = await shipped();
    await outbox.dispose();

    transfers = FakeOutboxTransfers();
    await boot();
    final read = await shipped();
    expect(read.media, hasLength(1));
    expect(read.media.single.id, edited.media.single.id);
    expect(read.content, before.content);
    expect(read.createdAt, before.createdAt);
    expect(media.sources.single.editedFile?.value, 'x.jpg');
    expect(await named(), {'x.jpg'});
  });

  test('a message still sending takes no edit, and no job is made', () async {
    final bound = await boot();
    final item = AttachItems.photo('a');
    bound.sendPlanned(
      [PlannedSend.single(item, form: SendForm.media)],
      bodies: ['caption'],
      sources: {item.id: _source('a')},
    );
    await pumpEventQueue();
    expect(
      bound.replaceMedia(_history, _edited('x', 'x.jpg'), source: _source('x')),
      isNull,
    );
    expect(editJobs(), isEmpty);
    expect(await named(), isEmpty);
  });

  group('MessageEditCodec with media', () {
    const codec = MessageEditCodec();

    test('round-trips what an edit journals', () async {
      final bound = await album();
      replace(bound, 1, 'x');
      final pending = outbox.edits.pendingIn(_chat).single;
      for (final version in [pending.edit, pending.base]) {
        final decoded = codec.decode(codec.encode(version));
        expect(decoded.outgoingKeys, version.outgoingKeys);
        expect(decoded.media, hasLength(3));
        expect(codec.encode(decoded), codec.encode(version));
      }
    });

    test('an edit journaled on devices decodes, and is written the same', () {
      const journaled =
          r'{"body":"привет\n😀","editedAt":1796117400000000,'
          '"media":[{"item":{"id":"item:a","kind":"photo",'
          '"descriptor":{"key":"document:photo","mediaForm":"still",'
          '"size":[1280,853],"byteSize":120400,"preview":{"raster":"AQID"}}},'
          '"outgoing":{"key":"remote-local%3Aa","kind":"photo","w":4,"h":3,'
          '"bytes":2048,"name":"фото.jpg","spoiler":true,"preview":"AQID"},'
          '"upload":{"from":"remote","fingerprint":"f"}}]}';

      final edit = codec.decode(utf8.encode(journaled));

      expect(edit.body, 'привет\n😀');
      expect(edit.editedAt, DateTime.utc(2026, 12, 1, 9, 30));
      expect(edit.media!.single.outgoing!.fileName, 'фото.jpg');
      expect(edit.media!.single.upload!.fingerprint, 'f');
      expect(utf8.decode(codec.encode(edit)), journaled);
      expect(() => codec.decode(utf8.encode('nope')), throwsFormatException);
    });

    test('an edit journaled before media reads without it', () {
      expect(
        codec.decode(utf8.encode('{"body": "a"}')),
        const MessageEdit(body: 'a'),
      );
    });

    test('a bad field throws a FormatException naming it', () {
      for (final (json, field) in [
        ('{"body": "", "media": 1}', 'media'),
        ('{"body": "", "media": [1]}', 'media'),
        ('{"body": "", "media": [{}]}', 'item'),
        ('{"body": "", "media": [{"item": {}}]}', 'item'),
      ]) {
        expect(
          () => codec.decode(utf8.encode(json)),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains(field),
            ),
          ),
        );
      }
    });
  });
}
