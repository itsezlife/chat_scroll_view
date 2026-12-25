import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';

/// What every chat of the in-process server starts with: the messages the
/// build names, or (over the bundled comments) the chat's own history.
final class ChatSeeds {
  /// Chats that start with [messages], dated [at] where the messages have no
  /// time of their own; [user]'s own are among them.
  ChatSeeds({
    required this.messages,
    required this.user,
    required this.at,
    this.showcaseClips = const [],
  });

  /// The lone chat, which the list does not have: the comments and the media
  /// messages, nothing after them.
  static const ChatId lone = ChatId('chat');

  /// What a chat starts with.
  final BundledMessages messages;

  /// Whose messages are the user's own.
  final String user;

  /// When the messages that carry no time were sent. The same at every
  /// launch, so the device's copy of them stays right.
  final DateTime at;

  /// Bodies the showcase shows after its own clips.
  final List<String> showcaseClips;

  final Map<ChatId, Future<ChatSeed>> _$seeds = {};

  // The chats share the comments, so one of them parsed serves the rest.
  Future<CommentsAssets>? _$comments;

  /// The seed of [chatId], made once. A read of the bundle that failed is
  /// tried again at the next call.
  Future<ChatSeed> of(ChatId chatId) =>
      _$seeds[chatId] ??= _make(chatId).onError<Object>((error, stackTrace) {
        _$seeds.remove(chatId);
        _$comments = null;
        Error.throwWithStackTrace(error, stackTrace);
      });

  Future<ChatSeed> _make(ChatId chatId) async => switch (messages) {
    BundledMessages.showcase => _showcase(),
    BundledMessages.sizes => _sizeMix(),
    // The comments, then one round of the showcase bodies, then the media
    // messages as the newest.
    BundledMessages.commentsWithShowcase => ChatSeed$Comments(
      await _comments(),
      at: at,
      bodies: ShowcaseBodies.withClips(showcaseClips),
      media: DemoMediaMessages.all,
    ),
    BundledMessages.comments when chatId == lone => ChatSeed$Comments(
      await _comments(),
      at: at,
      media: DemoMediaMessages.all,
    ),
    // A chat of the list: its own closing messages after the shared comments
    // and media, Saved Messages the user's own.
    BundledMessages.comments => ChatSeed$Comments.of(
      await _comments(),
      DemoChatHistory.of(chatId, user: user),
      at: at,
      media: DemoMediaMessages.all,
    ),
  };

  Future<CommentsAssets> _comments() => _$comments ??= CommentsAssets.load();

  // Four rounds of the showcase bodies: custom emoji in the text, spoilers,
  // mentions and the emoji-only layouts.
  ChatSeed _showcase() {
    final bodies = ShowcaseBodies.withClips(showcaseClips);
    return ChatSeed$Generated(
      GeneratedMessages(
        count: bodies.length * 4,
        style: GeneratedMessageStyle.showcase,
        showcase: bodies,
      ),
    );
  }

  // Runs of one-line, medium and long messages in every mix.
  static ChatSeed _sizeMix() => ChatSeed$Generated(
    GeneratedMessages(
      count: GeneratedMessages.sizeMixRun * 5 * 20,
      style: GeneratedMessageStyle.sizeMix,
    ),
  );
}
