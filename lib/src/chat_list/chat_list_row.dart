import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The mark a row shows for the user's own top message.
enum ChatDeliveryMark {
  /// No mark: the top message is someone else's, there is none, or a draft
  /// stands in its place.
  none,

  /// A clock: the message is still on its way.
  sending,

  /// One check: the server has it, the others have not read it.
  sent,

  /// Two checks: the others read it.
  read,

  /// The failed mark, in the badges' place.
  failed,
}

/// Who wrote the text a row previews, as its prefix shows them.
@immutable
sealed class ChatRowSender {
  const ChatRowSender();

  /// No prefix: a direct chat, a channel, or nothing to preview.
  const factory ChatRowSender.none() = ChatRowSender$None;

  /// The user ("You:").
  const factory ChatRowSender.you() = ChatRowSender$You;

  /// Another member, by [name] ("Name:").
  const factory ChatRowSender.named(String name) = ChatRowSender$Named;
}

/// No prefix.
final class ChatRowSender$None extends ChatRowSender {
  /// No prefix.
  const ChatRowSender$None();

  @override
  bool operator ==(Object other) => other is ChatRowSender$None;

  @override
  int get hashCode => 0;
}

/// The user.
final class ChatRowSender$You extends ChatRowSender {
  /// The user.
  const ChatRowSender$You();

  @override
  bool operator ==(Object other) => other is ChatRowSender$You;

  @override
  int get hashCode => 1;
}

/// Another member.
final class ChatRowSender$Named extends ChatRowSender {
  /// The member called [name].
  const ChatRowSender$Named(this.name);

  /// The member's name, as the top message carries it.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ChatRowSender$Named && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

/// What one chat list row shows of a [ChatSummary], decided once and
/// without a widget: the preview (a draft or the top message, with its
/// sender), the date, the delivery mark and the badges. A skin puts it in
/// words and draws it; the rules are here so that every skin keeps them.
///
/// | Part | Rule |
/// | --- | --- |
/// | Draft | shown in the top message's place, unless its text is empty, or an unread top message came after it |
/// | Sender prefix | in a group only: "You" for the user's message, else the sender's name; none in a direct chat (Saved Messages among them) or a channel, none for a service line, none for a message without a sender |
/// | Date | the draft's when it shows, else the top message's |
/// | Delivery | the user's top message with no draft shown: read when the others read up to it (always in a channel), else sent; a host's mark ([of]'s `delivery`) wins |
/// | Unread badge | the count; a dot when the user marked the chat unread and nothing is unread; grey when muted |
/// | Mention badge | "@" while an unread message mentions the user |
/// | Reaction badge | a heart while someone reacted to the user's messages since the chat was last read; none for a chat with no message (the user's own saved chat is the skin's to leave out: the row does not know it) |
/// | Failed | replaces the badges |
@immutable
final class ChatListRow {
  const ChatListRow._({
    required this.summary,
    required this.draft,
    required this.preview,
    required this.sender,
    required this.date,
    required this.delivery,
  });

  /// The row of [summary]. [delivery] is the host's mark for the top
  /// message (a send still on its way, one that failed), null to read it
  /// from the summary; [drafts] false hides drafts (a picker, a search).
  factory ChatListRow.of(
    ChatSummary summary, {
    ChatDeliveryMark? delivery,
    bool drafts = true,
  }) {
    final top = summary.topMessage;
    final draft = switch (summary.draft) {
      final draft? when drafts && _draftShows(summary, draft, top) => draft,
      _ => null,
    };
    if (draft != null) {
      return ChatListRow._(
        summary: summary,
        draft: true,
        preview: MessagePreview(text: MessagePreview.oneLine(draft.text)),
        sender: const ChatRowSender.none(),
        date: draft.date,
        delivery: ChatDeliveryMark.none,
      );
    }
    if (top == null) {
      return ChatListRow._(
        summary: summary,
        draft: false,
        preview: const MessagePreview(),
        sender: const ChatRowSender.none(),
        date: null,
        delivery: ChatDeliveryMark.none,
      );
    }
    final sender = switch ((summary.kind, top.outgoing, top)) {
      (
        _,
        _,
        ChatTopMessage(
          preview: MessagePreview(kind: MessagePreviewKind.service),
        ),
      ) =>
        const ChatRowSender.none(),
      (ChatKind.group, true, _) => const ChatRowSender.you(),
      (ChatKind.group, false, ChatTopMessage(:final sender))
          when sender.trim().isNotEmpty =>
        ChatRowSender.named(sender.trim()),
      _ => const ChatRowSender.none(),
    };
    final read =
        summary.kind == ChatKind.channel || summary.readOutboxMaxId >= top.id;
    return ChatListRow._(
      summary: summary,
      draft: false,
      preview: top.preview,
      sender: sender,
      date: top.date,
      delivery: switch ((top.outgoing, delivery)) {
        (false, _) => ChatDeliveryMark.none,
        (true, final mark?) => mark,
        (true, null) when read => ChatDeliveryMark.read,
        (true, null) => ChatDeliveryMark.sent,
      },
    );
  }

  // A draft yields to an unread message that came after it: the user would
  // otherwise not see that something new arrived.
  static bool _draftShows(
    ChatSummary summary,
    ChatDraft draft,
    ChatTopMessage? top,
  ) {
    if (draft.text.plain.trim().isEmpty) return false;
    return switch (top) {
      final top? when top.date.isAfter(draft.date) => summary.unreadCount == 0,
      _ => true,
    };
  }

  /// The chat.
  final ChatSummary summary;

  /// Whether the preview is the user's draft ("Draft: …").
  final bool draft;

  /// What the row previews: the draft's words, or the top message; empty
  /// words when the chat has nothing.
  final MessagePreview preview;

  /// Who wrote the previewed text.
  final ChatRowSender sender;

  /// The row's date, or null with nothing to date it.
  final DateTime? date;

  /// The mark of the user's top message.
  final ChatDeliveryMark delivery;

  /// Whether the failed mark stands in the badges' place.
  bool get failed => delivery == ChatDeliveryMark.failed;

  /// The unread count the badge shows; 0 for none.
  int get unreadCount => failed ? 0 : summary.unreadCount;

  /// Whether a dot badge shows: marked unread with nothing unread.
  bool get markedUnread =>
      !failed && summary.unreadCount == 0 && summary.markedUnread;

  /// Whether the unread badge shows, a count or a dot.
  bool get counted => unreadCount > 0 || markedUnread;

  /// Whether the "@" badge shows.
  bool get mentioned => !failed && summary.unreadMentions > 0;

  /// Whether the reaction badge shows: unread reactions, a message to react
  /// to, and no failed mark in the badges' place.
  bool get reacted =>
      !failed && summary.topMessage != null && summary.unreadReactions > 0;

  /// Whether the chat is muted: its badges are grey.
  bool get muted => summary.muted;

  /// Whether the chat is pinned.
  bool get pinned => summary.pinnedRank != null;

  @override
  bool operator ==(Object other) =>
      other is ChatListRow &&
      other.summary == summary &&
      other.draft == draft &&
      other.preview == preview &&
      other.sender == sender &&
      other.date?.microsecondsSinceEpoch == date?.microsecondsSinceEpoch &&
      other.delivery == delivery;

  @override
  int get hashCode => Object.hash(
    summary,
    draft,
    preview,
    sender,
    date?.microsecondsSinceEpoch,
    delivery,
  );

  // The preview is user content: it stays out of logs.
  @override
  String toString() => 'ChatListRow(${summary.chat}, $delivery)';
}
