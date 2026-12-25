import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/lottie_sticker_pack.dart';
import 'package:meta/meta.dart';

/// What one demo chat of the list shipped with, past the comments every
/// group shares: the messages that close its history (its newest, which its
/// chat list row previews), who wrote them, and for Saved Messages that the
/// whole history is the user's own.
///
/// The chat that opens and the row that previews it read the same history
/// (`CommentsDataSource.demoChat`, the demo update log), so a row's top is
/// the message the chat ends with.
@immutable
final class DemoChatHistory {
  /// A history closed by [closing] (newest last), written by
  /// [closingSender] (a member by rotation when null); [ownBy] makes the
  /// whole history that user's own.
  const DemoChatHistory({
    this.closing = const [],
    this.closingSender,
    this.ownBy,
  });

  /// Saved Messages: the user's own notes, a photo and a captioned one.
  factory DemoChatHistory.saved(String user) => DemoChatHistory(
    closing: const [
      'Notes to self: pick up the **prints** on Friday',
      'Ideas\n- a wallpaper per chat\n- ||a secret one||',
    ],
    ownBy: user,
  );

  /// The history of the demo chat [chatId] for [user].
  factory DemoChatHistory.of(ChatId chatId, {required String user}) =>
      switch (chatId) {
        'saved' => DemoChatHistory.saved(user),
        'design-review' => const DemoChatHistory(
          closing: ['The wallpaper moves on send now'],
        ),
        'ada' => DemoChatHistory(
          closing: [StickerMessageBody.of(LottieStickerPack.stickers[2])],
          closingSender: 'Ada',
        ),
        'moderated' => const DemoChatHistory(
          closing: ['Photos and stickers are off for new members'],
        ),
        'slow-lane' => const DemoChatHistory(
          closing: ['One message every 30 seconds, please'],
        ),
        'release-train' => const DemoChatHistory(
          closing: ['Profile build is up on the device'],
        ),
        'grace' => const DemoChatHistory(
          closing: ['See you tomorrow'],
          closingSender: 'Grace',
        ),
        'perf-notes' => const DemoChatHistory(
          closing: ['p99 raster *under budget* on open, ||finally||'],
        ),
        'helper-bot' => const DemoChatHistory(
          closing: ['Send /help to see what I can do'],
          closingSender: 'Helper Bot',
        ),
        'weekly-digest' => const DemoChatHistory(
          closing: ['Issue 42: **scroll physics**, from fling to settle'],
        ),
        'old-project' => const DemoChatHistory(
          closing: ['Wrapping up, thanks everyone'],
        ),
        'linus' => const DemoChatHistory(
          closing: ['Talk next week'],
          closingSender: 'Linus',
        ),
        _ => const DemoChatHistory(),
      };

  /// The markdown bodies that close the history, newest last.
  final List<String> closing;

  /// Who wrote [closing]; null for a member by rotation.
  final String? closingSender;

  /// The user whose own the whole history is (Saved Messages), or null.
  final String? ownBy;

  /// The media messages a history of the user's own keeps: two of them.
  List<DemoMediaMessage> ownMedia(List<DemoMediaMessage> all) =>
      all.take(2).toList(growable: false);
}
