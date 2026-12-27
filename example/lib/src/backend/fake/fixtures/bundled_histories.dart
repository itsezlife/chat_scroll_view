import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_histories.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';

/// The bundled chats' messages: the ones the build names and, over the
/// bundled comments, the chat's own closing messages.
final class BundledHistories implements SeedHistories {
  /// Chats that open with [messages], [self]'s own among them.
  BundledHistories({
    required this.messages,
    required this.self,
    this.showcaseClips = const [],
  });

  /// What a chat opens with.
  final BundledMessages messages;

  /// Whose messages are the user's own.
  final SelfUser self;

  /// Bodies the showcase shows after its own clips.
  final List<String> showcaseClips;

  // The chats share the comments, so one of them parsed serves the rest.
  Future<CommentsAssets>? _$comments;

  @override
  Future<ChatSeed> of(ChatId chatId, {required DateTime at}) async =>
      switch (messages) {
        BundledMessages.showcase => _showcase(),
        BundledMessages.sizes => _sizeMix(),
        // The comments, one round of the showcase bodies, the media messages,
        // then the chat's own closing messages, which its row previews.
        BundledMessages.commentsWithShowcase => _withShowcase(
          await _comments(),
          SeedChatHistory.of(chatId, user: self),
          at: at,
        ),
        // The chat's own closing messages after the shared comments and media,
        // Saved Messages the user's own.
        BundledMessages.comments => ChatSeed$Comments.of(
          await _comments(),
          SeedChatHistory.of(chatId, user: self),
          at: at,
          media: SeedMediaMessages.all,
        ),
      };

  ChatSeed _withShowcase(
    CommentsAssets comments,
    SeedChatHistory history, {
    required DateTime at,
  }) => ChatSeed$Comments(
    comments,
    at: at,
    bodies: ShowcaseBodies.withClips(showcaseClips),
    media: SeedMediaMessages.all,
    closing: history.closing,
    closingSender: switch (history.ownBy) {
      final user? => SeedPerson.self(user),
      null => history.closingSender,
    },
  );

  // A read of the bundle that failed is tried again at the next call.
  Future<CommentsAssets> _comments() => _$comments ??=
      CommentsAssets.load(self: self.id).onError<Object>((error, stackTrace) {
        _$comments = null;
        Error.throwWithStackTrace(error, stackTrace);
      });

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
