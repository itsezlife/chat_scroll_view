/// A video (or a photo made into one) that was sent with an edit and whose
/// made file is gone, over the real transfer engine: every way to send it
/// again makes it again from its original and its edit. What it was picked as
/// never goes, no file is asked for in its place, and one that cannot be made
/// stays failed and is told as lost.
///
/// **Seam:** [AppOutbox] over `Transfers` with the attach preparation, a
/// scripted transcoder and the outbox's upload transport.
library;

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
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show MpxStack;
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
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
  late ChatServer$Fake server;
  late FakeTranscoder transcoder;
  late _LosesFiles lossy;
  late int told;
  late GeneratedChatDataSource source;
  Transfers? transfers;
  AppOutbox? outbox;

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
      preparation: lossy,
      online: true,
    );
    final made = outbox = TestOutbox.over(
      OutboxTransfers.of(engine),
      server: server,
      media: OutgoingMedia(encodePreview: (bytes) async => bytes),
    );
    final bound = made.chat(_chat);
    bound.addNoticeListener((notice) {
      if (notice case OutboxNotice$EditLost()) told++;
    });
    source = GeneratedChatDataSource(messageCount: 3);
    await bound.bind(source).restore();
    return bound;
  }

  // The row of the message sent last: a retry moves it to the tail.
  int newest() => source.newestKnownId!;

  Future<void> close() async {
    await outbox?.dispose();
    await transfers?.dispose();
    transfers = null;
    outbox = null;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('lost_video_');
    for (final name in ['out', 'edits']) {
      Directory('${root.path}/$name').createSync();
    }
    File(picked()).writeAsStringSync('original');
    for (final file in [_cover, _overlay, _loop, _base]) {
      File(edits().pathOf(file)!).writeAsStringSync(file.value);
    }
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    transcoder = FakeTranscoder(sources: {picked(): _video});
    lossy = _LosesFiles(AttachMediaPreparation(preparation));
    told = 0;
  });
  tearDown(() async {
    await close();
    root.deleteSync(recursive: true);
  });

  AttachItem video({
    VideoPart? part,
    bool drawn = false,
    CompressionPreset? step,
    String id = 'v',
  }) => AttachItem(
    id: AttachItemId(id),
    source: AttachSource.file(picked()),
    kind: AttachKind.video,
    facts: const AttachFacts(name: 'a.mov', byteSize: 20000000),
    edits: ItemEdits(
      recipe: const EditRecipeBytesCodec().encode(
        EditRecipe(
          source: RecipeSource(_video.dimensions, duration: _video.duration),
          video: part,
        ),
      ),
      settings: step == null
          ? null
          : utf8.encode(
              jsonEncode(
                const ExportSettingsCodec().encode(
                  ExportSettings(videoStep: step),
                ),
              ),
            ),
      files: [
        if (drawn) ...[EditFile(_cover.value), EditFile(_overlay.value)],
      ],
      overlay: drawn ? EditFile(_overlay.value) : null,
    ),
    derived: DerivedOutput(
      thumbnailKey: drawn ? EditedKeys.keyOf(_cover).encoded : null,
      dimensions: const AttachDimensions(854, 480),
      duration: const Duration(seconds: 5),
      byteSize: 1000,
      muted: part?.muted ?? false,
    ),
  );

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

  AttachItem trimmed({String id = 'v'}) => video(
    id: id,
    part: VideoPart(trim: VideoTrim(Duration.zero, const Duration(seconds: 5))),
  );

  final items = <String, (AttachItem Function(), SendForm)>{
    'trimmed': (trimmed, SendForm.media),
    'muted': (() => video(part: const VideoPart(muted: true)), SendForm.media),
    'drawn over': (() => video(drawn: true), SendForm.media),
    'of a chosen quality': (
      () => video(step: CompressionPreset.side854),
      SendForm.media,
    ),
    'drawn over, sent as a file': (() => video(drawn: true), SendForm.file),
    'a photo that moves': (movingPhoto, SendForm.media),
  };

  Map<AttachItemId, PublishSource> sourcesOf(List<AttachItem> items) => {
    for (final item in items)
      item.id: PublishSource.prepare(
        preparation().inputOf(item)!,
        AttachPreparation.intentOf(item, const SendOptions()),
      ),
  };

  OutgoingMessage send(
    OutboxChat bound,
    AttachItem item, [
    SendForm form = SendForm.media,
  ]) => bound
      .sendPlanned(
        [PlannedSend.single(item, form: form)],
        bodies: [''],
        sources: sourcesOf([item]),
      )
      .single!;

  Future<void> until(bool Function() condition) async {
    for (var i = 0; !condition(); i++) {
      if (i > 500) fail('It never came.');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  OutgoingStatus? statusOf(OutgoingMessage message) =>
      outbox!.outbox.byClientMessageId(_chat, message.clientMessageId)?.status;

  Future<void> untilFailed(OutgoingMessage message) =>
      until(() => statusOf(message) is OutgoingStatus$Failed);

  bool isSent() => server.history(_chat).any((m) => m.media.isNotEmpty);

  Future<void> untilSent() => until(isSent);

  Future<SourceBytes?> neverAsked(MediaItemId _, LostSource lost) async =>
      fail('The user was asked for the $lost.');

  void expectMadeAgain(int before) {
    expect(transcoder.requests.length, greaterThan(before));
    for (final request in transcoder.requests) {
      expect(request.edits, isNotNull);
    }
  }

  final ways = <String, Future<void> Function(OutboxChat, OutgoingMessage)>{
    'Retry': (bound, message) async =>
        bound.retryAt(newest(), askForSource: neverAsked),
    'the status control of its cell': (_, message) async =>
        transfers!.tracked.download(message.items.single.localKey.mediaKey),
    'Retry after a restart': (_, message) async {
      await close();
      await (await boot()).retryAt(newest(), askForSource: neverAsked);
    },
  };

  for (final MapEntry(key: name, value: (item, form)) in items.entries) {
    for (final MapEntry(key: way, value: again) in ways.entries) {
      test('$name, its made file gone: $way makes it again', () async {
        lossy.lose = 1;
        final bound = await boot();
        final message = send(bound, item(), form);
        await untilFailed(message);
        final before = transcoder.requests.length;

        await again(bound, message);
        await untilSent();
        expectMadeAgain(before);
        expect(told, 0);
      });
    }

    test('$name, its original gone too: it stays failed and is told as '
        'lost', () async {
      lossy.lose = 1;
      final bound = await boot();
      final message = send(bound, item(), form);
      await untilFailed(message);
      File(picked()).deleteSync();
      transcoder.sources.clear();
      for (final file in [_loop, _base]) {
        File(edits().pathOf(file)!).deleteSync();
      }

      await bound.retryAt(newest(), askForSource: neverAsked);
      await until(() => told > 0);
      expect(statusOf(message), isA<OutgoingStatus$Failed>());
      expect(told, 1);
      expect(isSent(), isFalse);
    });
  }

  test(
    'in an album only the file of the one picked as it is is asked for',
    () async {
      lossy.lose = 2;
      final other = File('${root.path}/other.mov')..writeAsStringSync('other');
      transcoder.sources[other.path] = _video;
      final plain = AttachItem(
        id: const AttachItemId('plain'),
        source: AttachSource.file(other.path),
        kind: AttachKind.video,
        facts: const AttachFacts(name: 'b.mov', byteSize: 20000000),
      );
      final bound = await boot();
      final items = [plain, trimmed()];
      final message = bound
          .sendPlanned(
            [PlannedSend.group(items, form: SendForm.media)],
            bodies: [''],
            sources: sourcesOf(items),
          )
          .single!;
      await untilFailed(message);
      await until(() => lossy.lose == 0);

      final asked = <MediaItemId>[];
      // The one picked as it is may fail only after the first retry.
      while (!isSent()) {
        await until(
          () => isSent() || statusOf(message) is OutgoingStatus$Failed,
        );
        if (isSent()) break;
        await bound.retryAt(
          newest(),
          askForSource: (item, lost) async {
            asked.add(item);
            expect(lost, LostSource.file);
            return SourceBytes.memory(Uint8List(8));
          },
        );
      }
      expect(asked, [message.items.first.id]);
      expect(
        transcoder.requests.where((request) => request.edits != null).length,
        2,
      );
    },
  );

  test(
    'brought by an edit of a sent message: the message keeps what it had',
    () async {
      lossy.lose = 1;
      final bound = await boot();
      bound.sendText('words');
      await until(() => server.history(_chat).isNotEmpty);
      final item = trimmed();
      bound.replaceMedia(3, item, source: sourcesOf([item])[item.id]);
      await until(() => !bound.binding.isEditPendingAt(3));

      expect(isSent(), isFalse);
    },
  );
}

/// Deletes what [_inner] made, for as many items as [lose] says: a cache
/// folder the system emptied.
final class _LosesFiles implements MediaPreparation {
  _LosesFiles(this._inner);

  final MediaPreparation _inner;
  int lose = 0;

  @override
  PreparationHandle prepare(PreparationInput input, PreparationIntent intent) =>
      _Losing(this, _inner.prepare(input, intent));
}

final class _Losing implements PreparationHandle {
  _Losing(this._owner, this._inner);

  final _LosesFiles _owner;
  final PreparationHandle _inner;

  @override
  ValueListenable<double> get progress => _inner.progress;

  @override
  late final Future<PreparedMedia> result = _inner.result.then((media) {
    if (_owner.lose > 0) {
      _owner.lose--;
      File(media.path).deleteSync();
    }
    return media;
  });

  @override
  Future<void> cancel() => _inner.cancel();
}
