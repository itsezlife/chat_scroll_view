import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary, MessageCatchUp, SyncEngine;

/// The bundled chats: every chat opens with the messages the build names, or
/// (over the bundled comments) with its own history.
final class AccountChats$Fake implements AccountChats {
  /// Chats that open with [messages], [user]'s own among them.
  const AccountChats$Fake({
    required this.messages,
    required this.user,
    this.showcaseClips = const [],
  });

  /// What a chat opens with.
  final BundledMessages messages;

  /// Bodies the showcase shows after its own clips.
  final List<String> showcaseClips;

  /// Whose messages are the user's own in a chat's history.
  final String user;

  /// The lone chat, which the list does not have: the chat screen's own
  /// source is its.
  @override
  ChatId get start => const ChatId('chat');

  // The generated messages are made anew at each open.
  @override
  bool get outliveLaunch => switch (messages) {
    BundledMessages.showcase || BundledMessages.sizes => false,
    BundledMessages.comments || BundledMessages.commentsWithShowcase => true,
  };

  @override
  List<ChatSummary> get bundled => BundledAccount.summaries;

  @override
  bool isSaved(CachedChatId chat) =>
      BundledAccount.isSaved(ChatId.ofAccount(chat));

  @override
  Future<ChatDataSource> Function()? loaderOf(
    ChatId chatId, {
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  }) => switch (messages) {
    BundledMessages.showcase => _showcase,
    BundledMessages.commentsWithShowcase => _commentsWithShowcase,
    BundledMessages.sizes => _sizeMix,
    BundledMessages.comments when chatId == start => null,
    BundledMessages.comments => () => _history(chatId),
  };

  // The history of a chat of the list ([DemoChatHistory]): its own closing
  // messages after the shared comments and media, Saved Messages the user's
  // own.
  Future<ChatDataSource> _history(ChatId chatId) async =>
      CommentsDataSource.demoChat(
        await CommentsDataSource.readManifest(),
        DemoChatHistory.of(chatId, user: user),
        tailMedia: DemoMediaMessages.all,
      );

  // Four rounds of the showcase bodies: custom emoji in the text, spoilers,
  // mentions and the emoji-only layouts.
  Future<ChatDataSource> _showcase() async {
    final bodies = ShowcaseBodies.withClips(showcaseClips);
    return GeneratedChatDataSource(
      messageCount: bodies.length * 4,
      style: GeneratedMessageStyle.showcase,
      showcase: bodies,
    );
  }

  // Runs of one-line, medium and long messages in every mix.
  static Future<ChatDataSource> _sizeMix() async => GeneratedChatDataSource(
    messageCount: sizeMixRun * 5 * 20,
    style: GeneratedMessageStyle.sizeMix,
  );

  // The bundled comments, then one round of the showcase bodies, then the
  // media messages as the newest.
  Future<ChatDataSource> _commentsWithShowcase() => CommentsDataSource.load(
    tailBodies: ShowcaseBodies.withClips(showcaseClips),
    tailMedia: DemoMediaMessages.all,
  );
}
