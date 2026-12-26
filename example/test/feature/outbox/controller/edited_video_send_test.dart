/// An edited video from the send on, over the real transfer engine: its job
/// applies the edit, the message shows its cover and how far it is, and plays
/// the file it went out as; never the original.
///
/// **Seam:** [AppOutbox] over `Transfers` with the attach preparation, a
/// scripted transcoder and the outbox's upload transport.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/send_progress.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show MpxStack;
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');

// The row the first message sent takes.
const _row = 3;
final _cover = RecipeAssetId('cover.jpg');
final _overlay = RecipeAssetId('over.png');
final _loop = RecipeAssetId('loop.frames');
final _base = RecipeAssetId('base.frames');
const _video = SourceVideo(
  dimensions: MediaDimensions(1920, 1080),
  duration: Duration(seconds: 20),
  codec: SourceCodec.h264,
  videoBitrate: 8000000,
  frameRate: 30,
);

void main() {
  late Directory root;
  late FakeKeyValueStore storage;
  late ChatServer$Fake server;
  late FakeTranscoder transcoder;
  late OutgoingMedia media;
  late SentFiles sentFiles;
  late GeneratedChatDataSource source;
  late ContentFetcher route;
  late SendProgress progress;
  final known = <MediaKey, MediaDescriptor>{};
  StreamSubscription<void>? watching;
  Transfers? transfers;
  AppOutbox? outbox;
  StreamSubscription<void>? following;

  String picked() => '${root.path}/picked.mov';
  EditFiles edits() => EditFiles.directory('${root.path}/edits');

  AttachPreparation preparation() => AttachPreparation.withPreparer(
    MediaPreparer(
      codec: FakePreparationCodec(),
      transcoder: transcoder,
      outputDirectory: '${root.path}/out',
    ),
    PreparationPolicy.forPlatform(TargetPlatform.android),
    edits: edits(),
  );

  Future<OutboxChat> boot() async {
    final engine = transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: '${root.path}/transfers',
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [
        UploadTransport$Fake(
          ChatServerRequests(),
          latency: Duration.zero,
          partBytes: 1 << 20,
        ),
      ],
      preparation: AttachMediaPreparation(preparation),
      online: true,
    );
    media = OutgoingMedia(
      know: (descriptor) => known[descriptor.key] = descriptor,
      encodePreview: (bytes) async => bytes,
    );
    route = media.route(EditedFetcher(edits()));
    sentFiles = SentFiles(storage);
    media.sentFileOf = sentFiles.whenSent;
    final jobs = OutboxTransfers.of(engine);
    following = sentFiles.follow(jobs.watchJobs(const PublishJobFilter()));
    progress = SendProgress(engine.tracked, madeBytesOf: media.madeBytesOf);
    watching = progress.follow(jobs.watchJobs(const PublishJobFilter()));
    final made = outbox = TestOutbox.over(jobs, server: server, media: media);
    final bound = made.chat(_chat);
    source = GeneratedChatDataSource(messageCount: 3);
    await bound.bind(source).restore();
    return bound;
  }

  Future<void> close() async {
    await following?.cancel();
    await watching?.cancel();
    await outbox?.dispose();
    await transfers?.dispose();
    transfers = null;
    outbox = null;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('edited_video_');
    for (final name in ['out', 'edits']) {
      Directory('${root.path}/$name').createSync();
    }
    File(picked()).writeAsStringSync('original');
    for (final file in [_cover, _overlay, _loop, _base]) {
      File(edits().pathOf(file)!).writeAsStringSync(file.value);
    }
    storage = FakeKeyValueStore();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    transcoder = FakeTranscoder(
      sources: {picked(): _video},
      stepDelay: const Duration(milliseconds: 10),
    );
  });
  tearDown(() async {
    await close();
    root.deleteSync(recursive: true);
  });

  AttachItem edited({bool muted = false}) => AttachItem(
    id: const AttachItemId('v'),
    source: AttachSource.file(picked()),
    kind: AttachKind.video,
    facts: const AttachFacts(name: 'a.mov', byteSize: 20000000),
    edits: ItemEdits(
      recipe: const EditRecipeBytesCodec().encode(
        EditRecipe(
          source: RecipeSource(_video.dimensions, duration: _video.duration),
          video: VideoPart(
            trim: VideoTrim(Duration.zero, const Duration(seconds: 5)),
            muted: muted,
          ),
        ),
      ),
      settings: utf8.encode(
        jsonEncode(
          const ExportSettingsCodec().encode(
            const ExportSettings(videoStep: CompressionPreset.side854),
          ),
        ),
      ),
      files: [EditFile(_cover.value), EditFile(_overlay.value)],
      overlay: EditFile(_overlay.value),
    ),
    derived: DerivedOutput(
      thumbnailKey: EditedKeys.keyOf(_cover).encoded,
      coverKey: EditedKeys.keyOf(_cover).encoded,
      dimensions: const AttachDimensions(854, 480),
      duration: const Duration(seconds: 5),
      byteSize: 1000,
      muted: muted,
    ),
  );

  // A photo with a sticker that moves over it.
  AttachItem movingPhoto() {
    const size = MediaDimensions(1280, 960);
    return AttachItem(
      id: const AttachItemId('p'),
      source: AttachSource.file('${root.path}/picked.jpg'),
      kind: AttachKind.photo,
      facts: const AttachFacts(name: 'a.jpg', byteSize: 20000000),
      edits: ItemEdits(
        recipe: const EditRecipeBytesCodec().encode(
          EditRecipe(source: const RecipeSource(size)),
        ),
        motion: utf8.encode(
          jsonEncode(
            const EditMotionCodec().encode(
              EditMotion(
                overlays: [
                  MovingOverlay(
                    loop: _loop,
                    period: const Duration(seconds: 2),
                    frameRate: 30,
                    center: SourcePoint(100, 100),
                    size: SourceSize(50, 50),
                  ),
                ],
                picture: MotionPicture(
                  file: _base,
                  size: size,
                  duration: const Duration(seconds: 2),
                ),
              ),
            ),
          ),
        ),
        files: [
          for (final file in [_cover, _loop, _base]) EditFile(file.value),
        ],
      ),
      derived: DerivedOutput(
        thumbnailKey: EditedKeys.keyOf(_cover).encoded,
        kind: AttachKind.animation,
        dimensions: const AttachDimensions(854, 640),
        duration: const Duration(seconds: 2),
        byteSize: 1000,
        muted: true,
        animated: true,
      ),
    );
  }

  OutgoingMessage send(
    OutboxChat bound,
    AttachItem item, {
    SendForm form = SendForm.media,
  }) => bound
      .sendPlanned(
        [PlannedSend.single(item, form: form)],
        bodies: [''],
        sources: {
          item.id: PublishSource.prepare(
            preparation().inputOf(item)!,
            AttachPreparation.intentOf(item, const SendOptions()),
          ),
        },
      )
      .single!;

  Future<void> until(FutureOr<bool> Function() condition) async {
    for (var i = 0; !await condition(); i++) {
      if (i > 500) fail('It never came.');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<FetchedContent> fetch(MediaKey key, FetchPart part) => route.fetch(
    FetchRequest(
      descriptor: MediaDescriptor(key: key),
      part: part,
      priority: AssetPriority.visible,
      cancellation: CancellationToken(),
    ),
  );

  Future<Set<String>> named() async => {
    for (final file in await SentEdits(
      transfers: OutboxTransfers.of(transfers!),
      messages: TestOutbox.messagesOn(server, media),
      media: media,
    ).files())
      file.name,
  };

  Future<void> untilSent() =>
      until(() => server.history(_chat).any((m) => m.media.isNotEmpty));

  test('shows its cover and its progress while it is made, then plays the '
      'file it went out as', () async {
    final bound = await boot();
    final message = send(bound, edited());
    final key = message.items.single.localKey.mediaKey;
    final watched = progress.watch(key);
    final shares = <double>[];
    final totals = <int?>[];
    void heard() {
      if (watched.value case final AssetTransfer$Sending value) {
        shares.add(value.fraction!);
        totals.add(value.total);
      }
    }

    watched.addListener(heard);
    addTearDown(() => watched.removeListener(heard));

    final cover = await fetch(key, FetchPart.thumbnail);
    expect((cover as FetchedFile).path, edits().pathOf(_cover));
    // Asked for before there is one.
    final sources = await Future.value(
      media.players((_) => fail('not the original'))(key),
    );
    expect(sources, hasLength(1));
    final file = (await fetch(key, FetchPart.content) as FetchedFile).path;
    expect(file, startsWith('${root.path}/out/'));
    await untilSent();

    expect(shares, [...shares]..sort(), reason: 'it never goes back');
    expect(shares.where((share) => share > 0 && share < 0.5), isNotEmpty);
    expect(shares.last, 1);
    // The bytes beside the ring are the file's, not a scale of their own.
    expect(totals.first, media.madeBytesOf(key));
    expect(totals.last, File(file).lengthSync());
    expect(transcoder.plans.single.duration, const Duration(seconds: 5));
    expect(transcoder.requests.single.edits!.overlay, _overlay);

    // After a restart the message still has both.
    await close();
    await boot();
    expect((await fetch(key, FetchPart.content) as FetchedFile).path, file);
    expect(await named(), contains(_cover.value), reason: 'the row shows it');
  });

  test('a cancel leaves no job, no file and no message', () async {
    final bound = await boot();
    final message = send(bound, edited());
    await until(() => transcoder.requests.isNotEmpty);

    outbox!.outbox.cancel(_chat, message.clientMessageId);
    await until(() => Directory('${root.path}/out').listSync().isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(Directory('${root.path}/out').listSync(), isEmpty);
    expect(
      outbox!.outbox.byClientMessageId(_chat, message.clientMessageId),
      isNull,
    );
    expect(server.history(_chat).any((m) => m.media.isNotEmpty), isFalse);
    expect(File(picked()).readAsStringSync(), 'original');
  });

  test('the cross on its cell stops it too', () async {
    final bound = await boot();
    final key = send(bound, edited()).items.single.localKey.mediaKey;
    await until(() => transcoder.requests.isNotEmpty);
    progress.cancel(key);
    await until(() => Directory('${root.path}/out').listSync().isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(Directory('${root.path}/out').listSync(), isEmpty);
    expect(progress.watch(key).value, AssetTransfer.none);
    expect(server.history(_chat).any((m) => m.media.isNotEmpty), isFalse);
  });

  test('closed in the middle, the app keeps its files and sends it as edited '
      'at the next start', () async {
    send(await boot(), edited());
    await until(() => transcoder.requests.isNotEmpty);
    expect(await named(), {_cover.value, _overlay.value});
    await close();

    await boot();
    expect(await named(), {_cover.value, _overlay.value});
    await untilSent();

    for (final request in transcoder.requests) {
      expect(request.edits, isNotNull);
    }
    expect(transcoder.plans.last.duration, const Duration(seconds: 5));
  });

  test('one with a chosen quality alone shows its progress as it is made again '
      'at the next start', () async {
    final whole = edited();
    final item = whole.copyWith(
      edits: ItemEdits(
        recipe: const EditRecipeBytesCodec().encode(
          EditRecipe(
            source: RecipeSource(_video.dimensions, duration: _video.duration),
          ),
        ),
        settings: whole.edits!.settings,
      ),
      derived: const DerivedOutput(
        dimensions: AttachDimensions(854, 480),
        byteSize: 1000,
      ),
    );
    final key = send(await boot(), item).items.single.localKey.mediaKey;
    await until(() => transcoder.requests.isNotEmpty);
    await close();

    await boot();
    final watched = progress.watch(key);
    final shares = <double>{};
    void heard() {
      if (watched.value case final AssetTransfer$Sending value) {
        shares.add(value.fraction!);
      }
    }

    watched.addListener(heard);
    addTearDown(() => watched.removeListener(heard));
    await untilSent();
    expect(shares.where((share) => share > 0 && share < 0.5), isNotEmpty);
  });

  test('failed and retried, it is still edited', () async {
    final gone = File(edits().pathOf(_overlay)!)..deleteSync();
    final bound = await boot();
    final message = send(bound, edited());
    OutgoingMessage? now() =>
        outbox!.outbox.byClientMessageId(_chat, message.clientMessageId);
    await until(() => now()?.status is OutgoingStatus$Failed);
    expect(transcoder.requests, isEmpty);

    gone.writeAsStringSync('back');
    await bound.retryAt(_row);
    await untilSent();
    expect(transcoder.requests.single.edits!.overlay, _overlay);
  });

  test('sent twice, each is made and has its file', () async {
    final bound = await boot();
    for (var i = 0; i < 2; i++) {
      final key = send(bound, edited()).items.single.localKey.mediaKey;
      expect(await sentFiles.whenSent(key), isNotNull);
    }
    expect(transcoder.requests, hasLength(2));
  });

  test('muted, it goes as an animation', () async {
    final bound = await boot();
    send(bound, edited(muted: true));
    await untilSent();
    final row = server.history(_chat).lastWhere((m) => m.media.isNotEmpty);
    expect(jsonEncode(row.media), contains('animation'));
  });

  test('an animation it makes is a video that plays without sound; a file '
      'of it is one too', () async {
    final bound = await boot();
    for (final item in [edited(muted: true), movingPhoto()]) {
      final sent = send(bound, item).items.single;
      final descriptor = known[sent.localKey.mediaKey]!;
      expect(descriptor.kind, MediaKind.video);
      expect(descriptor.silentLoop, isTrue);
      expect(descriptor.thumbnail, isNotNull);

      final file = send(bound, item, form: SendForm.file).items.single;
      expect(known[file.localKey.mediaKey]!.kind, MediaKind.video);
    }
  });

  test(
    'a photo with something moving shows its still, then plays the video '
    'made of its own files; closed in the middle, every loop is kept',
    () async {
      final key = send(
        await boot(),
        movingPhoto(),
      ).items.single.localKey.mediaKey;
      expect(
        (await fetch(key, FetchPart.thumbnail) as FetchedFile).path,
        edits().pathOf(_cover),
      );
      await until(() => transcoder.requests.isNotEmpty);
      final files = {_cover.value, _loop.value, _base.value};
      expect(await named(), files);
      await close();

      await boot();
      expect(await named(), files);
      await untilSent();
      expect(transcoder.requests.last.edits!.motion!.picture!.file, _base);
      final file = (await fetch(key, FetchPart.content) as FetchedFile).path;
      expect(file, startsWith('${root.path}/out/'));
    },
  );

  test('brought by an edit of a sent message, its job makes it too, and its '
      'files are named until the server has it', () async {
    final bound = await boot();
    source.upsertMessage((await source.messagesBetween(2, 2)).single);
    final item = edited();
    final outcome = bound.replaceMedia(
      2,
      item,
      replacing:
          (source.getMessage(2)! as ChatMessage$User).media.firstOrNull?.id,
      source: PublishSource.prepare(
        preparation().inputOf(item)!,
        AttachPreparation.intentOf(item, const SendOptions()),
      ),
    );
    expect(outcome, isNotNull);
    expect(await named(), {_cover.value, _overlay.value});
    await until(() => !bound.binding.isEditPendingAt(2));

    expect(transcoder.requests.single.edits!.overlay, _overlay);
    expect(transcoder.plans.single.duration, const Duration(seconds: 5));
    // What the next start reads: the message shows the cover alone.
    await close();
    await boot();
    expect(await named(), {_cover.value});
  });

  test('its source reads back as it was written, and nothing else does', () {
    for (final source in [
      OutgoingSource.edited(cover: _cover, files: [_cover, _overlay]),
      const OutgoingSource.edited(cover: null, files: []),
    ]) {
      expect(OutgoingSource.parse(source.encoded), source);
    }
    expect(() => OutgoingSource.parse('edited:only'), throwsFormatException);
  });

  test('a file no job tells of is not waited for forever', () async {
    await boot();
    expect(await sentFiles.whenSent(media.mint()), isNull);
  });
}
