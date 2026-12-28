/// The sweep of the prepared upload files at the start of the app: a file of
/// an earlier run stays when a job, a message or a draft names it, and nothing
/// goes when one of them cannot be read.
///
/// **Seam:** `AttachWorkFiles.sweep` with what [SentEdits.workFiles] and
/// [AttachEdits.draftedPaths] name, over a real folder.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart' show FakePixelEncoder;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
const _uploadFailed = PublishItemState.failed(
  stage: PublishStage.upload,
  reason: PublishFailureReason('network'),
  retryable: true,
);

/// What the folder's one old file, `out.mp4`, is to the app.
typedef _Row = ({String what, Future<void> Function(_App app) set, bool stays});

void main() {
  final key = OutgoingMedia().mint();

  OutgoingMediaItem item({OutgoingSource? source}) => OutgoingMediaItem(
    mediaKey: key,
    kind: MediaItemKind.video,
    source: source,
  );

  final overlay = RecipeAssetId('over.png');
  final edited = OutgoingSource.edited(cover: null, files: [overlay]);
  AttachItem editedVideo(String path) => AttachItem(
    id: const AttachItemId('v'),
    source: AttachSource.file(path),
    kind: AttachKind.video,
    edits: ItemEdits(recipe: const [1], files: [EditFile(overlay.value)]),
  );

  final table = <_Row>[
    (what: 'named by nothing', set: (app) async {}, stays: false),
    (
      what: 'what a job is sending',
      set: (app) async => app.job(
        [item()],
        sent: PreparedMedia(
          kind: PreparedKind.video,
          path: app.path,
          isOriginal: false,
          byteSize: 1,
        ),
      ),
      stays: true,
    ),
    (
      what: 'the thumbnail of what a job is sending',
      set: (app) async => app.job(
        [item()],
        sent: PreparedMedia(
          kind: PreparedKind.video,
          path: '/elsewhere.mp4',
          isOriginal: true,
          byteSize: 1,
          thumbnailPath: app.path,
        ),
      ),
      stays: true,
    ),
    (
      what: 'what a failed upload is retried from',
      set: (app) async {
        await app.wentOutAs(key, app.path);
        app.job([item()], state: _uploadFailed);
      },
      stays: true,
    ),
    (
      what: 'the file a job is to prepare',
      set: (app) async =>
          app.job([item(source: OutgoingSource.file(app.path))]),
      stays: true,
    ),
    (
      what: 'the original of a video a job applies an edit to',
      set: (app) async {
        await app.kept.keep(editedVideo(app.path));
        app.job([item(source: edited)]);
      },
      stays: true,
    ),
    (
      what: 'what an edit on its way brings',
      set: (app) async => app.edit(item(), app.path),
      stays: true,
    ),
    (
      what: 'what a message went out as, its job over',
      set: (app) async {
        await app.wentOutAs(key, app.path);
        await app.message(item());
      },
      stays: true,
    ),
    (
      what: 'what a message shows',
      set: (app) => app.message(item(source: OutgoingSource.file(app.path))),
      stays: true,
    ),
    (
      what: 'picked in a draft',
      set: (app) => app.draft(AttachSource.file(app.path)),
      stays: true,
    ),
    (
      what: 'named under the folder of before the app moved',
      set: (app) => app.draft(const AttachSource.file('/old/attach/out.mp4')),
      stays: true,
    ),
    // Read, and naming something else.
    (
      what: 'not what the job, the message and the draft name',
      set: (app) async {
        await app.wentOutAs(key, '/work/other.mp4');
        app.job([item(source: const OutgoingSource.file('/a.mp4'))]);
        await app.message(item());
        await app.draft(const AttachSource.file('/b.mp4'));
      },
      stays: false,
    ),
    // Not read.
    (
      what: 'beside a job that cannot be read',
      set: (app) async => app.jobs.add(ChatOutbox.publisherId, Uint8List(1)),
      stays: true,
    ),
    (
      what: 'beside an edit that cannot be read',
      set: (app) async => app.jobs.add(ChatEdits.publisherId, Uint8List(1)),
      stays: true,
    ),
    (
      what: 'beside a failed upload whose file is not known',
      set: (app) async => app.job([item()], state: _uploadFailed),
      stays: true,
    ),
    (
      what: 'beside an edited video whose original is not known',
      set: (app) async => app.job([item(source: edited)]),
      stays: true,
    ),
    (
      what: 'beside a message whose sent file cannot be read',
      set: (app) async {
        await app.wentOutAs(key, '/work/other.mp4', version: 99);
        await app.message(item());
      },
      stays: true,
    ),
    (
      what: 'beside a draft that cannot be read',
      set: (app) async {
        await app.draft(const AttachSource.file('/b.mp4'));
        await app.storage.write(
          AttachDraftStore.namespace,
          'draft.$_chat',
          const StoredValue('{', version: AttachDraftStore.version),
        );
      },
      stays: true,
    ),
    (
      what: 'and the store cannot be read',
      set: (app) async => app.storage.failure = Exception('closed'),
      stays: true,
    ),
  ];
  for (final row in table) {
    test('${row.what}: ${row.stays ? 'it stays' : 'it goes'}', () async {
      final app = _App();
      await row.set(app);

      await AttachWorkFiles(
        app.folder,
        startedAt: DateTime.now().add(const Duration(seconds: 1)),
      ).sweep(
        () async => {
          ...await app.edits.draftedPaths(),
          ...await app.sent.workFiles(app.sentFiles),
        },
      );

      expect(File(app.path).existsSync(), row.stays);
    });
  }
}

/// The parts of an app just started over one old file.
final class _App {
  _App() {
    final root = Directory.systemTemp.createTempSync('work_files_');
    addTearDown(() => root.deleteSync(recursive: true));
    folder = '${root.path}/attach';
    path = '$folder/out.mp4';
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('prepared');
  }

  late final String folder;
  late final String path;

  final FakeKeyValueStore storage = FakeKeyValueStore();
  final _Jobs jobs = _Jobs();
  final ChatServer$Fake server = ChatServer$Fake(
    seed: TestAccount.seed,
    peerDelay: Duration.zero,
  )..open(_chat, nextId: 1);
  late final SentFiles sentFiles = SentFiles(storage);
  late final AttachEdits edits = AttachEdits(
    storage: storage,
    directory: EditFiles.memory(),
    sent: () async => const {},
  );
  late final AttachSentEdits kept = AttachSentEdits(
    storage: storage,
    files: edits.files,
    encoder: FakePixelEncoder(),
  );
  late final SentEdits sent = SentEdits(
    transfers: jobs,
    messages: TestOutbox.messagesOn(server, OutgoingMedia()),
    media: OutgoingMedia(),
    kept: kept,
  );

  void job(
    List<OutgoingMediaItem> items, {
    PreparedMedia? sent,
    PublishItemState state = const PublishItemState.waiting(),
  }) => jobs.add(
    ChatOutbox.publisherId,
    const OutgoingPayloadCodec$Json().encode(
      OutgoingPayload(sender: 'me', body: '', items: items),
    ),
    items: [
      for (final item in items)
        PublishItemSnapshot(
          itemId: item.mediaKey.encoded,
          key: item.mediaKey,
          state: state,
          sent: sent,
        ),
    ],
  );

  void edit(OutgoingMediaItem item, String path) => jobs.add(
    ChatEdits.publisherId,
    const PendingActionRecordCodec().encode(
      PendingActionRecord(
        kind: PendingActionKind.edit,
        chatId: _chat,
        target: '1',
        id: 'e1',
        payload: const MessageEditCodec().encode(
          MessageEdit(
            body: '',
            media: [
              MessageEditItem(
                shown: item.toMediaItem(
                  id: const MediaItemId('m'),
                  localKey: OutgoingMediaItem.localKeyOf(item.mediaKey),
                ),
                outgoing: item,
                upload: MessageEditUpload(
                  PublishSource.prepare(
                    PreparationInput(path),
                    const PreparationIntent.video(),
                  ),
                ),
              ),
            ],
          ),
        ),
        base: const MessageEditCodec().encode(const MessageEdit(body: '')),
      ),
    ),
  );

  Future<void> message(OutgoingMediaItem item) => server.send(
    ChatServerSend(
      chatId: _chat,
      clientMessageId: 'c1',
      sender: 'me',
      body: '',
      media: {'m': const OutgoingMediaItemCodec().encode(item)},
    ),
  );

  Future<void> draft(AttachSource source) async {
    await edits.openDraft(_chat);
    await edits.drafts.write(
      _chat,
      AttachDraft(
        items: [
          AttachItem(
            id: const AttachItemId('d'),
            source: source,
            kind: AttachKind.video,
          ),
        ],
      ),
    );
  }

  /// As the run before learnt from its job.
  Future<void> wentOutAs(MediaKey key, String path, {int? version}) async {
    final following = SentFiles(storage).follow(
      Stream.value([
        PublishJobSnapshot(
          id: const PublishJobId.parse('before'),
          tag: _chat,
          publisher: ChatOutbox.publisherId,
          createdAt: DateTime.utc(2026),
          state: const PublishJobState.uploading(),
          items: [
            PublishItemSnapshot(
              itemId: 'm',
              key: key,
              state: const PublishItemState.waiting(),
              sent: PreparedMedia(
                kind: PreparedKind.video,
                path: path,
                isOriginal: false,
                byteSize: 1,
              ),
            ),
          ],
        ),
      ]),
    );
    await pumpEventQueue();
    await following.cancel();
    if (version == null) return;
    for (final MapEntry(:key, :value) in storage.entries.entries) {
      final [namespace, name] = key.split(':');
      await storage.write(
        namespace,
        name,
        StoredValue(value.value, version: version),
      );
    }
  }
}

/// The jobs a journal holds at the start.
final class _Jobs implements OutboxTransfers {
  final List<PublishJobSnapshot> _jobs = [];
  final Map<PublishJobId, Uint8List> _payloads = {};

  void add(
    String publisher,
    Uint8List payload, {
    List<PublishItemSnapshot> items = const [],
  }) {
    final id = PublishJobId.parse('job-${_jobs.length}');
    _payloads[id] = payload;
    _jobs.add(
      PublishJobSnapshot(
        id: id,
        tag: _chat,
        publisher: publisher,
        createdAt: DateTime.utc(2026),
        state: const PublishJobState.uploading(),
        items: items,
      ),
    );
  }

  @override
  Stream<List<PublishJobSnapshot>> watchJobs(PublishJobFilter filter) =>
      Stream.value([
        for (final job in _jobs)
          if (job.publisher == filter.publisher) job,
      ]);

  @override
  Uint8List? payloadOf(PublishJobId id) => _payloads[id];

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
