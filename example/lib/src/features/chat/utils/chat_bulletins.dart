import 'package:attach_model/attach_model.dart' show SendRejection;
import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/utils/russian_plural.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_copy_feedback.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The words of the chat's own bulletins (ADR 045: a bulletin's message is
/// the host's). A pack's texts are the chrome's `PackSheetStrings`, and the
/// Undo label `BulletinStrings`.
///
/// [english] holds the English texts; [russian] is the demo's language, as
/// `demoChromeStrings` is.
@immutable
final class ChatBulletinStrings {
  /// A set of every text.
  const ChatBulletinStrings({
    required this.favouriteAdded,
    required this.favouriteRemoved,
    required this.recentRemoved,
    required this.favouritesLimit,
    required this.favouriteReplaced,
    required this.gifsLimit,
    required this.gifReplaced,
    required this.gifSaved,
    required this.messageCopied,
    required this.textCopied,
    required this.codeCopied,
    required this.linkCopied,
    required this.formatOffer,
    required this.notSent,
    required this.editFailed,
    required this.editLost,
  });

  /// The English texts.
  static const ChatBulletinStrings english = ChatBulletinStrings(
    favouriteAdded: 'Sticker was added to Favorites',
    favouriteRemoved: 'Sticker was removed from Favorites',
    recentRemoved: 'Sticker was removed from Recent',
    favouritesLimit: _englishFavouritesLimit,
    favouriteReplaced: 'An older sticker was replaced with this one.',
    gifsLimit: _englishGifsLimit,
    gifReplaced: 'An older GIF was replaced with this one.',
    gifSaved: 'Added to saved GIFs',
    messageCopied: 'Message copied to clipboard.',
    textCopied: 'Text copied to clipboard',
    codeCopied: 'Code copied to clipboard',
    linkCopied: 'Link copied to clipboard',
    formatOffer: 'Apply formatting',
    notSent: _englishNotSent,
    editFailed: "Sorry, you can't edit this message.",
    editLost:
        'Not sent: the video or the edits made to it are gone. It is never '
        'sent without them.',
  );

  /// The demo's Russian.
  static const ChatBulletinStrings russian = ChatBulletinStrings(
    favouriteAdded: 'Стикер добавлен в Избранное',
    favouriteRemoved: 'Стикер удалён из Избранного',
    recentRemoved: 'Стикер удалён из Недавних',
    favouritesLimit: _russianFavouritesLimit,
    favouriteReplaced: 'Более старый стикер заменён этим.',
    gifsLimit: _russianGifsLimit,
    gifReplaced: 'Более старый GIF заменён этим.',
    gifSaved: 'GIF добавлен в сохранённые',
    messageCopied: 'Сообщение скопировано в буфер обмена.',
    textCopied: 'Текст скопирован в буфер обмена',
    codeCopied: 'Код скопирован в буфер обмена',
    linkCopied: 'Ссылка скопирована в буфер обмена',
    formatOffer: 'Применить форматирование',
    notSent: _russianNotSent,
    editFailed: 'К сожалению, это сообщение нельзя изменить.',
    editLost:
        'Не отправлено: исходного видео или правок больше нет. Без правок оно '
        'не отправляется.',
  );

  /// The set the demo shows: [russian], the language of its chrome strings.
  static const ChatBulletinStrings demo = russian;

  /// A sticker became a favourite.
  final String favouriteAdded;

  /// A sticker stopped being one.
  final String favouriteRemoved;

  /// A sticker left the recents.
  final String recentRemoved;

  /// The favourites are full at this many.
  final String Function(int limit) favouritesLimit;

  /// The oldest favourite made room.
  final String favouriteReplaced;

  /// The saved GIFs are full at this many.
  final String Function(int limit) gifsLimit;

  /// The oldest saved GIF made room.
  final String gifReplaced;

  /// A GIF was saved.
  final String gifSaved;

  /// A message was copied.
  final String messageCopied;

  /// Selected text or messages were copied.
  final String textCopied;

  /// Code was copied.
  final String codeCopied;

  /// A link was copied.
  final String linkCopied;

  /// The offer to apply the formatting of a plain paste.
  final String formatOffer;

  /// A send the plan refused, saying why.
  final String Function(SendRejection rejection) notSent;

  /// The server refused an edit of a message, which went back to its text
  /// before the edit.
  final String editFailed;

  /// An edited video could not be made again to be sent, and was not sent as
  /// it was picked.
  final String editLost;
}

String _englishFavouritesLimit(int limit) => 'Limit of $limit Stickers Reached';

String _englishGifsLimit(int limit) => 'Limit of $limit GIFs Reached';

String _russianFavouritesLimit(int limit) =>
    'Достигнут лимит в $limit ${RussianPlural.wordOf(limit, 'стикер', 'стикера', 'стикеров')}';

String _russianGifsLimit(int limit) => 'Достигнут лимит в $limit GIF';

String _englishNotSent(SendRejection rejection) => switch (rejection) {
  SendRejection.empty => 'Not sent: nothing to send',
  SendRejection.captionTooLong => 'Not sent: the caption is too long',
  SendRejection.timerWithSchedule =>
    'Not sent: media with a timer cannot be scheduled',
  SendRejection.scheduleNotAllowed =>
    'Not sent: scheduled messages are not available here',
};

String _russianNotSent(SendRejection rejection) => switch (rejection) {
  SendRejection.empty => 'Не отправлено: нечего отправлять',
  SendRejection.captionTooLong => 'Не отправлено: подпись слишком длинная',
  SendRejection.timerWithSchedule =>
    'Не отправлено: медиа с таймером нельзя запланировать',
  SendRejection.scheduleNotAllowed =>
    'Не отправлено: отложенная отправка здесь недоступна',
};

/// The chat's bulletins: what each says, what leads it, and how long it
/// stays. Values only; the chat screen shows them through its
/// `BulletinController`.
///
/// Animated bulletin icons are not bundled with the demo; the icons here are
/// chrome icons the host registers ([icons]) in their place.
abstract final class ChatBulletins {
  /// A copy.
  static const ChromeIconId copyIcon = ChromeIconId.copy;

  /// A copied link.
  static const ChromeIconId linkIcon = ChromeIconId.link;

  /// A saved GIF.
  static const ChromeIconId savedGifIcon = ChromeIconId.gif;

  /// An error.
  static const ChromeIconId infoIcon = ChromeIconId('bulletin.info');

  /// The painters of the ids above that the chrome does not have; the host
  /// registers them in a `ChromeIconScope` over its `BulletinHost`.
  static const Map<ChromeIconId, ChromeIconPainter> icons = {
    infoIcon: ChromeIconPainter.font(Icons.info_outline_rounded),
  };

  /// How long a "limit reached, older one replaced" bulletin stays: 3500 ms.
  static const BulletinDuration replaced = BulletinDuration.exactly(
    Duration(milliseconds: 3500),
  );

  /// The bulletin after [applied], a sticker or GIF edit the user asked for,
  /// or null when none is shown (a GIF unsaved, a pack's edit:
  /// that is the pack sheet host's). [limits] names the full list.
  ///
  /// Each is [BulletinDuration.short], written out: the factory's length
  /// rule would make these texts long.
  static Bulletin? ofLibraryEdit(
    AppliedEdit applied, {
    required LibraryLimits limits,
    required ChatBulletinStrings strings,
  }) {
    // A full list of recent stickers replaces its oldest; the same holds for
    // the saved GIFs.
    Bulletin limit(ContentKey key, String title, String message) => Bulletin(
      title: title,
      message: message,
      leading: BulletinLeading.thumbnail(key),
      duration: replaced,
    );
    Bulletin sticker(ContentKey key, String message) => Bulletin(
      message: message,
      leading: BulletinLeading.thumbnail(key),
      duration: BulletinDuration.short,
    );
    return switch ((applied.edit, applied.evicted)) {
      (LibraryEdit$FavouriteSticker(:final key), _?) => limit(
        key,
        strings.favouritesLimit(limits.favouriteStickers),
        strings.favouriteReplaced,
      ),
      (LibraryEdit$FavouriteSticker(:final key), null) => sticker(
        key,
        strings.favouriteAdded,
      ),
      (LibraryEdit$UnfavouriteSticker(:final key), _) => sticker(
        key,
        strings.favouriteRemoved,
      ),
      (LibraryEdit$RemoveRecentSticker(:final key), _) => sticker(
        key,
        strings.recentRemoved,
      ),
      (LibraryEdit$SaveGif(:final key), _?) => limit(
        key,
        strings.gifsLimit(limits.savedGifs),
        strings.gifReplaced,
      ),
      (LibraryEdit$SaveGif(), null) => Bulletin(
        message: strings.gifSaved,
        leading: const BulletinLeading.icon(savedGifIcon),
        duration: BulletinDuration.short,
      ),
      (
        LibraryEdit$AddRecentSticker() ||
            LibraryEdit$UnsaveGif() ||
            LibraryPackEdit() ||
            LibraryEdit$ReorderPacks(),
        _,
      ) =>
        null,
    };
  }

  /// The bulletin after a copy of [kind]: short, with the copy or the link
  /// icon.
  /// Whether one shows at all is `ChatCopyFeedback`'s.
  static Bulletin copied(ChatCopyKind kind, ChatBulletinStrings strings) =>
      switch (kind) {
        ChatCopyKind.link => Bulletin(
          message: strings.linkCopied,
          leading: const BulletinLeading.icon(linkIcon),
          duration: BulletinDuration.short,
        ),
        ChatCopyKind.messages ||
        ChatCopyKind.textSelection ||
        ChatCopyKind.code => Bulletin(
          message: switch (kind) {
            ChatCopyKind.messages => strings.messageCopied,
            ChatCopyKind.code => strings.codeCopied,
            _ => strings.textCopied,
          },
          leading: const BulletinLeading.icon(copyIcon),
          duration: BulletinDuration.short,
        ),
      };

  /// An error: short, with the info icon.
  static Bulletin error(String message) => Bulletin(
    message: message,
    leading: const BulletinLeading.icon(infoIcon),
    duration: BulletinDuration.short,
  );

  /// A send the plan refused for [rejection]: an [error] in [strings]'
  /// words, never the reason's name.
  static Bulletin notSent(
    SendRejection rejection,
    ChatBulletinStrings strings,
  ) => error(strings.notSent(rejection));

  /// An edit the server refused: an [error] in [strings]' words.
  static Bulletin editFailed(ChatBulletinStrings strings) =>
      error(strings.editFailed);

  /// An edited video that cannot be sent any more: an [error] in [strings]'
  /// words.
  static Bulletin editLost(ChatBulletinStrings strings) =>
      error(strings.editLost);

  /// A plain notice; the factory's length rule picks its duration.
  static Bulletin notice(String message) => Bulletin(message: message);

  /// An attempted action the chat denies, with the info icon and, for a
  /// restriction the user can lift, [action].
  ///
  /// As a [hint] it stays up as long as a hint at a control does (the
  /// touch families, which show the denial at the control it was tried
  /// on); otherwise it is a toast on the length rule (desktop, web).
  static Bulletin denied(
    String message, {
    required bool hint,
    BulletinAction? action,
  }) => Bulletin(
    message: message,
    leading: const BulletinLeading.icon(infoIcon),
    action: action,
    duration: hint
        ? const BulletinDuration.exactly(ChromeHintTiming.controlHint)
        : null,
  );

  /// The offer to apply the formatting of a plain paste: up until the
  /// offer's owner ends it, and [onApply] on a tap.
  static Bulletin formatOffer(
    ChatBulletinStrings strings, {
    required VoidCallback onApply,
  }) => Bulletin(
    message: strings.formatOffer,
    duration: BulletinDuration.untilDismissed,
    onTap: onApply,
  );

  // --- Look ---

  /// The builders of [policy]'s platform family, with a thumbnail of a
  /// content key drawn through the asset cache (a sticker is its own
  /// thumbnail): the Android card as glass over the chat (the card turns to
  /// glass in a chat only), the iOS blurred card, the
  /// desktop toast. Over anything but the chat ([overChat] false: a sheet)
  /// the Android card is the plain one.
  static BulletinBuilders buildersFor(
    BulletinPolicy policy, {
    bool overChat = true,
  }) => switch (policy) {
    BulletinPolicy$IOS() => BulletinIOS.builders(
      animation: _content,
      thumbnail: _content,
    ),
    BulletinPolicy$Desktop() => DesktopBulletinBuilders.create(
      animation: _content,
      thumbnail: _content,
    ),
    _ => BulletinBuilders$Android.create(
      glass: overChat,
      animation: _content,
      thumbnail: _content,
    ),
  };

  // A content key, drawn by the asset cache over the box the builder gives
  // its leading; any other source keeps the slot empty.
  static Widget _content(
    BuildContext context,
    Object source,
    BulletinView view,
  ) => switch (source) {
    final ContentKey key => LayoutBuilder(
      builder: (context, constraints) => ContentAssetView(
        content: key,
        preset: AssetPresets.square(
          extent: constraints.biggest.shortestSide,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          // A bulletin's content is a sticker or an emoji: no raster
          // preview under it.
          profile: const AssetProfile(animate: true, rasterPreview: false),
        ),
      ),
    ),
    _ => const SizedBox.shrink(),
  };
}
