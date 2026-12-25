/// The app's outbox across a restart, as a hot restart makes it: the app's
/// composition is made again over the same stores (the transfer engine's
/// journal and publish table, the outbox's position store, the key-value
/// store) and the same demo server state, and the chat opens again on its
/// bundled history.
///
/// **Seam:** `$initializeDependencies` twice over one `FakeKeyValueStore` and
/// one `FakeOutboxTransfers` (the engine's jobs, which outlive the run),
/// each chat bound as the chat screen binds it (`AppOutbox.chat(...)
/// .attach`).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' show DeliveryMark;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_dependencies.dart';

void main() {
  const chat = ChatId('c1');
  const history = 20;

  late FakeKeyValueStore storage;
  late FakeOutboxTransfers transfers;

  setUp(() {
    storage = FakeKeyValueStore();
    transfers = FakeOutboxTransfers();
  });

  // One run of the app: its dependencies over the stores, the chat bound to
  // its bundled history as the chat screen binds it. Its device library is
  // [library]'s, made when the app first asks for it.
  Future<(Dependencies, OutboxChat, GeneratedChatDataSource)> boot(
    WidgetTester tester, {
    _Library? library,
  }) async {
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        storage: storage,
        outboxTransfers: transfers,
        mediaLibrary: switch (library) {
          final library? => library.make,
          null => null,
        },
      ),
    ))!;
    final source = GeneratedChatDataSource(messageCount: history);
    final bound = dependencies.account.outbox.chat(chat);
    await tester.runAsync(() => bound.bind(source).restore());
    return (dependencies, bound, source);
  }

  // The outbox's work runs on the test's clock, the stores' on real time.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(() => pumpEventQueue(times: 20));
    }
  }

  String bodyAt(GeneratedChatDataSource source, int id) =>
      switch (source.getMessage(id)) {
        final ChatMessage$User message => message.content,
        _ => '<none>',
      };

  List<MediaItem> mediaAt(GeneratedChatDataSource source, int id) =>
      switch (source.getMessage(id)) {
        final ChatMessage$User message => message.media,
        _ => const [],
      };

  PreparedMedia prepared(String path) => PreparedMedia(
    kind: PreparedKind.photo,
    path: path,
    isOriginal: false,
    byteSize: 100,
  );

  // A failed photo, a sent text and a sent album, in that order.
  Future<void> sendThree(WidgetTester tester, OutboxChat bound) async {
    bound.sendPlanned(
      [PlannedSend.single(AttachItems.photo('p0'), form: SendForm.media)],
      bodies: ['failed photo'],
      prepared: {const AttachItemId('p0'): prepared('/p0.jpg')},
    );
    await settle(tester);
    transfers.setState(
      transfers.jobs.single.id,
      const PublishJobState.failed(
        stage: PublishStage.upload,
        reason: PublishFailureReason('sourceLost'),
        retryable: true,
      ),
    );
    await settle(tester);
    bound.sendText('sent text');
    await settle(tester);
    bound.sendPlanned(
      [
        PlannedSend.group([
          AttachItems.photo('p1', width: 400, height: 300),
          AttachItems.photo('p2'),
        ], form: SendForm.media),
      ],
      bodies: ['sent album'],
      prepared: {
        const AttachItemId('p1'): prepared('/p1.jpg'),
        const AttachItemId('p2'): prepared('/p2.jpg'),
      },
    );
    await settle(tester);
    transfers.setState(
      transfers.jobs.last.id,
      const PublishJobState.publishing(),
    );
    await settle(tester);
  }

  testWidgets('a sent message stays sent across a restart, at its id, and '
      'the failed one comes back failed where it was', (tester) async {
    final (first, bound, source) = await boot(tester);
    await sendThree(tester, bound);
    expect(bodyAt(source, history), contains('failed photo'));
    expect(bodyAt(source, history + 1), contains('sent text'));
    expect(bodyAt(source, history + 2), contains('sent album'));
    expect(bound.binding.deliveryOf(history + 1), isNot(DeliveryMark.failed));
    expect(bound.binding.deliveryOf(history + 2), isNot(DeliveryMark.failed));
    first.dispose();
    await settle(tester);

    final (second, restarted, history2) = await boot(tester);
    addTearDown(second.dispose);

    expect(bodyAt(history2, history), contains('failed photo'));
    expect(bodyAt(history2, history + 1), contains('sent text'));
    expect(bodyAt(history2, history + 2), contains('sent album'));
    expect(mediaAt(history2, history + 2), hasLength(2));
    expect(history2.newestKnownId, history + 2, reason: 'no twin');
    expect(
      [
        for (var id = history; id <= history + 2; id++)
          if (restarted.binding.isFailedAt(id)) id,
      ],
      [history],
      reason: 'a restore never marks a confirmed row failed',
    );
    expect(
      restarted.binding.deliveryOf(history + 1),
      isNot(DeliveryMark.clock),
    );
    expect(
      restarted.binding.deliveryOf(history + 2),
      isNot(DeliveryMark.clock),
    );
    expect(history2.isHeld(history), isTrue);
  });

  testWidgets('a send after the restart takes the next server id: the '
      "server's history and the chat's ids go on", (tester) async {
    final (first, bound, _) = await boot(tester);
    await sendThree(tester, bound);
    final serverIds = [
      bound.binding.serverIdOf(history + 1),
      bound.binding.serverIdOf(history + 2),
    ];
    first.dispose();
    await settle(tester);

    final (second, restarted, history2) = await boot(tester);
    addTearDown(second.dispose);
    expect([
      restarted.binding.serverIdOf(history + 1),
      restarted.binding.serverIdOf(history + 2),
    ], serverIds);

    restarted.sendText('after the restart');
    await settle(tester);

    expect(bodyAt(history2, history + 3), contains('after the restart'));
    expect(restarted.binding.serverIdOf(history + 3), serverIds.last + 1);
    expect(restarted.binding.isFailedAt(history + 3), isFalse);
  });

  testWidgets('after a restart every picked item of a sent message, and of '
      'the failed one, draws its full picture at once: nothing has to open '
      'the library first', (tester) async {
    final png = File('assets/static_stickers/sun.png').readAsBytesSync();
    final (first, bound, _) = await boot(tester, library: _Library(png));
    await sendThree(tester, bound);
    first.dispose();
    await settle(tester);

    final library = _Library(png);
    final (second, _, history2) = await boot(tester, library: library);
    addTearDown(second.dispose);
    final items = [
      ...mediaAt(history2, history),
      ...mediaAt(history2, history + 2),
    ];
    expect(items, hasLength(3));

    final stages = <AssetStage>[];
    for (final item in items) {
      final binding = second.assets.media.attach(
        item.descriptor.key.mediaKey,
        const AssetSpec(pixelWidth: 400, pixelHeight: 300),
        const AssetProfile(),
      );
      for (var i = 0; i < 200; i++) {
        if (binding.readiness.stage == AssetStage.full) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      stages.add(binding.readiness.stage);
      binding.detach();
    }

    expect(stages, everyElement(AssetStage.full));
    expect(library.made, 1);
    await tester.pump(const Duration(minutes: 1));
  });

  group('changes to the history the server keeps', () {
    // The ids the chat reads in [from, to], as the viewport's fetch, a scan
    // of the chat and the open window read them.
    Future<List<int>> idsRead(
      WidgetTester tester,
      GeneratedChatDataSource source,
    ) async {
      final fetched = (await tester.runAsync(
        () => source.fetchRange(fromId: 0, toId: 63),
      ))!;
      final scanned = (await tester.runAsync(
        () => source.messagesBetween(0, 63),
      ))!;
      expect(
        scanned.map((message) => message.id),
        fetched.map((message) => message.id),
        reason: 'a scan reads what the viewport reads',
      );
      return [for (final message in fetched) message.id];
    }

    String bodyRead(List<IChatMessage> messages, int id) =>
        switch (messages.firstWhere((message) => message.id == id)) {
          final ChatMessage$User message => message.content,
          _ => '<none>',
        };

    testWidgets('a deleted message of the bundled history and a deleted '
        'sent one stay gone after a restart', (tester) async {
      final (first, bound, _) = await boot(tester);
      await sendThree(tester, bound);
      bound.binding.deleteMessages([3, history + 1]);
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, restarted, history2) = await boot(tester);
      addTearDown(second.dispose);
      final ids = await idsRead(tester, history2);

      expect(ids, isNot(contains(3)));
      expect(ids, containsAll([2, 4, history, history + 2]));
      expect(history2.getMessage(history + 1), isNull);
      expect(ids, isNot(contains(history + 1)));
      expect(restarted.binding.isFailedAt(history), isTrue);
    });

    testWidgets('the newest message deleted, the chat ends at the one '
        'before it after a restart', (tester) async {
      final (first, bound, _) = await boot(tester);
      bound.binding.deleteMessages([history - 1]);
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, _, history2) = await boot(tester);
      addTearDown(second.dispose);

      expect(history2.newestKnownId, history - 2);
      expect(await idsRead(tester, history2), isNot(contains(history - 1)));
    });

    testWidgets('a reading position saved on a message deleted since lands '
        'on the nearest older one after a restart', (tester) async {
      final (first, bound, _) = await boot(tester);
      bound.binding.deleteMessages([6, 7]);
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, restarted, _) = await boot(tester);
      addTearDown(second.dispose);

      expect(restarted.keptAtOrBefore(7), 5);
      expect(restarted.keptAtOrBefore(8), 8);
    });

    testWidgets('a failed message deleted leaves through the outbox and does '
        'not come back', (tester) async {
      final (first, bound, _) = await boot(tester);
      await sendThree(tester, bound);
      expect(bound.binding.isFailedAt(history), isTrue);
      bound.binding.deleteMessages([history]);
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, _, history2) = await boot(tester);
      addTearDown(second.dispose);

      expect(history2.getMessage(history), isNull);
      expect(await idsRead(tester, history2), isNot(contains(history)));
    });

    testWidgets('an edit of a bundled message and of a sent one is still '
        'there after a restart, marked edited', (tester) async {
      final (first, bound, source) = await boot(tester);
      await sendThree(tester, bound);
      // The chat edits a message it shows: its row is loaded.
      source.upsertMessages(
        (await tester.runAsync(() => source.fetchRange(fromId: 0, toId: 63)))!,
      );
      bound
        ..edit(5, 'edited bundled')
        ..edit(history + 1, 'edited sent');
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, _, history2) = await boot(tester);
      addTearDown(second.dispose);
      final read = (await tester.runAsync(
        () => history2.fetchRange(fromId: 0, toId: 63),
      ))!;

      expect(bodyRead(read, 5), 'edited bundled');
      expect(bodyRead(read, history + 1), 'edited sent');
      for (final id in [5, history + 1]) {
        final message = read.firstWhere((message) => message.id == id);
        expect(message.updatedAt, isNot(message.createdAt), reason: '$id');
      }
    });

    testWidgets('an item taken out of a sent album is still out after a '
        'restart; the others and the caption stay', (tester) async {
      final (first, bound, source) = await boot(tester);
      await sendThree(tester, bound);
      final album = mediaAt(source, history + 2);
      expect(album, hasLength(2));
      bound.removeItem(history + 2, album.first.id);
      await settle(tester);
      first.dispose();
      await settle(tester);

      final (second, _, history2) = await boot(tester);
      addTearDown(second.dispose);

      expect(mediaAt(history2, history + 2).map((item) => item.id), [
        album.last.id,
      ]);
      expect(bodyAt(history2, history + 2), contains('sent album'));
    });
  });
}

/// The device's library: every asset's thumbnail and original is one PNG.
/// Counts how often the app made it ([made]).
final class _Library implements MediaLibrary {
  _Library(this.png);

  final Uint8List png;
  int made = 0;

  MediaLibrary make() {
    made++;
    return this;
  }

  @override
  Future<Uint8List> thumbnail(
    LibraryAssetId asset, {
    required int pixels,
    CancellationToken? cancellation,
  }) async => png;

  @override
  Future<LibraryFileLease> original(
    LibraryAssetId asset, {
    FetchProgress? onProgress,
    CancellationToken? cancellation,
  }) async {
    final directory = await Directory.systemTemp.createTemp('library');
    final file = File('${directory.path}/${asset.value}.png')
      ..writeAsBytesSync(png);
    return _Lease(file.path, () => directory.delete(recursive: true));
  }

  @override
  Future<void> dispose() async {}

  // The rest of the library is not read here.
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Lease implements LibraryFileLease {
  _Lease(this.path, this._release);

  @override
  final String path;

  final Future<void> Function() _release;

  @override
  String? get mimeType => 'image/png';

  @override
  Future<void> release() async {
    await _release();
  }
}
