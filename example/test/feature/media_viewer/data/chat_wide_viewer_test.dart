/// The viewer a tap on a cell opens, as the chat screen opens it: on the
/// whole chat's list of the tapped item's kind, at the item's place in it,
/// paging from message to message, with each message's chrome.
///
/// **Seam:** a tap on a `MessageBubble` cell of a mounted
/// `ChatScrollView` whose `MessageMediaBinding` opens `ChatMediaViewer.open` with
/// a `ChatMediaViewerContext.forSource` over the chat's data source (a
/// `ChatMessageArchive`), a `ScanningChatMediaHistory` and the chat's
/// `MessageMediaState`, composed as the chat screen composes them; over a
/// `ContentAssetScope` with a `FakeAssetProducer`.
library;

import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_time.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetCacheProvider;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

import '../../../support/message_media_taps_fake.dart';
import '../../../support/test_l10n.dart';

final class _Source extends ChatDataSource implements ChatMessageArchive {
  _Source(List<IChatMessage> messages) {
    messages.forEach(upsertMessage);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: messages.length - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];

  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async => [
    for (var id = fromId; id <= toId; id++) ?getMessage(id),
  ];
}

SeedMediaPart _photo(BundledPhoto photo) =>
    (descriptor: photo.descriptor, kind: null, spoiler: false);

ChatMessage$User _message(
  int id,
  String sender,
  SeedMediaMessage media, {
  bool protected = false,
}) {
  final message = media.toMessage(
    id: id,
    sender: SeedPerson(const UserId(SeedPerson.firstId), sender),
    time: DateTime.utc(2026, 1, 1, 12, id),
  );
  return ChatMessage$User.preParsed(
    id: message.id,
    sender: message.sender,
    createdAt: message.createdAt,
    updatedAt: message.updatedAt,
    body: message.body,
    media: message.media,
    payload: message.payload,
    isProtected: protected,
  );
}

void main() {
  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;
  late _Source source;
  late ScanningChatMediaHistory history;
  late RecordingDiagnostics diagnostics;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    diagnostics = RecordingDiagnostics.install();
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
  });

  // The actions of an entry as the chat screen gives them: forward, delete,
  // save and share as the chat's protection and the message's allow.
  List<ViewerAction> actionsOf(ChatMediaEntry entry) =>
      ChatViewerChrome.actionsFor(
        entry.item,
        allowed: MediaItemAction.allowedItemActions(
          entry.item,
          protection: const ChatProtection(),
          messageProtected: entry.messageProtected,
        ),
        saveLabel: entry.messageProtected ? null : 'Save to Gallery',
        canForward: !const ChatProtection()
            .forMessage(messageProtected: entry.messageProtected)
            .contains(ProtectionFlags.forward),
        canDelete: true,
        onAction: (_, _) {},
      );

  // Message 0 Alice's photo, 1 Bob's photo, 2 Carol's album of two, 3 Dan's
  // GIF, 4 Eve's photo in a protected message, and 5, when [sending], Ada's
  // photo on its way.
  Future<void> pump(WidgetTester tester, {bool sending = false}) async {
    source = _Source([
      _message(
        0,
        'Alice',
        SeedMediaMessage(parts: [_photo(BundledPhotos.harbour)]),
      ),
      _message(
        1,
        'Bob',
        SeedMediaMessage(
          body: 'The tower',
          parts: [_photo(BundledPhotos.tower)],
        ),
      ),
      _message(
        2,
        'Carol',
        SeedMediaMessage(
          parts: [_photo(BundledPhotos.cliff), _photo(BundledPhotos.meadow)],
        ),
      ),
      _message(
        3,
        'Dan',
        SeedMediaMessage(
          parts: [
            (
              descriptor: VideoStickerPack.gifs.first.descriptor,
              kind: MediaItemKind.animation,
              spoiler: false,
            ),
          ],
        ),
      ),
      _message(
        4,
        'Eve',
        SeedMediaMessage(parts: [_photo(BundledPhotos.skyline)]),
        protected: true,
      ),
      if (sending)
        _message(
          5,
          'Ada',
          SeedMediaMessage(parts: [_photo(BundledPhotos.dunes)]),
        ),
    ]);
    if (sending) {
      source.identityOf = (message) => message.id == 5 ? 'client-5' : null;
    }
    history = ScanningChatMediaHistory(
      source: source,
      entriesOf: ChatMediaEntries.of,
    );
    addTearDown(source.dispose);
    addTearDown(history.dispose);
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: FakeLinkPreviewResolver(),
      policy: const MessageMediaPolicy.android(),
      taps: _OpensViewer(
        () => ChatMediaViewerContext.forSource(
          source,
          chatId: 'chat-1',
          entriesOf: ChatMediaEntries.of,
          history: history,
          state: state,
          dateOf: MessageTime.clock,
          actionsOf: actionsOf,
        ),
      ),
    );
    addTearDown(media.dispose);
    final host = MessageBodyContext(
      documents: BundledDocuments.document,
      stickerFor: AnimatedEmojiPack.stickerFor,
      assets: scope,
      policy: emoji,
      media: media,
    );
    final selection = ChatSelectionController(chatId: 'chat-1');
    final controller = ChatScrollController()..jumpTo(sending ? 5 : 4);
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    tester.view
      ..physicalSize = const Size(420, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(strings: TestL10n.chrome, child: child!),
        ),
        home: ContentAssetProvider(
          scope: scope,
          child: AssetCacheProvider(
            scope: scope.media,
            child: MessageMediaStateScope(
              state: state,
              child: Scaffold(
                body: ChatScrollView(
                  dataSource: source,
                  controller: controller,
                  selectionController: selection,
                  messageBuilder: (context, id, message, status, runLayout) =>
                      switch (message) {
                        final message? => MessageBubble(
                          isOutgoing: false,
                          message: message,
                          selection: selection,
                          host: host,
                        ),
                        null => const SizedBox(height: 40),
                      },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Finder cellOf(String id) => find.byKey(ValueKey(MediaItemId(id)));

  Future<MediaViewer> tapCell(WidgetTester tester, String id) async {
    await tester.tapAt(tester.getRect(cellOf(id)).topLeft + const Offset(8, 8));
    await tester.pump(const Duration(milliseconds: 500));
    // The open morph runs to its end.
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return tester.widget<MediaViewer>(find.byType(MediaViewer));
  }

  MediaViewerState viewerState(WidgetTester tester) =>
      tester.state<MediaViewerState>(find.byType(MediaViewer));

  // In the viewer's chrome, not the chat behind it.
  Finder inViewer(Finder finder) =>
      find.descendant(of: find.byType(ViewerChromeOverlay), matching: finder);

  Future<void> close(WidgetTester tester) async {
    unawaited(viewerState(tester).close());
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a tap on the second message\'s photo opens the chat\'s '
      'pictures at its place, under that message\'s sender, and hides its '
      'cell', (tester) async {
    await pump(tester);
    final viewer = await tapCell(tester, '1.0');

    expect(viewer.initialIndex, 1);
    expect(viewer.source.count, 5, reason: '0.0, 1.0, 2.0, 2.1 and 4.0');
    expect(inViewer(find.text('Bob')), findsOneWidget);
    expect(inViewer(find.text('The tower')), findsOneWidget);
    expect(find.byKey(const ValueKey('mpx-viewer-counter')), findsOneWidget);
    expect(state.isViewerHidden(const MediaItemId('1.0')), isTrue);
    expect(
      diagnostics.whereOp(ChatMediaViewerOp.viewerWindow).single.fields,
      containsPair('load', 'around'),
    );
    await close(tester);
  });

  testWidgets('a swipe reaches the next message\'s photo, its sender and '
      'its cell', (tester) async {
    await pump(tester);
    await tapCell(tester, '1.0');

    await tester.drag(find.byType(MediaViewer), const Offset(-300, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(viewerState(tester).index, 2);
    expect(inViewer(find.text('Carol')), findsOneWidget);
    expect(state.isViewerHidden(const MediaItemId('2.0')), isTrue);
    expect(state.isViewerHidden(const MediaItemId('1.0')), isFalse);
    // The album's strip shows its two pictures, not the chat's five.
    expect(find.byKey(const ValueKey(('mpx-viewer-thumb', 2))), findsOneWidget);
    expect(find.byKey(const ValueKey(('mpx-viewer-thumb', 3))), findsOneWidget);
    expect(find.byKey(const ValueKey(('mpx-viewer-thumb', 1))), findsNothing);
    await close(tester);
  });

  testWidgets('closing flies back to the cell where it shows, and the cell '
      'shows again', (tester) async {
    await pump(tester);
    final viewer = await tapCell(tester, '1.0');

    expect(viewer.bridge!.originOf(1)?.rect, tester.getRect(cellOf('1.0')));
    expect(viewer.bridge!.originOf(2)?.rect, tester.getRect(cellOf('2.0')));
    await close(tester);

    expect(find.byType(MediaViewer), findsNothing);
    expect(state.isViewerHidden(const MediaItemId('1.0')), isFalse);
  });

  testWidgets('a GIF opens the chat\'s GIFs', (tester) async {
    await pump(tester);
    final viewer = await tapCell(tester, '3.0');

    expect(viewer.source.count, 1);
    expect(inViewer(find.text('Dan')), findsOneWidget);
    await close(tester);
  });

  testWidgets('a sending message\'s photo pages alone, with no counter', (
    tester,
  ) async {
    await pump(tester, sending: true);
    final viewer = await tapCell(tester, '5.0');

    expect(viewer.source.count, 1);
    expect(find.byKey(const ValueKey('mpx-viewer-counter')), findsNothing);
    expect(
      diagnostics.whereOp(ChatMediaViewerOp.viewerAlone).single.fields,
      containsPair('why', 'noList'),
    );
    await close(tester);
  });

  testWidgets('a protected message\'s entry offers no save, share or '
      'forward; the others do', (tester) async {
    await pump(tester);
    final viewer = await tapCell(tester, '1.0');
    List<String> labelsAt(int index) => [
      for (final action in viewer.chrome!.actions!(
        index,
        viewer.source.itemAt(index)!,
      ))
        action.label,
    ];

    // Delete is a row of the menu, after Share.
    expect(labelsAt(1), ['Forward', 'Save to Gallery', 'Share', 'Delete']);
    expect(labelsAt(4), ['Delete']);
    await close(tester);
  });

  testWidgets('a focused field, the viewer opened and closed: no keyboard '
      'comes back', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: child!,
        ),
        home: AssetCacheProvider(
          scope: scope.media,
          child: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return TextField(focusNode: focus);
              },
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    final photo = MediaItem(
      id: const MediaItemId('9.0'),
      descriptor: BundledPhotos.harbour.descriptor,
    );
    var closed = false;
    final opening = ChatMediaViewer.open(
      context,
      MediaViewerRequest(
        messageId: 9,
        items: [photo.id],
        index: 0,
        originRect: const Rect.fromLTWH(10, 10, 100, 100),
        rectOf: (_) => null,
      ),
      [photo],
      chat: ChatMediaViewerContext(chatId: 'chat-1', entriesOf: (_) => []),
    );
    // The open morph runs to its end.
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(focus.hasFocus, isFalse);

    unawaited(opening.then((_) => closed = true));
    await close(tester);
    expect(closed, isTrue);
    expect(find.byType(MediaViewer), findsNothing);
    expect(focus.hasFocus, isFalse);
  });
}

/// Opens the viewer of the chat [chat] gives.
final class _OpensViewer extends MessageMediaTaps$Fake {
  _OpensViewer(this.chat);

  final ChatMediaViewerContext Function() chat;

  @override
  void openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    ValueGetter<ViewOncePictureRow?>? cellOf,
  }) => ChatMediaViewer.open(cell, request, items, chat: chat());
}
