import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:meta/meta.dart';

/// What one demo chat of the list shipped with, past the comments every
/// group shares: the messages that close its history (its newest, which its
/// chat list row previews), who wrote them, and for Saved Messages that the
/// whole history is the user's own.
///
/// The chat that opens and the row that previews it read the same history
/// (`ChatSeed$Comments.of`), so a row's top is
/// the message the chat ends with.
@immutable
final class SeedChatHistory {
  /// A history closed by [closing] (newest last), written by
  /// [closingSender] (a member by rotation when null); [ownBy] makes the
  /// whole history that user's own.
  const SeedChatHistory({
    this.closing = const [],
    this.closingSender,
    this.ownBy,
  });

  /// Saved Messages: the user's own notes, a photo and a captioned one.
  factory SeedChatHistory.saved(SelfUser user) => SeedChatHistory(
    closing: const [
      'Notes to self: pick up the **prints** on Friday',
      'Ideas\n- a wallpaper per chat\n- ||a secret one||',
    ],
    ownBy: user,
  );

  /// The history of the demo chat [chatId] for [user].
  factory SeedChatHistory.of(ChatId chatId, {required SelfUser user}) =>
      switch (chatId) {
        'saved' => SeedChatHistory.saved(user),
        'design-review' => const SeedChatHistory(
          closing: ['The wallpaper moves on send now'],
        ),
        'ada' => SeedChatHistory(
          closing: [StickerMessageBody.of(LottieStickerPack.stickers[2])],
          closingSender: BundledPeople.ada,
        ),
        'moderated' => const SeedChatHistory(
          closing: ['Photos and stickers are off for new members'],
        ),
        'slow-lane' => const SeedChatHistory(
          closing: ['One message every 30 seconds, please'],
        ),
        'release-train' => const SeedChatHistory(
          closing: ['Profile build is up on the device'],
        ),
        'grace' => const SeedChatHistory(
          closing: ['See you tomorrow'],
          closingSender: BundledPeople.grace,
        ),
        'perf-notes' => const SeedChatHistory(
          closing: ['p99 raster *under budget* on open, ||finally||'],
        ),
        'helper-bot' => const SeedChatHistory(
          closing: ['Send /help to see what I can do'],
          closingSender: BundledPeople.helperBot,
        ),
        'weekly-digest' => const SeedChatHistory(
          closing: ['Issue 42: **scroll physics**, from fling to settle'],
        ),
        'old-project' => const SeedChatHistory(
          closing: ['Wrapping up, thanks everyone'],
        ),
        'linus' => const SeedChatHistory(
          closing: ['Talk next week'],
          closingSender: BundledPeople.linus,
        ),
        _ => const SeedChatHistory(),
      };

  /// The markdown bodies that close the history, newest last.
  final List<String> closing;

  /// Who wrote [closing]; null for a member by rotation.
  final SeedPerson? closingSender;

  /// The user whose own the whole history is (Saved Messages), or null.
  final SelfUser? ownBy;

  /// The media messages a history of the user's own keeps: two of them.
  List<SeedMediaMessage> ownMedia(List<SeedMediaMessage> all) =>
      all.take(2).toList(growable: false);
}
