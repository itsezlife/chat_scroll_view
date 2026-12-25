/// Many media picked at once go as several albums, and the chat shows them
/// as its platform does (Android here): one message after another, each
/// once its own items' previews are read (the items are prepared inside
/// their publish jobs, behind the rows), each row sliding in at the bottom
/// on its own, and the list on its newest message throughout, with no
/// page-down button.
///
/// **Seam:** the app's chat screen over a generated history, the attach
/// flow fed by a picker standing in for the sheet ([ChatAttach.picker]),
/// the demo outbox over a fake transfer engine and a fake device library
/// whose thumbnails take a moment and whose originals are slow; observed
/// through the rows built, the outbox's requests, the thumbnails read, the
/// list's controller, the page-down button and `RecordingDiagnostics`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show CancellationToken, FetchProgress;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const history = 40;

  for (final (count, albums) in [
    (25, [10, 10, 5]),
    (57, [10, 10, 10, 10, 10, 7]),
  ]) {
    testWidgets('$count items picked at once appear as ${albums.length} '
        'albums one after another, each once its previews are read and '
        'sliding in at the bottom on its own, the list kept on its newest '
        'message', (tester) async {
      final diagnostics = RecordingDiagnostics.install();
      final keyboard = SoftKeyboardPort$Fake();
      addTearDown(keyboard.dispose);
      final transfers = FakeOutboxTransfers();
      final source = GeneratedChatDataSource(messageCount: history);
      // Originals take a second each to be lent, as a phone's copies do: a
      // send that read them first would show nothing for many seconds.
      final library = _SlowThumbnails(
        FakeMediaLibrary(
          assets: count,
          originalDelay: const Duration(seconds: 1),
        ),
      );
      final dependencies = (await tester.runAsync(
        () => createTestDependencies(
          outboxTransfers: transfers,
          mediaLibrary: () => library,
        ),
      ))!;
      addTearDown(dependencies.dispose);
      final picked = Completer<AttachOutcome>();
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        dependencies.inject(
          App(
            softKeyboard: keyboard,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => source,
            ),
            attachPicker: (context) => picked.future,
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final controller = tester
          .widget<ChatScrollView>(find.byType(ChatScrollView))
          .controller;
      expect(controller.isAtTail.value, isTrue, reason: 'opened at the tail');
      // Where the newest message rests at the tail.
      final tailEdge = tester.getRect(rowBuilt(history - 1)).bottom;

      await tester.tap(
        find.byKey(const ValueKey<String>(ChatComposerActions.attach)),
      );
      await tester.pump();
      diagnostics.clear();
      picked.complete(
        AttachOutcome.send(
          SendRequest(
            items: [
              for (var i = 0; i < count; i++)
                i % 4 == 3
                    ? AttachItems.video(FakeMediaLibrary.assetAt(i).id.value)
                    : AttachItems.photo(FakeMediaLibrary.assetAt(i).id.value),
            ],
            caption: RichText.empty,
          ),
        ),
      );

      // Nothing is in before the first album's previews are read; then the
      // albums go in one after another, each once its own previews are,
      // and each row slides in at the bottom while the list stays on its
      // newest message.
      await tester.pump();
      expect(transfers.requests, isEmpty, reason: 'its previews come first');
      final ids = [for (var i = 0; i < albums.length; i++) history + i];
      final firstFrameOf = <int, int>{};
      final bottomsOf = <int, List<double>>{};
      final requestsAt = <int>[];
      final pageDown = <Duration>[];
      final offTail = <Duration>[];
      final gaps = <String>[];
      var elapsed = Duration.zero;
      const frame = Duration(milliseconds: 16);
      for (var index = 0; elapsed < const Duration(seconds: 3); index++) {
        await tester.pump(frame);
        elapsed += frame;
        requestsAt.add(transfers.requests.length);
        if (!controller.isAtTail.value) offTail.add(elapsed);
        if (find
            .byKey(ChatScrollToBottomButton.visibleKey)
            .evaluate()
            .isNotEmpty) {
          pageDown.add(elapsed);
        }
        for (final id in ids) {
          if (rowBuilt(id).evaluate().isEmpty) continue;
          firstFrameOf.putIfAbsent(id, () => index);
          (bottomsOf[id] ??= []).add(tester.getRect(rowBuilt(id)).bottom);
        }
        for (var i = 1; i < ids.length; i++) {
          final (above, below) = (rowBuilt(ids[i - 1]), rowBuilt(ids[i]));
          if (above.evaluate().isEmpty || below.evaluate().isEmpty) continue;
          final gap = tester.getRect(below).top - tester.getRect(above).bottom;
          if (gap.abs() > 40) gaps.add('${ids[i]} at $elapsed: $gap');
        }
      }

      // Every message accepted, in order, its items prepared in its job,
      // one message at a time.
      expect([
        for (final request in transfers.requests) request.items.length,
      ], albums);
      for (final request in transfers.requests) {
        for (final item in request.items) {
          expect(item.source, isA<PublishSource$Prepare>());
        }
      }
      for (var i = 1; i < requestsAt.length; i++) {
        expect(
          requestsAt[i] - requestsAt[i - 1],
          lessThanOrEqualTo(1),
          reason: 'never two messages in a frame',
        );
      }
      // Each message read its items' previews before its row went in, and
      // the cells drew from them: no thumbnail was read twice.
      expect(library.thumbnails, hasLength(count));
      expect(library.thumbnails.toSet(), hasLength(count));

      // One row after another, in order, each in a frame of its own.
      expect(firstFrameOf.keys, unorderedEquals(ids), reason: 'every row');
      for (var i = 1; i < ids.length; i++) {
        expect(
          firstFrameOf[ids[i]]!,
          greaterThan(firstFrameOf[ids[i - 1]]!),
          reason: 'row ${ids[i]} came after the one before it',
        );
      }
      expect([
        for (final event in diagnostics.whereOp(OutboxOp.rowAppeared))
          (
            event.correlation.scrollId,
            event.fields['form'],
            event.fields['atBottom'],
          ),
      ], orderedEquals([for (final id in ids) ('$id', 'slideUp', true)]));

      // Each slides in on its own: drawn below where it comes to rest, it
      // rises and never goes back down.
      for (final id in ids) {
        final bottoms = bottomsOf[id]!;
        expect(
          bottoms.first,
          greaterThan(bottoms.last + 1),
          reason: 'row $id slid',
        );
        expect(
          bottoms,
          orderedEquals(
            List<double>.of(bottoms)..sort((a, b) => b.compareTo(a)),
          ),
          reason: 'row $id rises, never back down',
        );
      }
      expect(offTail, isEmpty, reason: 'the list left its newest message');
      expect(pageDown, isEmpty, reason: 'the page-down button showed');
      expect(gaps, isEmpty, reason: 'the rows moved apart');

      // The last at rest on the tail's edge once its slide is over.
      const slide = OutgoingAppearancePolicy.android();
      final newest = bottomsOf[ids.last]!;
      final restFrame =
          slide.slideDuration.inMilliseconds ~/ frame.inMilliseconds + 1;
      expect(newest.length, greaterThan(restFrame));
      expect(
        newest[restFrame],
        moreOrLessEquals(newest.last, epsilon: 0.5),
        reason: 'at rest once the slide is over',
      );
      expect(newest.last, moreOrLessEquals(tailEdge, epsilon: 0.5));
      expect(controller.isAtTail.value, isTrue);
      expect(
        diagnostics.whereOp(OutboxOp.rowAppeared),
        hasLength(ids.length),
        reason: 'no row appears twice',
      );

      // The previews read the slow originals one after another: the app
      // goes, and they finish.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }
}

Finder rowBuilt(int id) => find.byWidgetPredicate(
  (widget) => widget is MessageBubble && widget.message.id == id,
);

/// The fake library with thumbnails that take a moment, as a phone's
/// thumbnail reads do; records every thumbnail read.
final class _SlowThumbnails implements MediaLibrary {
  _SlowThumbnails(this._library);

  final FakeMediaLibrary _library;

  /// The assets whose thumbnails were read, in order.
  final List<LibraryAssetId> thumbnails = [];

  static const Duration _read = Duration(milliseconds: 40);

  @override
  Future<Uint8List> thumbnail(
    LibraryAssetId asset, {
    required int pixels,
    CancellationToken? cancellation,
  }) async {
    thumbnails.add(asset);
    await Future<void>.delayed(_read);
    return _library.thumbnail(asset, pixels: pixels);
  }

  @override
  ValueListenable<LibraryAccess> get access => _library.access;

  @override
  bool get canPrompt => false;

  @override
  Future<LibraryAccess> requestAccess() => _library.requestAccess();

  @override
  Future<bool> manageSelected() => _library.manageSelected();

  @override
  Future<void> openSettings() => _library.openSettings();

  @override
  Future<List<LibraryAlbum>> albums() => _library.albums();

  @override
  Future<LibraryPage> page(
    LibraryAlbumId album, {
    required int offset,
    required int limit,
  }) => _library.page(album, offset: offset, limit: limit);

  @override
  Stream<LibraryChange> get changes => _library.changes;

  @override
  Future<LibraryFileLease> original(
    LibraryAssetId asset, {
    FetchProgress? onProgress,
    CancellationToken? cancellation,
  }) => _library.original(
    asset,
    onProgress: onProgress,
    cancellation: cancellation,
  );

  @override
  Future<Set<LibraryAssetId>> missing(Iterable<LibraryAssetId> assets) =>
      _library.missing(assets);

  @override
  Future<Uri?> playable(LibraryAssetId asset) => _library.playable(asset);

  @override
  bool isCloudHeld(LibraryAssetId asset) => _library.isCloudHeld(asset);

  @override
  Future<void> dispose() => _library.dispose();
}
