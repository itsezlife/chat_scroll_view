import 'dart:async';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeFetcher;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 20;

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;
  late GeneratedChatDataSource source;

  AppOutbox outboxOver(FakeOutboxTransfers transfers) => TestOutbox.over(
    transfers,
    server: server,
    latency: TestOutbox.editLatency,
  );

  Future<OutboxChat> openChat({AppOutbox? over}) async {
    final bound = (over ?? demo).chat(chat);
    await bound.bind(source).restore();
    return bound;
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = outboxOver(transfers);
    source = GeneratedChatDataSource(messageCount: history);
  });

  tearDown(() async {
    await demo.dispose();
  });

  OutgoingStatus statusOf(OutboxChat bound, String clientMessageId) => demo
      .outbox
      .byClientMessageId(chat, ClientMessageId(clientMessageId))!
      .status;

  String bodyAtOf(GeneratedChatDataSource of, int id) =>
      switch (of.getMessage(id)) {
        final ChatMessage$User message => message.content,
        _ => '',
      };

  String bodyAt(int id) => bodyAtOf(source, id);

  PreparedMedia prepared(String path) => PreparedMedia(
    kind: PreparedKind.photo,
    path: path,
    isOriginal: false,
    byteSize: 100,
  );

  test('a text sent at the tail shows its row at once and is sent at the '
      'next id, with no twin from its echo', () async {
    final bound = await openChat();

    final message = bound.sendText('hello')!;

    expect(message.position, history);
    expect(bodyAt(history), contains('hello'));
    expect(source.identityOf!(source.getMessage(history)!), isNotNull);

    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(source.getMessage(history), isNotNull);
    expect(source.identityOf!(source.getMessage(history)!), isNull);
    expect(bodyAt(history), contains('hello'));
    expect(source.newestKnownId, history, reason: 'the echo added no twin');
    expect(server.nextIdOf(chat), history + 1);
  });

  test('the end of an action is heard once by a listener added twice, and no '
      'more once it is taken off', () async {
    await openChat();
    final ended = <ActionSettlement>[];
    void hear(ActionSettlement settlement) => ended.add(settlement);
    demo
      ..addActionSettledListener(hear)
      ..addActionSettledListener(hear);
    Future<void> act() async {
      demo.actions.put(chat, ChatAction.pinChat(pinned: ended.isEmpty));
      await pumpEventQueue();
    }

    await act();
    expect(ended, hasLength(1));
    demo.removeActionSettledListener(hear);
    await act();
    expect(ended, hasLength(1));
  });

  test('a sent message is the session\'s user\'s, on its way and once sent, '
      'whatever the outbox does to its row', () async {
    const me = TestAccount.me;
    ChatMessage$User rowAt(int id) =>
        source.getMessage(id)! as ChatMessage$User;
    final bound = await openChat();
    server.script(chat, ChatServerScript.peer);
    bound.sendPlanned(
      [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
      bodies: ['photo'],
      prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
    );
    expect(rowAt(history).senderId, me.id);
    await pumpEventQueue();

    // The peer's took the id; the row moved below it.
    expect(rowAt(history).isFrom(me.id), isFalse);
    expect(rowAt(history + 1).senderId, me.id);
    expect(rowAt(history + 1).sender, me.name);

    transfers.setState(
      transfers.jobs.single.id,
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
    expect(source.identityOf!(rowAt(history + 1)), isNull, reason: 'sent');
    expect(rowAt(history + 1).senderId, me.id);
  });

  test('a sent message reads as sent at the date the server stored it, not '
      'as edited', () async {
    final bound = await openChat();

    bound.sendText('hello');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await pumpEventQueue();

    final sent = source.getMessage(history)!;
    expect(source.identityOf!(sent), isNull, reason: 'confirmed');
    expect(sent.createdAt, server.history(chat).last.sentAt.toLocal());
    expect(
      sent.updatedAt,
      sent.createdAt,
      reason: 'a sent message is not edited',
    );
  });

  test('a peer posting while a send uploads takes its id: the outgoing row '
      'moves up by one, then is sent there, with no twin', () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.peer);

    final message = bound
        .sendPlanned(
          [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
          bodies: ['photo'],
          prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
        )
        .single!;
    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      const OutgoingStatus.uploading(),
    );
    final row = demo.outbox.byClientMessageId(chat, message.clientMessageId)!;
    expect(row.position, history + 1);
    expect(source.getMessage(history)!.sender, ChatServer$Fake.peerName);
    expect(bodyAt(history + 1), contains('photo'));

    final job = transfers.jobs.single.id;
    transfers.setState(job, const PublishJobState.publishing());
    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(source.newestKnownId, history + 1);
    expect(source.identityOf!(source.getMessage(history + 1)!), isNull);
  });

  test('a peer the server stored first is delivered once, below the sent '
      'message, which keeps the id it was sent at', () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.conflict);

    final message = bound.sendText('mine')!;
    await pumpEventQueue();
    await Future<void>.delayed(Duration.zero);
    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(bodyAt(history), contains('mine'));
    expect(source.getMessage(history + 1)!.sender, ChatServer$Fake.peerName);
    expect(source.newestKnownId, history + 1);
    // The server numbered the peer first: the map says so.
    expect(bound.binding.serverIdOf(history), history + 1);
    expect(bound.binding.serverIdOf(history + 1), history);
  });

  test('a rejection leaves the message failed in the tail', () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.reject);

    final message = bound.sendText('nope')!;
    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      isA<OutgoingStatus>().having((s) => s.name, 'name', 'failed'),
    );
    expect(bodyAt(history), contains('nope'));
    expect(source.identityOf!(source.getMessage(history)!), isNotNull);
  });

  group('a failed message stays in place', () {
    Future<OutgoingMessage> failedPhoto(OutboxChat bound) async {
      final message = bound
          .sendPlanned(
            [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
            bodies: ['failed photo'],
            prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
          )
          .single!;
      await pumpEventQueue();
      transfers.setState(
        transfers.jobs.single.id,
        const PublishJobState.failed(
          stage: PublishStage.upload,
          reason: PublishFailureReason('network'),
          retryable: true,
        ),
      );
      await pumpEventQueue();
      return message;
    }

    test('later sends are confirmed below it, a peer lands below them, and '
        'it never moves; the echoes add no twin', () async {
      final bound = await openChat();
      final failed = await failedPhoto(bound);

      bound.sendText('next');
      await pumpEventQueue();
      bound.sendText('after');
      await pumpEventQueue();
      server.postPeer(chat);
      await pumpEventQueue();

      expect(bodyAt(history), contains('failed photo'));
      expect(source.isHeld(history), isTrue);
      expect(bodyAt(history + 1), contains('next'));
      expect(bodyAt(history + 2), contains('after'));
      expect(source.getMessage(history + 3)!.sender, ChatServer$Fake.peerName);
      expect(source.newestKnownId, history + 3, reason: 'no twin');
      expect(
        statusOf(bound, failed.clientMessageId),
        const OutgoingStatus.failed(OutgoingFailure.network()),
      );
      // The server never numbered the failed one.
      expect(bound.binding.serverIdOf(history + 1), history);
      expect(bound.binding.serverIdOf(history + 3), history + 2);
    });

    test('a retry brings it back at the end, its old id left a hole', () async {
      final bound = await openChat();
      final failed = await failedPhoto(bound);
      bound.sendPlanned(
        [PlannedSend.single(AttachItems.photo('p2'), form: SendForm.media)],
        bodies: ['uploading photo'],
        prepared: {const AttachItemId('p2'): prepared('/p2.jpg')},
      );
      await pumpEventQueue();
      expect(bodyAt(history), contains('failed photo'));
      expect(bodyAt(history + 1), contains('uploading photo'));

      expect(
        await bound.binding.retry(failed.clientMessageId),
        OutgoingRetryOutcome.retried,
      );

      expect(source.pendingRemovalIds, {history});
      expect(bodyAt(history + 1), contains('uploading photo'));
      expect(bodyAt(history + 2), contains('failed photo'));
      expect(source.newestKnownId, history + 2);
    });

    test('a delete removes it, and nothing shifts', () async {
      final bound = await openChat();
      final failed = await failedPhoto(bound);
      bound.sendText('next');
      await pumpEventQueue();

      expect(
        bound.binding.deleteOutgoingAt(history),
        OutgoingCancelOutcome.cancelled,
      );

      expect(source.pendingRemovalIds, {history});
      expect(bodyAt(history + 1), contains('next'));
      expect(
        demo.outbox.byClientMessageId(chat, failed.clientMessageId),
        isNull,
      );
    });

    test('after a restart it comes back where it was, held', () async {
      final storage = FakeKeyValueStore();
      await demo.dispose();
      demo = TestOutbox.over(
        transfers,
        server: server,
        positions: OutgoingPositionStore(storage),
        localIds: LocalIdStore(storage),
        latency: TestOutbox.editLatency,
      );
      final bound = await openChat();
      final failed = await failedPhoto(bound);
      bound.sendText('next');
      await pumpEventQueue();

      // The next run: the binding puts the server's message back at its
      // local id, the failed one's id free; the outbox puts it back there.
      final history2 = GeneratedChatDataSource(messageCount: history);
      addTearDown(history2.dispose);
      final restarted = TestOutbox.over(
        transfers,
        server: server,
        positions: OutgoingPositionStore(storage),
        localIds: LocalIdStore(storage),
        latency: TestOutbox.editLatency,
      );
      addTearDown(restarted.dispose);
      await restarted.chat(chat).bind(history2).restore();

      expect(
        restarted.outbox
            .byClientMessageId(chat, failed.clientMessageId)
            ?.position,
        history,
      );
      expect(history2.isHeld(history), isTrue);
      expect(bodyAtOf(history2, history + 1), contains('next'));
      expect(history2.newestKnownId, history + 1);
    });
  });

  test('a denial fails the message and tells the chat', () async {
    final denied = <CapabilityAction>[];
    final bound = demo.chat(chat);
    final binding = bound.bind(source)
      ..addDeniedListener((action, _) => denied.add(action));
    await binding.restore();
    server.script(chat, ChatServerScript.deny);

    final message = bound.sendText('nope')!;
    await pumpEventQueue();

    expect(
      statusOf(bound, message.clientMessageId),
      const OutgoingStatus.failed(
        OutgoingFailure.denied(CapabilityAction.sendText),
      ),
    );
    expect(denied, [CapabilityAction.sendText]);
  });

  test(
    "a denial reaches its own chat's screen, not the one opened last",
    () async {
      final deniedHere = <CapabilityAction>[];
      final deniedThere = <CapabilityAction>[];
      final here = demo.chat(chat);
      await (here.bind(
        source,
      )..addDeniedListener((action, _) => deniedHere.add(action))).restore();
      final otherSource = GeneratedChatDataSource(messageCount: history);
      addTearDown(otherSource.dispose);
      await (demo.chat(const ChatId('other')).bind(otherSource)
            ..addDeniedListener((action, _) => deniedThere.add(action)))
          .restore();
      server.script(chat, ChatServerScript.deny);

      here.sendText('nope');
      await pumpEventQueue();

      expect(deniedHere, [CapabilityAction.sendText]);
      expect(deniedThere, isEmpty);
    },
  );

  test('after a restart pendingFor puts the messages still sending back at '
      'the tail', () async {
    final bound = await openChat();
    final message = bound
        .sendPlanned(
          [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
          bodies: ['photo'],
          prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
        )
        .single!;
    await pumpEventQueue();
    await demo.dispose();

    // The next run: the same engine journal, a fresh history.
    source = GeneratedChatDataSource(messageCount: history);
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = outboxOver(transfers);
    await openChat();

    final restored = demo.outbox.byClientMessageId(
      chat,
      message.clientMessageId,
    )!;
    expect(restored.position, history);
    expect(restored.status, const OutgoingStatus.uploading());
    expect(bodyAt(history), contains('photo'));
    expect(restored.items.single.localKey, message.items.single.localKey);
  });

  test('a restored message whose payload does not decode gets a failed row '
      'in the tail, which Delete takes away', () async {
    transfers.seed(
      PublishRequest(
        tag: ChatOutbox.tagOf(chat, const ClientMessageId('old')),
        items: const [],
        payload: Uint8List.fromList([1, 2, 3]),
        publisher: ChatOutbox.publisherId,
        idempotencyKey: 'old',
        orderingGroup: chat,
      ),
      state: const PublishJobState.awaitingPublisher(),
    );

    await openChat();

    final restored = demo.outbox.byClientMessageId(
      chat,
      const ClientMessageId('old'),
    )!;
    expect(
      restored.status,
      const OutgoingStatus.failed(OutgoingFailure.unknown()),
    );
    expect(source.identityOf!(source.getMessage(restored.position)!), 'old');

    demo.outbox.delete(chat, const ClientMessageId('old'));
    expect(source.getMessage(restored.position), isNull);
  });

  test(
    'a lost source asks the host for the file and retries with it',
    () async {
      final bound = await openChat();
      final message = bound
          .sendPlanned(
            [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
            bodies: ['photo'],
            prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
          )
          .single!;
      await pumpEventQueue();
      final job = transfers.jobs.single.id;
      transfers.setState(
        job,
        const PublishJobState.failed(
          stage: PublishStage.upload,
          reason: PublishFailureReason('sourceLost'),
          retryable: true,
        ),
        items: {
          '${message.items.single.id}': const PublishItemState.failed(
            stage: PublishStage.upload,
            reason: PublishFailureReason('sourceLost'),
            retryable: true,
          ),
        },
      );
      await pumpEventQueue();
      final asked = <MediaItemId>[];

      final outcome = await bound.retryAt(
        history,
        askForSource: (item, _) async {
          asked.add(item);
          return SourceBytes.memory(Uint8List(3));
        },
      );

      expect(outcome, OutgoingRetryOutcome.retried);
      expect(asked, [message.items.single.id]);
      expect(transfers.retriedItems.single.$2, '${message.items.single.id}');
    },
  );

  test('the outbox reads the chat capabilities the screen passes, and folds '
      'nothing when no screen is open', () async {
    final capabilities = listen.ValueNotifier(
      const ChatCapabilities().copyWith(
        slowMode: SlowMode.active(
          interval: const Duration(minutes: 1),
          nextSendAt: DateTime.now().add(const Duration(minutes: 1)),
        ),
      ),
    );
    addTearDown(capabilities.dispose);
    final bound = demo.chat(chat);
    final binding = bound.bind(source);
    final stopFollowing = binding.followCapabilities(capabilities);
    await binding.restore();

    expect(bound.sendText('held'), isNull);

    stopFollowing();
    expect(bound.sendText('free'), isNotNull);
  });

  test(
    'the echo of a sent message is matched by its client message id',
    () async {
      final diagnostics = RecordingDiagnostics.install();
      final bound = await openChat();

      bound.sendText('hello');
      await pumpEventQueue();

      expect(
        diagnostics.events.where((e) => e.op == OutboxOp.echoMatched),
        isNotEmpty,
      );
    },
  );

  test("an outgoing message's events reach the journal, where its logs follow "
      'its client message id', () async {
    final journal = DiagnosticsJournal.memory();
    addTearDown(journal.dispose);
    final previous = ChatDiagnostics.current;
    ChatDiagnostics.current = journal.chatDiagnostics;
    addTearDown(() => ChatDiagnostics.current = previous);
    final bound = await openChat();
    server.script(chat, ChatServerScript.conflict);

    final message = bound.sendText('logged')!;
    await pumpEventQueue();

    final filter = JournalFilter.ofOutgoing(message.clientMessageId);
    final ops = [
      for (final record in journal.records)
        if (filter.matchesBesidesLevel(record)) record.op,
    ];
    expect(ops, containsAll(['accepted', 'fakeServer', 'published']));
    expect(bound.binding.clientMessageIdAt(history), message.clientMessageId);
    expect(
      [for (final record in journal.records) record.fields.values].join(),
      isNot(contains('logged')),
      reason: 'no message text in the journal',
    );
  });

  group('media rows', () {
    List<MediaItem> mediaAt(int id) => switch (source.getMessage(id)) {
      final ChatMessage$User message => message.media,
      _ => const [],
    };

    OutgoingMessage sendAlbum(OutboxChat bound) => bound
        .sendPlanned(
          [
            PlannedSend.group([
              AttachItems.photo('p1', width: 400, height: 300),
              AttachItems.photo('p2'),
            ], form: SendForm.media),
          ],
          bodies: ['two'],
          prepared: {
            const AttachItemId('p1'): prepared('/p1.jpg'),
            const AttachItemId('p2'): prepared('/p2.jpg'),
          },
        )
        .single!;

    test("a media send's row carries its items by the outbox's item ids "
        'and local keys, with what the picker knew of them', () async {
      final bound = await openChat();

      final message = sendAlbum(bound);

      final media = mediaAt(message.position);
      expect(
        [for (final item in media) item.id],
        [for (final item in message.items) item.id],
      );
      expect(
        [for (final item in media) item.descriptor.key],
        [for (final item in message.items) item.localKey],
      );
      expect(media.first.kind, MediaItemKind.photo);
      expect(media.first.descriptor.size, const ContentSize(400, 300));
      expect(bodyAt(message.position), 'two');
    });

    test(
      "each item's upload is tracked under the key its cell reads",
      () async {
        final bound = await openChat();

        final message = sendAlbum(bound);

        final request = transfers.requests.single;
        expect(
          [for (final item in request.items) item.key],
          [for (final item in message.items) item.localKey.mediaKey],
        );
        expect([
          for (final item in request.items) item.key,
        ], everyElement(predicate<MediaKey>(OutgoingMedia.isOutgoing)));
      },
    );

    test('an item dropped by its cross leaves the row, which stays the '
        "outbox's", () async {
      final bound = await openChat();
      final message = sendAlbum(bound);
      await pumpEventQueue();

      transfers.cancelUpload(
        transfers.jobs.single.id,
        '${message.items.first.id}',
      );
      await pumpEventQueue();

      final row = source.getMessage(message.position)!;
      expect(
        [for (final item in mediaAt(message.position)) item.id],
        [message.items.last.id],
      );
      expect(source.identityOf!(row), message.clientMessageId);
    });

    test('the sent row keeps its media', () async {
      final bound = await openChat();
      final message = sendAlbum(bound);
      await pumpEventQueue();

      transfers.setState(
        transfers.jobs.single.id,
        const PublishJobState.publishing(),
      );
      await pumpEventQueue();

      expect(
        statusOf(bound, message.clientMessageId),
        const OutgoingStatus.sent(),
      );
      expect(mediaAt(history), hasLength(2));
    });

    test('an attached sound is music in its row, in whichever form it was '
        'sent', () async {
      final bound = await openChat();
      const song = AttachItem(
        id: AttachItemId('song'),
        source: AttachSource.file('/music/Morning.mp3'),
        kind: AttachKind.audio,
        facts: AttachFacts(
          name: 'Morning.mp3',
          byteSize: 2000,
          mimeType: 'audio/mpeg',
          duration: Duration(seconds: 90),
        ),
      );
      for (final form in SendForm.values) {
        final [sent] = bound.sendPlanned(
          [PlannedSend.single(song, form: form)],
          bodies: [''],
          prepared: {song.id: prepared('/music/Morning.mp3')},
        );
        final [item] = mediaAt(sent!.position);
        expect(item.kind, MediaItemKind.audio, reason: form.name);
        expect(item.descriptor.duration, const Duration(seconds: 90));
        expect(item.descriptor.fileName, 'Morning.mp3');
      }
    });

    test(
      'an attached sound is of the type its file is, not of any other\'s',
      () async {
        final bound = await openChat();
        for (final (name, type) in [
          ('a.ogg', 'audio/ogg'),
          ('b.flac', 'audio/flac'),
        ]) {
          final song = AttachItem(
            id: AttachItemId(name),
            source: AttachSource.file('/music/$name'),
            kind: AttachKind.audio,
            facts: AttachFacts(name: name, byteSize: 2000, mimeType: type),
          );
          final [sent] = bound.sendPlanned(
            [PlannedSend.single(song, form: SendForm.file)],
            bodies: [''],
            prepared: {song.id: prepared('/music/$name')},
          );
          final [item] = mediaAt(sent!.position);
          expect(item.descriptor.mimeType, type);
        }
      },
    );

    test('what goes behind a spoiler is behind it in the row, sent and '
        'stored; a file is not', () async {
      final bound = await openChat();
      final hidden = AttachItems.photo('p1').copyWith(spoiler: true);
      final [album, file] = bound.sendPlanned(
        [
          PlannedSend.group([
            hidden,
            AttachItems.photo('p2'),
          ], form: SendForm.media),
          PlannedSend.single(hidden, form: SendForm.file),
        ],
        bodies: ['two', 'one'],
        prepared: {
          const AttachItemId('p1'): prepared('/p1.jpg'),
          const AttachItemId('p2'): prepared('/p2.jpg'),
        },
      );
      List<bool> spoilersAt(int id) => [
        for (final item in mediaAt(id)) item.spoiler,
      ];
      expect(spoilersAt(album!.position), [true, false]);
      expect(spoilersAt(file!.position), [false]);

      await pumpEventQueue();
      transfers.setState(
        transfers.jobs.first.id,
        const PublishJobState.publishing(),
      );
      await pumpEventQueue();
      expect(
        statusOf(bound, album.clientMessageId),
        const OutgoingStatus.sent(),
      );
      expect(spoilersAt(history), [true, false]);
      expect(
        server
            .history(chat)
            .last
            .media
            .values
            .map((item) => const OutgoingMediaItemCodec().decode(item).spoiler),
        [true, false],
      );
    });

    test('after a restart the row carries its items again', () async {
      final bound = await openChat();
      final message = sendAlbum(bound);
      await pumpEventQueue();
      await demo.dispose();

      source = GeneratedChatDataSource(messageCount: history);
      server = ChatServer$Fake(
        seed: TestAccount.seed,
        peerDelay: Duration.zero,
      );
      demo = outboxOver(transfers);
      await openChat();

      expect(
        [for (final item in mediaAt(history)) item.descriptor.key],
        [for (final item in message.items) item.localKey],
      );
    });

    test('after a restart the items the server keeps are known again, '
        'sources and descriptors, before any chat opens', () async {
      final bound = await openChat();
      final message = sendAlbum(bound);
      await pumpEventQueue();
      transfers.setState(
        transfers.jobs.single.id,
        const PublishJobState.publishing(),
      );
      await pumpEventQueue();
      await demo.dispose();

      final known = <MediaDescriptor>[];
      final media = OutgoingMedia(know: known.add);
      demo = TestOutbox.over(
        FakeOutboxTransfers(),
        server: server,
        media: media,
        latency: TestOutbox.editLatency,
      );
      server.history(chat).forEach(ChatServerRows(media).mediaOf);

      final keys = [for (final item in message.items) item.localKey.mediaKey];
      expect([for (final descriptor in known) descriptor.key], keys);
      // The route sends each item to where it was picked (here, its
      // source key's fetcher); a source not known would fail for good
      // before any fetcher is asked.
      final sources = FakeFetcher(autoRespond: false);
      final route = media.route(sources);
      for (final key in keys) {
        unawaited(
          route.fetch(
            FetchRequest(
              descriptor: MediaDescriptor(key: key),
              part: FetchPart.content,
              priority: AssetPriority.visible,
              cancellation: CancellationToken(),
            ),
          ),
        );
      }
      await pumpEventQueue();
      expect(sources.fetches, hasLength(keys.length));
    });
  });
}
