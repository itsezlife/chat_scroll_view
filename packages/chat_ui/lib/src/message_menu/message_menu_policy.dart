/// What the chat's message menu offers, decided in one place: which
/// gestures open it at all, and for a message in a given state, a press at a
/// given point, the chat's rights and the platform, the ordered entries and
/// whether the reaction row shows.
///
/// Every trigger that may open the menu (a tap on a message or beside it, a
/// long press, an item's options, a press on its media, a secondary click,
/// the failed badge, the options' semantics action) asks
/// [MessageMenuPolicy.outcomeOf] whether its gesture opens the menu there,
/// then [MessageMenuPolicy.answer] for the entries; the host turns the answer
/// into rows of its own. Pure Dart: the caller picks the platform, and tells
/// what it reads of the **selection policy**
/// ([MessageMenuQuery.selectsByPointer]).
library;

import 'package:chat_capabilities/chat_capabilities.dart'
    show ProtectionFlags, WriteAccess, WriteAccess$CanWrite;
import 'package:content_model/content_model.dart' show ContentKey, PackId;
import 'package:meta/meta.dart';

/// An entry of the message menu, in no particular order; the policy orders
/// them.
enum MessageMenuEntry {
  /// Send a failed message again.
  retry,

  /// Reply to the message.
  reply,

  /// Copy the message's text.
  copy,

  /// Copy the live text selection.
  copySelectedText,

  /// Copy the selected messages as text.
  copySelectedMessages,

  /// Copy the address of the pressed link or link preview.
  copyLink,

  /// Copy the pressed inline code.
  copyCode,

  /// Add the message's sticker to the favourites.
  addFavourite,

  /// Take the message's sticker out of the favourites.
  removeFavourite,

  /// Open (or add) the pack of the message's sticker.
  viewPack,

  /// Save the message's GIF.
  saveGif,

  /// Make a notification tone of the message's audio
  /// ([MessageMenuSubject.canSaveTone]).
  saveTone,

  /// Where the per-item rows of the media the press reaches go (the save
  /// entry, copy image, share …); the host fills it, possibly with nothing.
  media,

  /// Edit the message.
  edit,

  /// Pin the message.
  pin,

  /// Forward the message.
  forward,

  /// Forward the one item of an album the press was on.
  forwardItem,

  /// Forward the selected messages.
  forwardSelected,

  /// Cancel the sending of the whole message on its way.
  cancelSending,

  /// Cancel the sending of the one item the press was on.
  cancelSendingItem,

  /// Cancel an edit the server has not applied yet: the message goes back
  /// to its text before the edit.
  cancelEditing,

  /// Delete a message the server does not have (failed, or on its way where
  /// the platform calls it Delete): its send is cancelled and its row goes.
  deleteUnsent,

  /// Delete the message.
  delete,

  /// Delete the one item of an album the press was on; the rest stays.
  deleteItem,

  /// Delete the selected messages.
  deleteSelected,

  /// Start message selection at the message.
  select,

  /// Extend the selection up to the message.
  selectUpTo,

  /// Clear the message selection.
  clearSelection,

  /// Open the host's own log of the message, where it keeps one
  /// ([MessageMenuQuery.hasLogs]).
  logs,

  /// Open the packs of the custom emoji in the message
  /// ([MessageMenuSubject.hasEmojiPacks]); a host may draw it apart from the
  /// rows.
  emojiPacks,
}

/// The gesture that may open the message menu.
enum MessageMenuGesture {
  /// A primary tap (a touch, a click): on the bubble, beside it, on an
  /// item's options or on the failed badge.
  tap,

  /// A long press, before the viewport starts a selection.
  longPress,

  /// A secondary click (a right click, a two-finger tap on a pointer).
  secondaryClick,
}

/// What a [MessageMenuGesture] does at a point, on a platform.
enum MessageMenuGestureOutcome {
  /// The message menu opens (with [MessageMenuPolicy.answer]'s entries;
  /// none opens nothing).
  menu,

  /// The viewport's message selection takes it (a long press selects).
  selection,

  /// Nothing: the gesture opens no menu there and starts no selection.
  none,
}

/// Where the message is on its way to the server.
enum MessageMenuDelivery {
  /// The server has it (or it is someone else's).
  sent,

  /// The user's own, preparing, uploading or publishing.
  sending,

  /// The user's own, failed to send.
  failed,
}

/// Where the press that opens the menu landed.
enum MessageMenuPoint {
  /// On the message's bubble (text, caption, padding).
  bubble,

  /// In the message's row, beside the bubble.
  beside,

  /// On one item of the message's media.
  media,

  /// On the options affordance of one item of the message's media.
  options,

  /// On the failed badge of a message that failed to send.
  statusBadge,
}

/// The inline element under the press.
enum MessageMenuInlineHit {
  /// None.
  none,

  /// A link, or a link preview card.
  link,

  /// Inline code.
  code,
}

/// How the press relates to a live message selection.
enum MessageMenuSelection {
  /// No message selection.
  none,

  /// The pressed message is selected.
  pressedSelected,

  /// The pressed message is not selected.
  pressedNotSelected,
}

/// How the press relates to a live text selection in the message.
enum MessageMenuTextSelection {
  /// No text selection in the message.
  none,

  /// The press is on the selected range.
  pressedOnRange,

  /// The message has a selected range, and the press is elsewhere.
  elsewhere,
}

/// Whether what a message has stays once it was opened.
enum MessageMenuLife {
  /// It stays.
  stays,

  /// It goes once it was opened (at once, or some seconds later), and is
  /// still there.
  goes,

  /// It went: the message is a line that says so.
  gone,
}

/// The sticker or GIF a message is, for the entries that act on it.
@immutable
sealed class MessageMenuContent {
  const MessageMenuContent._(this.key);

  /// A sticker: its [pack] (null when it has none) and whether that pack is
  /// installed, and whether the sticker is a favourite.
  const factory MessageMenuContent.sticker({
    required ContentKey key,
    required PackId? pack,
    required bool packInstalled,
    required bool favourite,
  }) = MessageMenuContent$Sticker;

  /// A GIF.
  const factory MessageMenuContent.gif({required ContentKey key}) =
      MessageMenuContent$Gif;

  /// The content.
  final ContentKey key;
}

/// [MessageMenuContent.sticker].
final class MessageMenuContent$Sticker extends MessageMenuContent {
  /// A sticker.
  const MessageMenuContent$Sticker({
    required ContentKey key,
    required this.pack,
    required this.packInstalled,
    required this.favourite,
  }) : super._(key);

  /// Its pack, or null.
  final PackId? pack;

  /// Whether [pack] is installed.
  final bool packInstalled;

  /// Whether the sticker is among the favourites.
  final bool favourite;
}

/// [MessageMenuContent.gif].
final class MessageMenuContent$Gif extends MessageMenuContent {
  /// A GIF.
  const MessageMenuContent$Gif({required ContentKey key}) : super._(key);
}

/// The message a menu is over, as far as its entries care.
@immutable
final class MessageMenuSubject {
  /// A message; every field defaults to a plain sent message with nothing
  /// to copy that the user may not edit.
  const MessageMenuSubject({
    this.delivery = MessageMenuDelivery.sent,
    this.hasText = false,
    this.hasMedia = false,
    this.album = false,
    this.editable = false,
    this.editPending = false,
    this.hasEmojiPacks = false,
    this.canSaveTone = false,
    this.life = MessageMenuLife.stays,
    this.content,
  });

  /// Where it is on its way.
  final MessageMenuDelivery delivery;

  /// Whether it has text to copy (its text or its media's caption).
  final bool hasText;

  /// Whether it carries media items.
  final bool hasMedia;

  /// Whether it carries more than one media item (an album, a file stack),
  /// so a press on one item may act on that item alone.
  final bool album;

  /// Whether the user may edit it: the host's rule (whose it is, what it
  /// is, how old). Only a sent message is ever edited.
  final bool editable;

  /// Whether a sent message has an edit the server has not applied yet
  /// (the clock): the menu offers Cancel editing.
  final bool editPending;

  /// Whether its text has custom emoji of packs the host can open.
  final bool hasEmojiPacks;

  /// Whether its audio, or the pressed item's, can become a notification tone
  /// (`ToneSaver.offers`). A browser never offers it.
  final bool canSaveTone;

  /// Whether what it has stays once it was opened.
  final MessageMenuLife life;

  /// The sticker or GIF it is, or null.
  final MessageMenuContent? content;
}

/// One question to the policy: the message, where the press landed, the
/// selections it meets and the chat's rights.
@immutable
final class MessageMenuQuery {
  /// A question.
  const MessageMenuQuery({
    required this.subject,
    this.point = MessageMenuPoint.bubble,
    this.hit = MessageMenuInlineHit.none,
    this.selection = MessageMenuSelection.none,
    this.canSelectUpTo = false,
    this.textSelection = MessageMenuTextSelection.none,
    this.protection = ProtectionFlags.none,
    this.writeAccess = const WriteAccess.canWrite(),
    this.pressedPhoto = false,
    this.selectsByPointer = false,
    this.hasLogs = false,
    this.isGroup = false,
  });

  /// The message.
  final MessageMenuSubject subject;

  /// Where the press landed.
  final MessageMenuPoint point;

  /// The inline element under it.
  final MessageMenuInlineHit hit;

  /// The message selection it meets.
  final MessageMenuSelection selection;

  /// Whether the selection can be extended up to the message (a chain under
  /// the cap).
  final bool canSelectUpTo;

  /// The text selection it meets.
  final MessageMenuTextSelection textSelection;

  /// What protection denies for the message (or the selected ones).
  final ProtectionFlags protection;

  /// Whether the user may write in the chat.
  final WriteAccess writeAccess;

  /// Whether the item the press was on ([MessageMenuPoint.media] or
  /// [MessageMenuPoint.options]) is a photo.
  final bool pressedPhoto;

  /// Whether the chat's **selection policy** is the desktop one, which a
  /// pointer drives. A browser's follows its device, so it does not follow
  /// from the menu's platform.
  final bool selectsByPointer;

  /// Whether the host keeps a log of the message it can open.
  final bool hasLogs;

  /// Whether the chat is a group or a channel, not one person.
  final bool isGroup;
}

/// The policy's answer: the ordered [entries] (none: no menu opens) and
/// whether the reaction row shows above them.
@immutable
final class MessageMenuAnswer {
  /// An answer.
  const MessageMenuAnswer(this.entries, {required this.reactions});

  /// No menu.
  static const none = MessageMenuAnswer([], reactions: false);

  /// The entries, in order.
  final List<MessageMenuEntry> entries;

  /// Whether the reaction row shows.
  final bool reactions;

  /// Whether a menu opens.
  bool get opens => entries.isNotEmpty;
}

/// Which entries a message menu offers, per platform, one decision per
/// message state, press point and right; its test holds one case per cell.
///
/// | | Android | iOS | desktop | web |
/// |---|---|---|---|---|
/// | opens on ([outcomeOf]) | a tap on or beside the bubble, an item's options, the failed badge; a long press on a failed message (any other long press selects) | as Android, beside the bubble too (a deliberate choice: a long press stays free for text selection) | a secondary click (beside: Select only); no tap, not even on the failed badge | touch: a tap on or beside the bubble (the badge included), never on media or links, a long press selects; mouse: a secondary click |
/// | sending | Copy, Cancel sending (the item, from its options) | Copy, Cancel Sending, Select | Copy, Delete (text) / Cancel upload | Copy |
/// | sent, an edit on its way | Copy, Cancel editing (no reactions) | the sent menu, Cancel editing for Delete | the same | the same |
/// | failed | Retry, Copy (text), Delete | badge: Retry, Delete; bubble: Copy, Delete, Select | Copy, Delete | Copy, Delete |
/// | selection | no menu | no menu | the selection's entries | touch: no menu; mouse: the selection's entries |
/// | reactions | sent | sent | sent, on the bubble | sent, outside a selection |
/// | what goes once it was opened, not opened | the sent menu less Forward, the item's rows, a tone and reactions | the same | the same | the same, less Select |
/// | the line it leaves | Reply, Pin in a group, Delete; a long press opens it too | Reply, Delete; the same | Reply, Delete | Reply, Pin, Delete; a long press does nothing |
/// | a tone of its audio, once sent | first | first | before the item's rows | none |
/// | last, outside a selection | the host's log; then the emoji packs of a sent message | the same | the same, the packs not beside the bubble | the same, the packs beside the bubble only under the touch selection policy |
///
/// A message not sent yet, sending or failed, is never edited, on any
/// platform. An edit on its way shows the clock on every platform, and its
/// cancel takes the message back.
///
/// The web is never the desktop preset: its entries branch on the input
/// (touch or mouse), not on the window's width, which changes only how the
/// menu is presented.
@immutable
sealed class MessageMenuPolicy {
  const MessageMenuPolicy._();

  /// An Android phone.
  const factory MessageMenuPolicy.android() = MessageMenuPolicy$Android;

  /// An iPhone.
  const factory MessageMenuPolicy.iOS() = MessageMenuPolicy$IOS;

  /// A desktop app.
  const factory MessageMenuPolicy.desktop() = MessageMenuPolicy$Desktop;

  /// A browser, driven by [touch] or by a mouse.
  const factory MessageMenuPolicy.web({required bool touch}) =
      MessageMenuPolicy$Web;

  /// What [gesture] does at [query]'s point on this platform: opens the menu,
  /// is the viewport's selection (a long press), or does nothing.
  MessageMenuGestureOutcome outcomeOf(
    MessageMenuGesture gesture,
    MessageMenuQuery query,
  ) {
    final ask = _Ask(query);
    final outcome = _outcomeOf(gesture, ask);
    if (outcome != MessageMenuGestureOutcome.selection ||
        ask.inSelection ||
        selects(ask.subject.life)) {
      return outcome;
    }
    return _longPressUnselectable;
  }

  MessageMenuGestureOutcome _outcomeOf(MessageMenuGesture gesture, _Ask ask);

  // What a long press does on a message that is never selected.
  MessageMenuGestureOutcome get _longPressUnselectable =>
      MessageMenuGestureOutcome.menu;

  /// Whether a message of [life] may be selected: never a line that says what
  /// it had went.
  bool selects(MessageMenuLife life) => life != MessageMenuLife.gone;

  /// The entries for [query]: the message's own, less what protection denies,
  /// then the host's. A menu with none of the message's own does not open for
  /// the host's alone.
  MessageMenuAnswer answer(MessageMenuQuery query) {
    final ask = _Ask(query);
    final answer = switch (ask.subject.life) {
      MessageMenuLife.stays => _answer(ask),
      MessageMenuLife.goes => _answerGoes(_answer(ask)),
      MessageMenuLife.gone => _answerGone(ask),
    };
    final own = [
      for (final entry in answer.entries)
        if (!deniedBy(query.protection, entry)) entry,
    ];
    return MessageMenuAnswer([
      ...own,
      if (own.isNotEmpty) ...ask.hostEntries,
    ], reactions: answer.reactions);
  }

  MessageMenuAnswer _answer(_Ask ask);

  // What goes once it was opened leaves the chat by no way, and nobody
  // reacts to it; its caption is still words of the chat.
  MessageMenuAnswer _answerGoes(MessageMenuAnswer answer) => MessageMenuAnswer([
    for (final entry in answer.entries)
      if (switch (entry) {
        MessageMenuEntry.forward ||
        MessageMenuEntry.forwardItem ||
        MessageMenuEntry.media ||
        MessageMenuEntry.saveTone ||
        MessageMenuEntry.saveGif => false,
        MessageMenuEntry.select ||
        MessageMenuEntry.selectUpTo => selects(MessageMenuLife.goes),
        _ => true,
      })
        entry,
  ], reactions: false);

  // A line has nothing of the message left to act on: it is answered,
  // pinned and deleted.
  MessageMenuAnswer _answerGone(_Ask ask) => ask.inSelection && !_opensSelecting
      ? MessageMenuAnswer.none
      : MessageMenuAnswer([
          if (ask.canWrite) MessageMenuEntry.reply,
          if (_pinsGone(ask.query)) MessageMenuEntry.pin,
          MessageMenuEntry.delete,
        ], reactions: false);

  // Whether a menu opens while messages are selected.
  bool get _opensSelecting => false;

  bool _pinsGone(MessageMenuQuery query) => false;

  /// Whether protection [flags] take [entry] away: every copy of the
  /// message's content, Forward, Save GIF and saving a tone. Copy link stays: it copies an
  /// address, not the message.
  static bool deniedBy(ProtectionFlags flags, MessageMenuEntry entry) =>
      switch (entry) {
        MessageMenuEntry.copy ||
        MessageMenuEntry.copySelectedText ||
        MessageMenuEntry.copySelectedMessages ||
        MessageMenuEntry.copyCode => flags.contains(ProtectionFlags.copy),
        MessageMenuEntry.forward ||
        MessageMenuEntry.forwardItem ||
        MessageMenuEntry.forwardSelected => flags.contains(
          ProtectionFlags.forward,
        ),
        MessageMenuEntry.saveGif ||
        MessageMenuEntry.saveTone => flags.contains(ProtectionFlags.save),
        _ => false,
      };
}

/// [MessageMenuPolicy.android].
final class MessageMenuPolicy$Android extends MessageMenuPolicy {
  /// Android.
  const MessageMenuPolicy$Android() : super._();

  @override
  bool _pinsGone(MessageMenuQuery query) => query.isGroup;

  // A tap opens the menu (a secondary click, from a mouse, is taken as
  // one); a long press selects, but a failed message's is its menu.
  @override
  MessageMenuGestureOutcome _outcomeOf(MessageMenuGesture gesture, _Ask ask) =>
      switch (gesture) {
        MessageMenuGesture.tap ||
        MessageMenuGesture.secondaryClick => MessageMenuGestureOutcome.menu,
        MessageMenuGesture.longPress
            when !ask.inSelection &&
                ask.subject.delivery == MessageMenuDelivery.failed =>
          MessageMenuGestureOutcome.menu,
        MessageMenuGesture.longPress => MessageMenuGestureOutcome.selection,
      };

  @override
  MessageMenuAnswer _answer(_Ask ask) {
    // A tap in a selection toggles it; there is no menu.
    if (ask.inSelection) return MessageMenuAnswer.none;
    return switch (ask.subject.delivery) {
      MessageMenuDelivery.sending => MessageMenuAnswer([
        if (ask.hasCopyableText) MessageMenuEntry.copy,
        // From an item's options the menu is that item's; elsewhere the
        // whole message's (an album cancels all).
        if (ask.query.point == MessageMenuPoint.options)
          MessageMenuEntry.cancelSendingItem
        else
          MessageMenuEntry.cancelSending,
      ], reactions: false),
      MessageMenuDelivery.failed => MessageMenuAnswer([
        MessageMenuEntry.retry,
        // A failed message with media offers no Copy, its caption or not.
        if (ask.hasCopyableText && !ask.subject.hasMedia) MessageMenuEntry.copy,
        MessageMenuEntry.deleteUnsent,
      ], reactions: false),
      // An edit on its way: the message reads as one on its way, its menu
      // Copy and the cancel, which takes the edit back.
      MessageMenuDelivery.sent when ask.subject.editPending =>
        MessageMenuAnswer([
          if (ask.hasCopyableText) MessageMenuEntry.copy,
          MessageMenuEntry.cancelEditing,
        ], reactions: false),
      MessageMenuDelivery.sent => MessageMenuAnswer([
        if (ask.subject.canSaveTone) MessageMenuEntry.saveTone,
        ...ask.mobileInline,
        if (ask.canWrite) MessageMenuEntry.reply,
        if (ask.hasCopyableText && ask.noTextSelection) MessageMenuEntry.copy,
        if (ask.subject.hasMedia) MessageMenuEntry.media,
        ...switch (ask.subject.content) {
          // The pack row only while the pack is not installed.
          MessageMenuContent$Sticker(:final pack, :final packInstalled) => [
            if (pack != null && !packInstalled) MessageMenuEntry.viewPack,
            ask.favouriteEntry,
          ],
          MessageMenuContent$Gif() => [MessageMenuEntry.saveGif],
          null => const <MessageMenuEntry>[],
        },
        // An item's options act on that item (its own message in the
        // album); anywhere else on the whole album.
        if (ask.onAlbumOptions)
          MessageMenuEntry.forwardItem
        else
          MessageMenuEntry.forward,
        MessageMenuEntry.pin,
        if (ask.subject.editable) MessageMenuEntry.edit,
        if (ask.onAlbumOptions)
          MessageMenuEntry.deleteItem
        else
          MessageMenuEntry.delete,
      ], reactions: true),
    };
  }
}

/// [MessageMenuPolicy.iOS].
final class MessageMenuPolicy$IOS extends MessageMenuPolicy {
  /// iOS.
  const MessageMenuPolicy$IOS() : super._();

  // The gestures are Android's, on purpose: a tap opens the menu, on the
  // bubble or beside it, so a long press stays free to select the message's
  // text. The entries are those of the platform's long-press menu.
  @override
  MessageMenuGestureOutcome _outcomeOf(MessageMenuGesture gesture, _Ask ask) =>
      const MessageMenuPolicy.android()._outcomeOf(gesture, ask);

  @override
  MessageMenuAnswer _answer(_Ask ask) {
    if (ask.inSelection) return MessageMenuAnswer.none;
    final onItem = switch (ask.query.point) {
      MessageMenuPoint.media || MessageMenuPoint.options => true,
      _ => false,
    };
    return switch (ask.subject.delivery) {
      MessageMenuDelivery.sending => MessageMenuAnswer([
        if (ask.hasCopyableText) MessageMenuEntry.copy,
        if (onItem)
          MessageMenuEntry.cancelSendingItem
        else
          MessageMenuEntry.cancelSending,
        MessageMenuEntry.select,
      ], reactions: false),
      // The badge opens its own menu; the bubble the message's.
      MessageMenuDelivery.failed
          when ask.query.point == MessageMenuPoint.statusBadge =>
        const MessageMenuAnswer([
          MessageMenuEntry.retry,
          MessageMenuEntry.deleteUnsent,
        ], reactions: false),
      MessageMenuDelivery.failed => MessageMenuAnswer([
        if (ask.hasCopyableText) MessageMenuEntry.copy,
        MessageMenuEntry.deleteUnsent,
        MessageMenuEntry.select,
      ], reactions: false),
      MessageMenuDelivery.sent => MessageMenuAnswer([
        if (ask.subject.content case MessageMenuContent$Sticker())
          ask.favouriteEntry,
        if (ask.subject.canSaveTone) MessageMenuEntry.saveTone,
        ...ask.mobileInline,
        if (ask.canWrite) MessageMenuEntry.reply,
        if (ask.hasCopyableText && ask.noTextSelection) MessageMenuEntry.copy,
        if (ask.subject.hasMedia) MessageMenuEntry.media,
        if (ask.subject.editable) MessageMenuEntry.edit,
        MessageMenuEntry.pin,
        ...switch (ask.subject.content) {
          MessageMenuContent$Sticker(:final pack) => [
            if (pack != null) MessageMenuEntry.viewPack,
          ],
          MessageMenuContent$Gif() => [MessageMenuEntry.saveGif],
          null => const <MessageMenuEntry>[],
        },
        // On an album's item: Delete takes that item, Forward too unless
        // it is a photo, which forwards the whole album.
        if (ask.onAlbumItem && !ask.query.pressedPhoto)
          MessageMenuEntry.forwardItem
        else
          MessageMenuEntry.forward,
        // An edit on its way: its cancel stands where Delete does.
        ask.deleteOrCancelEditing,
        MessageMenuEntry.select,
      ], reactions: true),
    };
  }
}

/// [MessageMenuPolicy.desktop].
final class MessageMenuPolicy$Desktop extends MessageMenuPolicy {
  /// A desktop app.
  const MessageMenuPolicy$Desktop() : super._();

  @override
  bool get _opensSelecting => true;

  // A secondary click opens the menu, on the bubble or beside it; a click
  // activates (a link, the media) and opens none, on the failed badge
  // neither. A touchscreen's long press is taken as a secondary click.
  @override
  MessageMenuGestureOutcome _outcomeOf(MessageMenuGesture gesture, _Ask ask) =>
      switch (gesture) {
        MessageMenuGesture.tap => MessageMenuGestureOutcome.none,
        MessageMenuGesture.longPress ||
        MessageMenuGesture.secondaryClick => MessageMenuGestureOutcome.menu,
      };

  @override
  MessageMenuAnswer _answer(_Ask ask) {
    final query = ask.query;
    final beside = query.point == MessageMenuPoint.beside;
    // The row reacts only under the pointer's bubble, and only once sent.
    final reactions = ask.sent && !beside;
    switch (query.selection) {
      case MessageMenuSelection.pressedSelected:
        // Beside the bubble too: the row's message is the pressed one.
        return MessageMenuAnswer([
          if (ask.canReplyByPointer) MessageMenuEntry.reply,
          MessageMenuEntry.copySelectedMessages,
          if (query.hit == MessageMenuInlineHit.link) MessageMenuEntry.copyLink,
          MessageMenuEntry.forwardSelected,
          MessageMenuEntry.deleteSelected,
          MessageMenuEntry.clearSelection,
        ], reactions: reactions);
      case MessageMenuSelection.pressedNotSelected:
        return MessageMenuAnswer([
          if (!beside && ask.canReplyByPointer) MessageMenuEntry.reply,
          if (!beside && query.hit == MessageMenuInlineHit.link)
            MessageMenuEntry.copyLink,
          ...ask.selectEntries,
        ], reactions: reactions);
      case MessageMenuSelection.none:
        break;
    }
    // Beside the bubble: Select alone (a message the server does not have
    // cannot be selected, and then no menu opens).
    if (beside) {
      return MessageMenuAnswer(ask.selectEntries, reactions: false);
    }
    final onItem = switch (query.point) {
      MessageMenuPoint.media || MessageMenuPoint.options => true,
      _ => false,
    };
    switch (ask.subject.delivery) {
      case MessageMenuDelivery.sending:
        return MessageMenuAnswer([
          if (onItem)
            MessageMenuEntry.cancelSendingItem
          else ...[
            if (ask.hasCopyableText) MessageMenuEntry.copy,
            // An upload is cancelled; a text message on its way is deleted.
            if (ask.subject.hasMedia)
              MessageMenuEntry.cancelSending
            else
              MessageMenuEntry.deleteUnsent,
          ],
        ], reactions: false);
      case MessageMenuDelivery.failed:
        return MessageMenuAnswer([
          if (!onItem && ask.hasCopyableText) MessageMenuEntry.copy,
          MessageMenuEntry.deleteUnsent,
        ], reactions: false);
      case MessageMenuDelivery.sent:
        break;
    }
    final head = [
      if (ask.canReplyByPointer) MessageMenuEntry.reply,
      // A press on the selected range copies it before the message's own
      // entries.
      if (!onItem &&
          query.textSelection == MessageMenuTextSelection.pressedOnRange)
        MessageMenuEntry.copySelectedText,
      if (ask.subject.editable) MessageMenuEntry.edit,
      MessageMenuEntry.pin,
    ];
    // On an album's item, Forward and Delete act on that item.
    final tail = [
      if (query.hit == MessageMenuInlineHit.link && !onItem)
        MessageMenuEntry.copyLink,
      if (ask.onAlbumItem)
        MessageMenuEntry.forwardItem
      else
        MessageMenuEntry.forward,
      ask.deleteOrCancelEditing,
      ...ask.selectEntries,
    ];
    // A press on the media: its rows, and no Copy.
    if (onItem) {
      return MessageMenuAnswer([
        ...head,
        if (ask.subject.canSaveTone) MessageMenuEntry.saveTone,
        MessageMenuEntry.media,
        ...tail,
      ], reactions: reactions);
    }
    return MessageMenuAnswer([
      ...head,
      if (ask.subject.canSaveTone) MessageMenuEntry.saveTone,
      ...switch (ask.subject.content) {
        MessageMenuContent$Sticker(:final pack) => [
          if (pack != null) MessageMenuEntry.viewPack,
          ask.favouriteEntry,
        ],
        MessageMenuContent$Gif() => [MessageMenuEntry.saveGif],
        null => const <MessageMenuEntry>[],
      },
      // Copy only with no text selection; on a link its address replaces
      // the text, and inline code keeps Copy.
      if (ask.noTextSelection) ...[
        if (ask.hasCopyableText && query.hit != MessageMenuInlineHit.link)
          MessageMenuEntry.copy,
        if (query.hit == MessageMenuInlineHit.code) MessageMenuEntry.copyCode,
      ],
      ...tail,
    ], reactions: reactions);
  }
}

/// [MessageMenuPolicy.web].
final class MessageMenuPolicy$Web extends MessageMenuPolicy {
  /// A browser.
  const MessageMenuPolicy$Web({required this.touch}) : super._();

  /// Whether a touch drives it (else a mouse).
  final bool touch;

  // What goes once it was opened is a line here before it is opened, too.
  @override
  bool selects(MessageMenuLife life) => life == MessageMenuLife.stays;

  @override
  MessageMenuGestureOutcome get _longPressUnselectable =>
      MessageMenuGestureOutcome.none;

  @override
  bool get _opensSelecting => !touch;

  @override
  bool _pinsGone(MessageMenuQuery query) => true;

  // Touch: a tap opens the menu (the failed badge is part of the bubble), a
  // long press selects. Mouse: a secondary click opens it, a click none.
  @override
  MessageMenuGestureOutcome _outcomeOf(MessageMenuGesture gesture, _Ask ask) =>
      switch (gesture) {
        MessageMenuGesture.tap when touch => MessageMenuGestureOutcome.menu,
        MessageMenuGesture.tap => MessageMenuGestureOutcome.none,
        MessageMenuGesture.longPress => MessageMenuGestureOutcome.selection,
        MessageMenuGesture.secondaryClick => MessageMenuGestureOutcome.menu,
      };

  @override
  MessageMenuAnswer _answer(_Ask ask) {
    final query = ask.query;
    if (touch) {
      // A tap on media or a link opens it; in a selection it toggles.
      if (ask.inSelection ||
          query.hit == MessageMenuInlineHit.link ||
          query.point == MessageMenuPoint.media ||
          query.point == MessageMenuPoint.options) {
        return MessageMenuAnswer.none;
      }
    }
    switch (query.selection) {
      case MessageMenuSelection.pressedSelected:
        return MessageMenuAnswer([
          MessageMenuEntry.copySelectedMessages,
          if (query.hit == MessageMenuInlineHit.link) MessageMenuEntry.copyLink,
          MessageMenuEntry.forwardSelected,
          MessageMenuEntry.clearSelection,
          MessageMenuEntry.deleteSelected,
        ], reactions: false);
      case MessageMenuSelection.pressedNotSelected:
        return MessageMenuAnswer([
          if (query.hit == MessageMenuInlineHit.link) MessageMenuEntry.copyLink,
          if (ask.sent) MessageMenuEntry.select,
        ], reactions: false);
      case MessageMenuSelection.none:
        break;
    }
    return switch (ask.subject.delivery) {
      // No Delete while it is on its way, no resend once it failed.
      MessageMenuDelivery.sending => MessageMenuAnswer([
        if (ask.hasCopyableText) MessageMenuEntry.copy,
      ], reactions: false),
      MessageMenuDelivery.failed => MessageMenuAnswer([
        if (ask.hasCopyableText) MessageMenuEntry.copy,
        MessageMenuEntry.deleteUnsent,
      ], reactions: false),
      MessageMenuDelivery.sent => MessageMenuAnswer([
        if (ask.canReplyByPointer) MessageMenuEntry.reply,
        ...switch (ask.subject.content) {
          MessageMenuContent$Sticker() => [ask.favouriteEntry],
          MessageMenuContent$Gif() => [MessageMenuEntry.saveGif],
          null => const <MessageMenuEntry>[],
        },
        if (ask.subject.editable) MessageMenuEntry.edit,
        if (ask.hasCopyableText && ask.noTextSelection) MessageMenuEntry.copy,
        if (query.textSelection == MessageMenuTextSelection.pressedOnRange)
          MessageMenuEntry.copySelectedText,
        if (query.hit == MessageMenuInlineHit.link) MessageMenuEntry.copyLink,
        if (query.hit == MessageMenuInlineHit.code) MessageMenuEntry.copyCode,
        MessageMenuEntry.pin,
        if (ask.subject.hasMedia) MessageMenuEntry.media,
        // On an album's item, Forward and Delete act on that item.
        if (ask.onAlbumItem)
          MessageMenuEntry.forwardItem
        else
          MessageMenuEntry.forward,
        MessageMenuEntry.select,
        ask.deleteOrCancelEditing,
      ], reactions: true),
    };
  }
}

// The answers' shared readings of a query.
final class _Ask {
  const _Ask(this.query);

  final MessageMenuQuery query;

  MessageMenuSubject get subject => query.subject;

  bool get sent => subject.delivery == MessageMenuDelivery.sent;

  bool get inSelection => query.selection != MessageMenuSelection.none;

  // Whether the press was on one item of an album: its media or its options.
  bool get onAlbumItem =>
      subject.album &&
      switch (query.point) {
        MessageMenuPoint.media || MessageMenuPoint.options => true,
        _ => false,
      };

  // Whether the press was on the options of one item of an album.
  bool get onAlbumOptions =>
      subject.album && query.point == MessageMenuPoint.options;

  bool get noTextSelection =>
      query.textSelection == MessageMenuTextSelection.none;

  bool get canWrite => switch (query.writeAccess) {
    WriteAccess$CanWrite() => true,
    _ => false,
  };

  // A reply goes into another chat where this one takes none, unless the
  // message may not leave it (desktop, web).
  bool get canReplyByPointer =>
      canWrite ||
      (subject.life == MessageMenuLife.stays &&
          !query.protection.contains(ProtectionFlags.forward));

  // Text of its own: a sticker or a GIF has none to copy. Protection is
  // applied to the answer as a whole.
  bool get hasCopyableText => subject.hasText && subject.content == null;

  // The destructive row of a sent message's menu: Delete (that item's, on
  // an album's item), or, with an edit on its way, Cancel editing in its
  // place (a message is not deleted under a pending edit).
  MessageMenuEntry get deleteOrCancelEditing =>
      switch ((subject.editPending, onAlbumItem)) {
        (true, _) => MessageMenuEntry.cancelEditing,
        (false, true) => MessageMenuEntry.deleteItem,
        (false, false) => MessageMenuEntry.delete,
      };

  MessageMenuEntry get favouriteEntry => switch (subject.content) {
    MessageMenuContent$Sticker(favourite: true) =>
      MessageMenuEntry.removeFavourite,
    _ => MessageMenuEntry.addFavourite,
  };

  // The phone's copy rows for an inline hit, first: a link or code under
  // the press is what the user most likely wants copied.
  List<MessageMenuEntry> get mobileInline => switch (query.hit) {
    MessageMenuInlineHit.link => const [MessageMenuEntry.copyLink],
    MessageMenuInlineHit.code => const [MessageMenuEntry.copyCode],
    MessageMenuInlineHit.none => const [],
  };

  // The host's entries on one message, last. A message the server does not
  // have offers no packs, and beside the bubble a pointer's menu is about the
  // selection alone.
  List<MessageMenuEntry> get hostEntries => [
    if (!inSelection) ...[
      if (query.hasLogs) MessageMenuEntry.logs,
      if (subject.hasEmojiPacks &&
          sent &&
          !(query.point == MessageMenuPoint.beside && query.selectsByPointer))
        MessageMenuEntry.emojiPacks,
    ],
  ];

  List<MessageMenuEntry> get selectEntries => [
    if (sent) MessageMenuEntry.select,
    if (sent &&
        query.canSelectUpTo &&
        query.selection == MessageMenuSelection.pressedNotSelected)
      MessageMenuEntry.selectUpTo,
  ];
}
