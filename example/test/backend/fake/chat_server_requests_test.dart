/// The account's connection is every request's: with the network gone, the
/// server silent or the account closed, no handler answers.
///
/// **Seam:** `ChatServer$Fake`'s handlers, asked through the seams of an
/// open `AccountBackend$Fake`.
library;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart'
    show
        PublishItemRefs,
        TransferFailureKind,
        UploadInfo,
        UploadTransportException;

import '../../support/test_account.dart';

final _pack = BundledPacks.packs.first;

const _ada = ChatId('ada');
final _summary = ChatSummary(
  chat: _ada,
  title: 'Ada',
  kind: ChatKind.direct,
  peer: const UserId(7),
);

/// Asks [request] of [backend] the way the app does: whether the server
/// answered, or it is told that it was not reached.
Future<bool> _reached(
  AccountBackend$Fake backend,
  ChatServerRequest request,
) async {
  final server = backend.server;
  Future<bool> act(ChatAction action) async =>
      switch (await backend.messages.actions.send(
        ChatActionRequest(
          chatId: _ada,
          id: const ActionId('action'),
          action: action,
        ),
      )) {
        ChatActionAnswer$Unreachable() => false,
        _ => true,
      };
  Future<bool> command(Future<AccountCommandOutcome> outcome) async =>
      await outcome != const AccountCommandOutcome.unreachable();
  Future<Object?> asked() => switch (request) {
    ChatServerRequest.syncState => backend.sync.state(),
    ChatServerRequest.difference => backend.log.state().then(
      backend.sync.difference,
    ),
    ChatServerRequest.chatList => backend.sync.chats(limit: 1),
    ChatServerRequest.chatsById => backend.sync.chatsById(const [_ada]),
    ChatServerRequest.filters => backend.sync.filters(),
    ChatServerRequest.historyEnds => backend.history.ends(_ada),
    ChatServerRequest.history => backend.history.span(_ada, fromId: 0, toId: 1),
    ChatServerRequest.messageChanges => backend.history.changes!.changesSince(
      _ada,
      null,
    ),
    ChatServerRequest.mediaOnDevice => backend.messages.mediaOnDevice(),
    ChatServerRequest.statuses => backend.presence.statuses(const [UserId(7)]),
    ChatServerRequest.chatOnline => backend.presence.chatOnline(_ada),
    ChatServerRequest.setOnline => backend.presence.setOnline(online: true),
    ChatServerRequest.sendAction =>
      backend.presence
          .sendAction(_ada, SendActionKind.typing)
          .then((_) => true),
    ChatServerRequest.lastSeenPrivacy =>
      backend.presence.setPrivacy(LastSeenPrivacy.nobody).then((_) => true),
    ChatServerRequest.reactors => backend.reactions.reactors.page(
      _ada,
      0,
      limit: 1,
    ),
    ChatServerRequest.unreadReaction =>
      backend.reactions.unread.oldest(_ada).then((_) => true),
    ChatServerRequest.openContent =>
      backend.openedContent.open(_ada, const {0}).then((_) => true),
    ChatServerRequest.notifySettings => backend.notifySettings.get(),
    ChatServerRequest.changeNotifySettings => backend.notifySettings.reset(),
    ChatServerRequest.members => backend.mentions.suggestions(
      _ada,
      MentionKind.user,
      '',
      limit: 1,
    ),
    ChatServerRequest.hashtags => backend.mentions.suggestions(
      _ada,
      MentionKind.hashtag,
      '',
      limit: 1,
    ),
    ChatServerRequest.mentionable => backend.mentions.mentionable(_ada, {
      const UserId(7),
    }),
    ChatServerRequest.chatFacts => backend.chats.facts(_ada),
    ChatServerRequest.availableReactions => backend.reactions.available(),
    ChatServerRequest.installedPacks => server.library.installed(limit: 1),
    ChatServerRequest.pack => server.library.pack(_pack.id),
    ChatServerRequest.packContents => server.library.contents(
      _pack.id,
      limit: 1,
    ),
    ChatServerRequest.searchContent => server.library.search('a', limit: 1),
    ChatServerRequest.describeContent => server.library.describe(const []),
    ChatServerRequest.file => server.library.file(_pack.items.first.key),
    ChatServerRequest.upload => backend.uploads.open(
      const UploadInfo(size: 1, partSize: 1, partCount: 1),
    ),
    _ => throw StateError('${request.name} answers with an outcome'),
  };

  switch (request) {
    // What answers with an outcome, whose own word for it is unreachable.
    case ChatServerRequest.send:
      final answer = await backend.messages.sender.send(
        OutgoingSendRequest(
          chatId: _ada,
          clientMessageId: const ClientMessageId('c1'),
          payload: const OutgoingPayload(sender: 'Me', body: 'Hi'),
          items: const <MediaItemId, PublishItemRefs>{},
          attempt: 1,
        ),
      );
      return answer is! OutgoingSendAnswer$Unreachable<OutgoingPayload>;
    case ChatServerRequest.edit:
      final answer = await backend.messages.edits.send(
        const OutgoingEditRequest(
          chatId: _ada,
          target: EditTarget.sent(0),
          id: EditId('edit'),
          edit: MessageEdit(body: 'Bye'),
        ),
      );
      return answer is! OutgoingEditAnswer$Unreachable;
    case ChatServerRequest.deleteMessage:
      return act(
        const ChatAction.delete(EditTarget.sent(0), forEveryone: true),
      );
    case ChatServerRequest.readMark:
      return act(const ChatAction.readMark(0));
    case ChatServerRequest.react:
      return act(
        ChatAction.reactions(const EditTarget.sent(0), const <Reaction>[]),
      );
    case ChatServerRequest.readReactions:
      return act(const ChatAction.readAllReactions());
    case ChatServerRequest.removeItem:
      return backend.messages
          .openChat(_ada, _source)!
          .removeItem(0, const MediaItemId('item'));
    case ChatServerRequest.sendStarted:
      // Nobody waits for it: heard by the peer who was to post after it.
      var heard = false;
      server
        ..onPeerWillPost = ((_) => heard = true)
        ..script(_ada, ChatServerScript.peer);
      backend.messages
          .openChat(_ada, _source)!
          .sendStarted(const ClientMessageId('c1'));
      await pumpEventQueue();
      return heard;
    case ChatServerRequest.chatCommand:
      return command(
        backend.commands.chatState(
          _ada,
          const ChatAction.markUnread(unread: true),
        )!,
      );
    case ChatServerRequest.filterCommand:
      return command(
        backend.commands.filter(const ChatFilterWrite.delete(ChatFilterId(99))),
      );
    case ChatServerRequest.contactCommand:
      return command(backend.commands.contact(_summary, contact: true));
    case _:
      try {
        await asked();
        return true;
        // Each seam has its own word for a server that was not reached; a
        // refusal or a fault of any other type fails the test.
      } on SyncUnreachable {
        return false;
      } on ChatHistoryUnreachable {
        return false;
      } on MessageChangesUnreachable {
        return false;
      } on PresenceUnreachable {
        return false;
      } on ReactionsUnreachable {
        return false;
      } on MentionsUnreachable {
        return false;
      } on ChatsUnreachable {
        return false;
      } on NotifySettingsUnreachable {
        return false;
      } on OpenedContentUnreachable {
        return false;
      } on ChatServerUnreachable {
        return false;
      } on UploadTransportException catch (failure) {
        if (failure.kind != TransferFailureKind.network) rethrow;
        return false;
      }
  }
}

final ChatDataSource _source = GeneratedChatDataSource(messageCount: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final request in ChatServerRequest.values) {
    for (final (name, cut)
        in <(String, void Function(ConnectionMonitor, AccountBackend$Fake))>[
          (
            'the network gone',
            (monitor, _) => monitor.networkChanged(online: false),
          ),
          (
            'the server silent',
            (_, backend) => backend.serverLink.silent.value = true,
          ),
          ('the account closed', (_, backend) => backend.dispose()),
        ]) {
      test('${request.name}: answered, and not with $name', () async {
        final monitor = ConnectionMonitor(network: true);
        final server = ChatServer$Fake(
          seed: AccountSeed(
            self: TestAccount.me,
            people: const [SeedPerson(UserId(7), 'Ada Byron')],
            chats: const [
              SeedChat(
                id: _ada,
                title: 'Ada',
                kind: ChatDeliveryKind.privateChat,
                actors: [UserId(7)],
              ),
            ],
            packs: BundledPacks.packs,
            content: BundledPacks.items,
          ),
        );
        final backend = await AccountBackend$Fake.open(
          server: server,
          draftOf: (_) async => null,
          monitor: monitor,
          media: OutgoingMedia(),
          describe: BundledPacks.describe,
          ids: LocalIdStore(FakeKeyValueStore()),
        );
        addTearDown(() {
          backend.dispose();
          server.dispose();
          monitor.dispose();
        });
        server.open(_ada, nextId: 0);
        expect(await _reached(backend, request), isTrue);

        cut(monitor, backend);

        expect(await _reached(backend, request), isFalse);
      });
    }
  }
}
