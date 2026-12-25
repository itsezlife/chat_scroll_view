/// An edited photo from the send on: what its message shows and uploads is
/// the edited file, through a failure, a retry and a restart, and the file is
/// kept for as long as anything reads it.
///
/// **Seam:** [AppOutbox] over the outbox's fake transfers and the outbox
/// server, with the media registry over a fake fetcher.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' as editor;
import 'package:mpx_library/mpx_library.dart' show LibraryKeys;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
final _file = RecipeAssetId('edit-1.jpg');
final _key = EditedKeys.keyOf(_file);

AttachItem _edited(AttachItem item) => item.copyWith(
  edits: ItemEdits(
    recipe: Uint8List.fromList([1, 2]),
    files: [EditFile(_file.value)],
  ),
  derived: DerivedOutput(
    localKey: _key.encoded,
    thumbnailKey: _key.encoded,
    dimensions: const AttachDimensions(300, 200),
  ),
);

void main() {
  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late OutgoingMedia media;
  late AppOutbox outbox;

  AppOutbox boot() {
    media = OutgoingMedia();
    return outbox = TestOutbox.over(transfers, server: server, media: media);
  }

  Future<OutboxChat> open() async {
    final bound = outbox.chat(_chat);
    await bound.bind(GeneratedChatDataSource(messageCount: 20)).restore();
    return bound;
  }

  Set<String> named(Set<EditFile> files) => {
    for (final file in files) file.name,
  };

  Future<Set<String>> sent() async => named(
    await SentEdits(
      transfers: transfers,
      messages: TestOutbox.messagesOn(server, media),
      media: media,
    ).files(),
  );

  OutgoingMediaItem journaled() => const OutgoingPayloadCodec$Json()
      .decode(transfers.payloadOf(transfers.jobs.single.id)!)
      .items
      .single;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    boot();
  });
  tearDown(() => outbox.dispose());

  void send(
    OutboxChat bound,
    AttachItem item, {
    SendForm form = SendForm.media,
  }) => bound.sendPlanned(
    [PlannedSend.single(item, form: form)],
    bodies: [''],
    sources: {
      item.id: PublishSource.prepare(
        PreparationInput(item.derived?.localKey ?? 'library'),
        const PreparationIntent.file(),
      ),
    },
  );

  for (final form in [SendForm.media, SendForm.file]) {
    test('the message sent as ${form.name} names the edited file, its size '
        'and its picture; the original is nowhere in it', () async {
      final bound = await open();
      send(
        bound,
        _edited(AttachItems.photo('p', width: 4000, height: 3000)),
        form: form,
      );
      await pumpEventQueue();

      final item = journaled();
      expect(item.source, OutgoingSource.key(_key));
      expect((item.width, item.height), (300, 200));
      expect(item.byteSize, isNull, reason: "the original's is not known");
      expect(
        transfers.requests.single.items.single.fingerprint,
        isNull,
        reason: "never taken for an earlier upload of the original's",
      );
    });
  }

  test('an unedited photo goes from where it was picked', () async {
    final bound = await open();
    send(bound, AttachItems.photo('p', width: 4000, height: 3000));
    await pumpEventQueue();

    final item = journaled();
    final source = item.source;
    expect(
      source,
      isA<OutgoingSource$Key>().having(
        (source) => LibraryKeys.read(source.key),
        'asset',
        isNotNull,
      ),
    );
    expect((item.width, item.height), (4000, 3000));
    expect(await sent(), isEmpty);
  });

  test('its file is named while it is sent, after a failure, over a '
      'restart, through the retry and once it is delivered', () async {
    send(await open(), _edited(AttachItems.photo('p')));
    await pumpEventQueue();
    expect(await sent(), {_file.value}, reason: 'sending');

    final job = transfers.jobs.single.id;
    transfers.setState(
      job,
      const PublishJobState.failed(
        stage: PublishStage.upload,
        reason: PublishFailureReason('network'),
        retryable: true,
      ),
    );
    await pumpEventQueue();
    await outbox.dispose();
    boot();
    expect(await sent(), {_file.value}, reason: 'restarted, chat not opened');

    await open();
    await pumpEventQueue();
    expect(journaled().source, OutgoingSource.key(_key));
    expect(media.sources, contains(OutgoingSource.key(_key)));

    expect(transfers.retry(job), isTrue);
    transfers.setState(job, const PublishJobState.publishing());
    await pumpEventQueue();
    expect(server.history(_chat).last.media, isNotEmpty);
    await outbox.dispose();
    transfers = FakeOutboxTransfers();
    boot();
    expect(await sent(), {_file.value}, reason: 'the message reads it');
  });

  test('a job that cannot be read answers a failure, not a shorter list', () {
    transfers.publish(
      PublishRequest(
        tag: _chat,
        publisher: 'chat.send',
        payload: Uint8List.fromList([1]),
        items: const [],
      ),
    );

    expect(sent(), throwsFormatException);
  });

  test("the row's first frame has the edited picture: its small preview is "
      'read from the file, and the file is not held in memory', () async {
    final root = Directory.systemTemp.createTempSync('edited_');
    addTearDown(() => root.deleteSync(recursive: true));
    final files = editor.EditFiles.directory(root.path);
    await files.write(_file, Uint8List.fromList(List.filled(5000, 7)));
    final warmed = <MediaDescriptor>[];
    final media = OutgoingMedia(
      warmPreview: (descriptor) async => warmed.add(descriptor),
      encodePreview: (picture) async =>
          Uint8List.fromList([picture.length ~/ 1000]),
    );
    final route = media.route(EditedFetcher(files));
    final key = media.mint();
    final descriptor = MediaDescriptor(key: key);
    media.know(key, OutgoingSource.key(_key), descriptor: descriptor);

    await media.readPreview(descriptor);
    await media.readPreview(descriptor);

    expect(warmed, hasLength(1));
    expect(media.keptPreviewOf(key), [5]);
    final drawn = await route.fetch(
      FetchRequest(
        descriptor: descriptor,
        part: FetchPart.thumbnail,
        priority: AssetPriority.visible,
        cancellation: CancellationToken(),
      ),
    );
    expect(drawn, isA<FetchedFile>(), reason: 'the cell reads the file');
  });
}
