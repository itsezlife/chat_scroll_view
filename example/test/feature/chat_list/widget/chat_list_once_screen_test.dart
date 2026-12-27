/// What goes once it is opened, as the newest message of its chat: the row
/// says what it is and never draws its picture, whoever sent it, before it was
/// opened and after.
///
/// **Seam:** the whole `App` over account sync and the in-process server.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListPreviewText;
import 'package:content_assets/content_assets.dart' show ContentAssetView;
import 'package:content_model/content_model.dart'
    show CachedChatId, MediaItemKind, MediaLifetime;
import 'package:flutter/widgets.dart';
import 'package:flutter_md/flutter_md.dart' show MarkdownWidget;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

const ChatId _chat = ChatId('ada');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final row = SyncedChatList.row(const CachedChatId('ada'));

  Future<(Dependencies, ChatServer$Fake)> pump(WidgetTester tester) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await SyncedChatList.until(
      tester,
      "Ada's row",
      () => find
          .descendant(of: row, matching: find.byType(ChatListPreviewText))
          .evaluate()
          .isNotEmpty,
    );
    // The first message of a chat opens it on the server.
    dependencies.serverLog.postPeer(_chat, body: 'Hello');
    return (
      dependencies,
      (dependencies.account.backend as AccountBackend$Fake).server,
    );
  }

  final thumb = find.descendant(
    of: find.descendant(of: row, matching: find.byType(ChatListPreviewText)),
    matching: find.byType(ContentAssetView),
    skipOffstage: false,
  );

  // The row's words, which it draws as markdown.
  bool says(String text) => find
      .descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is MarkdownWidget &&
              widget.markdown.markdown.contains(text),
          skipOffstage: false,
        ),
        skipOffstage: false,
      )
      .evaluate()
      .isNotEmpty;

  for (final isOwn in [true, false]) {
    for (final MapEntry(key: kind, value: words) in {
      MediaItemKind.round: (
        waiting: 'One-time video message',
        over: 'Expired video message',
      ),
      MediaItemKind.video: (
        waiting: 'Self-destructing video',
        over: 'Video has expired',
      ),
    }.entries) {
      testWidgets('a ${kind.value} the user ${isOwn ? 'sent' : 'got'}: one '
          'that stays has its picture, one opened once has none', (
        tester,
      ) async {
        final (dependencies, server) = await pump(tester);
        var sent = 0;
        Future<int> post(MediaLifetime lifetime) async {
          const sound = BundledSounds.sunrise;
          final media = {
            'item:0': const OutgoingMediaItemCodec().encode(
              OutgoingMediaItem(
                mediaKey: dependencies.account.outbox.media.mint(),
                kind: kind,
                width: 400,
                height: 400,
                duration: sound.duration,
                mimeType: sound.mimeType,
                source: OutgoingSource.file(sound.assetPath),
                lifetime: lifetime,
              ),
            ),
          };
          if (isOwn) {
            await tester.runAsync(
              () => server.send(
                ChatServerSend(
                  chatId: _chat,
                  clientMessageId: 'c${sent++}',
                  sender: 'Me',
                  body: '',
                  media: media,
                ),
              ),
            );
          } else {
            server.postPeer(_chat, body: '', media: media);
          }
          return server.history(_chat).last.id;
        }

        await post(MediaLifetime.none);
        await SyncedChatList.until(
          tester,
          'the picture of one that stays',
          () => thumb.evaluate().isNotEmpty,
        );

        final once = await post(MediaLifetime.once);
        await SyncedChatList.until(
          tester,
          'the words of one opened once',
          () => says(words.waiting),
        );
        expect(thumb, findsNothing);

        if (isOwn) {
          server.peerOpens(_chat, once);
        } else {
          server.openContent(_chat, [once]);
        }
        await SyncedChatList.until(
          tester,
          'the words of one that is over',
          () => says(words.over),
        );
        expect(thumb, findsNothing);
      });
    }
  }
}
