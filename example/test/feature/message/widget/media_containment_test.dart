/// Message media stays inside its bubble at the bubble's widest: a single
/// photo of every shape, albums, a file and a file stack, with and without
/// a caption, on every platform's policy and both sides, every cell is
/// drawn within the bubble's painted rect.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView`, each a
/// media message; each cell's rect against the bubble's painted rect.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_l10n.dart';

final class _Source extends ChatDataSource {
  _Source(IChatMessage message) {
    upsertMessage(message);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: 0,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

SeedMediaPart _photo(BundledPhoto photo, {MediaItemKind? kind}) =>
    (descriptor: photo.descriptor, kind: kind, spoiler: false);

void main() {
  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
  });

  Future<void> pump(
    WidgetTester tester, {
    required MessageMediaPolicy policy,
    required String sender,
    required SeedMediaMessage message,
    required double width,
  }) async {
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: FakeLinkPreviewResolver(),
      policy: policy,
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
    final controller = ChatScrollController()..jumpTo(0);
    final source = _Source(
      message.toMessage(
        id: 0,
        sender: SeedPerson(const UserId(SeedPerson.firstId), sender),
        time: DateTime.utc(2026),
      ),
    );
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);
    tester.view
      ..physicalSize = Size(width, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(strings: TestL10n.chrome, child: child!),
        ),
        home: ContentAssetProvider(
          scope: scope,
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
                        isOutgoing: message.sender == 'Hixie',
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
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  // The bubble: the shadowed box the media is drawn in.
  Rect bubbleOf(WidgetTester tester, Finder media) => tester.getRect(
    find
        .ancestor(
          of: media,
          matching: find.byWidgetPredicate(
            (widget) => switch (widget) {
              MediaBubbleBox(decoration: BoxDecoration(:final boxShadow?)) =>
                boxShadow.isNotEmpty,
              _ => false,
            },
          ),
        )
        .first,
  );

  final shapes = <String, List<SeedMediaPart>>{
    for (final photo in BundledPhotos.all)
      'photo ${photo.name}': [_photo(photo)],
    'album of 2': [for (final p in BundledPhotos.all.take(2)) _photo(p)],
    'album of 3': [for (final p in BundledPhotos.all.take(3)) _photo(p)],
    'album of 5': [for (final p in BundledPhotos.all.take(5)) _photo(p)],
    'album of 8': [for (final p in BundledPhotos.all) _photo(p)],
    'file': [_photo(BundledPhotos.harbour, kind: MediaItemKind.file)],
    'file stack': [
      for (final p in BundledPhotos.all.take(3))
        _photo(p, kind: MediaItemKind.file),
    ],
  };
  final policies = <String, MessageMediaPolicy>{
    'android': const MessageMediaPolicy.android(),
    'ios': const MessageMediaPolicy.ios(),
    'desktop': const MessageMediaPolicy.desktop(),
  };
  for (final MapEntry(key: platform, value: policy) in policies.entries) {
    for (final sender in ['Hixie', 'Alice']) {
      final direction = sender == 'Hixie' ? 'outgoing' : 'incoming';
      testWidgets('$platform, $direction: every cell stays inside the '
          'bubble at its widest, with and without a caption', (tester) async {
        final misses = <String>[];
        for (final width in [360.0, 412.0, 800.0]) {
          for (final MapEntry(key: shape, value: parts) in shapes.entries) {
            for (final body in ['', 'A caption under the media.']) {
              await pump(
                tester,
                policy: policy,
                sender: sender,
                message: SeedMediaMessage(body: body, parts: parts),
                width: width,
              );
              final view = find.byType(MessageMediaView);
              expect(view, findsOneWidget);
              final bubble = bubbleOf(tester, view).inflate(0.01);
              final cells = find.descendant(
                of: view,
                matching: find.byWidgetPredicate(
                  (widget) => widget is MediaBoxCell || widget is MediaRowCell,
                ),
              );
              expect(cells, findsWidgets);
              for (final element in cells.evaluate()) {
                final rect = tester.getRect(
                  find.byElementPredicate((e) => identical(e, element)),
                );
                if (!bubble.contains(rect.topLeft) ||
                    !bubble.contains(rect.bottomRight)) {
                  misses.add(
                    '$width wide, $shape, caption ${body.isNotEmpty}: '
                    'cell $rect, bubble $bubble',
                  );
                }
              }
              await tester.pumpWidget(const SizedBox());
            }
          }
        }
        expect(misses, isEmpty);
      });
    }
  }
}
