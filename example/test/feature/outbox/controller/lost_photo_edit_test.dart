/// An edited photo that was sent and whose rendered file is gone, over the
/// real transfer engine: it is made again from its edit and its original, and
/// where that cannot be the user is told that the edit is lost before they
/// pick another photo. It never goes unedited on its own.
///
/// **Seam:** [AppOutbox] over `Transfers` with the attach preparation and
/// the kept edits, on real files.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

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
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show MpxStack;
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');

// The row the first message sent takes.
const _row = _messages;
const _messages = 3;
final _file = RecipeAssetId('edit-1.png');

void main() {
  late Directory root;
  late FakeKeyValueStore storage;
  late ChatServer$Fake server;
  late _DiskEncoder encoder;
  late Uint8List picture;
  late AttachSentEdits kept;
  Transfers? transfers;
  AppOutbox? outbox;
  StreamSubscription<void>? following;

  File original() => File('${root.path}/original.png');
  EditFiles directory() => EditFiles.directory('${root.path}/edits');
  File rendered() => File(directory().pathOf(_file)!);

  Future<OutboxChat> boot() async {
    late final SentEdits sent;
    final files = AttachEditFiles(directory(), sent: () => sent.files());
    kept = AttachSentEdits(storage: storage, files: files, encoder: encoder);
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
      preparation: AttachMediaPreparation(
        () => AttachPreparation(
          prepare: (input, intent) async => PreparedMedia(
            kind: PreparedKind.photo,
            path: input.path,
            isOriginal: true,
            byteSize: File(input.path).lengthSync(),
            mimeType: 'image/png',
          ),
          editedFile: directory().pathOf,
          remakeEdited: kept.make,
        ),
      ),
      online: true,
    );
    final media = OutgoingMedia(encodePreview: (bytes) async => bytes);
    final jobs = OutboxTransfers.of(engine);
    final made = outbox = TestOutbox.over(jobs, server: server, media: media)
      ..sentEdits = kept;
    sent = SentEdits(
      transfers: jobs,
      messages: TestOutbox.messagesOn(server, media),
      media: media,
      kept: kept,
    );
    following = sent.follow();
    final bound = made.chat(_chat);
    await bound
        .bind(GeneratedChatDataSource(messageCount: _messages))
        .restore();
    return bound;
  }

  Future<void> close() async {
    await following?.cancel();
    await outbox?.dispose();
    await transfers?.dispose();
    transfers = null;
    outbox = null;
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('lost_edit_');
    Directory('${root.path}/edits').createSync();
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
    final image = await recorder.endRecording().toImage(80, 60);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture = data!.buffer.asUint8List();
    original().writeAsBytesSync(picture);
    storage = FakeKeyValueStore();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    encoder = _DiskEncoder();
  });
  tearDown(() async {
    await close();
    root.deleteSync(recursive: true);
  });

  // The left half of the picture.
  AttachItem edited() => AttachItem(
    id: const AttachItemId('p'),
    source: AttachSource.file(original().path),
    kind: AttachKind.photo,
    edits: ItemEdits(
      recipe: const EditRecipeBytesCodec().encode(
        EditRecipe(
          source: const RecipeSource(MediaDimensions(80, 60)),
          geometry: GeometryPart(
            center: SourcePoint(20, 30),
            size: SourceSize(40, 60),
          ),
        ),
      ),
      files: [EditFile(_file.value)],
    ),
    derived: DerivedOutput(
      localKey: EditedKeys.keyOf(_file).encoded,
      thumbnailKey: EditedKeys.keyOf(_file).encoded,
      dimensions: const AttachDimensions(40, 60),
    ),
  );

  OutgoingMessage send(OutboxChat bound) {
    final item = edited();
    return bound
        .sendPlanned(
          [PlannedSend.single(item, form: SendForm.media)],
          bodies: [''],
          sources: {
            item.id: PublishSource.prepare(
              PreparationInput(item.derived!.localKey!),
              const PreparationIntent.photo(),
            ),
          },
        )
        .single!;
  }

  Future<void> until(FutureOr<bool> Function() condition) async {
    for (var i = 0; !await condition(); i++) {
      if (i > 500) fail('It never came.');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  bool isSent() => server.history(_chat).any((m) => m.media.isNotEmpty);

  Future<void> untilFailed(OutgoingMessage message) => until(
    () => switch (outbox!.outbox
        .byClientMessageId(_chat, message.clientMessageId)
        ?.status) {
      OutgoingStatus$Failed(failure: OutgoingFailure$SourceLost()) => true,
      _ => false,
    },
  );

  Future<SourceBytes?> neverAsked(MediaItemId _, LostSource _) async =>
      fail('The user was asked.');

  test('its original there, the job makes it again and sends the edited one; '
      'then nothing is kept of the edit but the file shown', () async {
    final bound = await boot();
    send(bound);
    await until(isSent);

    expect(encoder.sizes.single, const MediaDimensions(40, 60));
    expect(rendered().existsSync(), isTrue);
    await until(
      () async => await kept.originalsOf([EditFile(_file.value)]) == null,
    );
    expect(rendered().existsSync(), isTrue, reason: 'the message shows it');
  });

  test(
    'made again on a retry, after a restart, once its original is back',
    () async {
      original().deleteSync();
      final message = send(await boot());
      await untilFailed(message);
      await close();
      original().writeAsBytesSync(picture);

      final bound = await boot();
      final outcome = await bound.retryAt(_row, askForSource: neverAsked);
      expect(outcome, OutgoingRetryOutcome.retried);
      await until(isSent);
      expect(encoder.sizes.single, const MediaDimensions(40, 60));
    },
  );

  test('lost, the user is told so before they pick, again when it was no '
      'photo, and the photo they pick is what goes', () async {
    original().deleteSync();
    final bound = await boot();
    final message = send(bound);
    await untilFailed(message);
    final told = <LostSource>[];

    await bound.retryAt(
      _row,
      askForSource: (item, lost) async {
        told.add(lost);
        return SourceBytes.memory(
          told.length == 1 ? Uint8List.fromList([1, 2, 3]) : picture,
        );
      },
    );

    expect(told, [LostSource.edit, LostSource.notAPhoto]);
    await until(isSent);
    expect(encoder.sizes.single, const MediaDimensions(80, 60));
    expect(rendered().existsSync(), isTrue);
  });

  test('lost and nothing picked, nothing is sent', () async {
    original().deleteSync();
    final bound = await boot();
    final message = send(bound);
    await untilFailed(message);

    final outcome = await bound.retryAt(
      _row,
      askForSource: (_, _) async => null,
    );
    expect(outcome, isNull);
    await untilFailed(message);
    expect(isSent(), isFalse);
    expect(encoder.sizes, isEmpty);
  });

  test('an edit that brings one makes it again too', () async {
    final bound = await boot();
    bound.sendText('words');
    await until(() => server.history(_chat).isNotEmpty);
    final item = edited();
    final outcome = bound.replaceMedia(
      _messages,
      item,
      source: PublishSource.prepare(
        PreparationInput(item.derived!.localKey!),
        const PreparationIntent.photo(),
      ),
    );

    expect(outcome, isNotNull);
    await until(rendered().existsSync);
    expect(encoder.sizes.single, const MediaDimensions(40, 60));
    await until(
      () async => await kept.originalsOf([EditFile(_file.value)]) == null,
    );
  });

  test('deleted while it failed, its edit is not kept', () async {
    original().deleteSync();
    final bound = await boot();
    final message = send(bound);
    await untilFailed(message);
    expect(await kept.originalsOf([EditFile(_file.value)]), isNotNull);

    outbox!.outbox.delete(_chat, message.clientMessageId);
    await until(
      () async => await kept.originalsOf([EditFile(_file.value)]) == null,
    );
  });
}

/// Writes its files on disk, as an app's encoder does.
final class _DiskEncoder implements PixelEncoder {
  final FakePixelEncoder _inner = FakePixelEncoder();

  /// The size of every picture encoded.
  List<MediaDimensions> get sizes => [
    for (final request in _inner.requests) request.pixels.size,
  ];

  @override
  Set<StillFormat> get formats => _inner.formats;

  @override
  Future<EncodedPixels> encode(
    PixelImage pixels, {
    required StillFormat format,
    int quality = 87,
    bool alpha = false,
    String? outputPath,
  }) async {
    final encoded = await _inner.encode(
      pixels,
      format: format,
      quality: quality,
      alpha: alpha,
      outputPath: outputPath,
    );
    if (outputPath != null) {
      File(outputPath).writeAsBytesSync(_inner.files[outputPath]!);
    }
    return encoded;
  }
}
