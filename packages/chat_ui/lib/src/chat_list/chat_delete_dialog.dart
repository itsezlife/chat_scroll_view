import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatDeletion, ChatKind, ChatSummary;
import 'package:flutter/widgets.dart';

/// Which question a delete of chats asks: by the kind of chat, one or
/// several.
enum ChatDeleteForm {
  /// A direct chat with another user: delete, with "also delete for them".
  direct,

  /// The user's own saved chat: delete its history.
  saved,

  /// A group: delete and leave.
  group,

  /// A channel: leave.
  channel,

  /// Several chats: delete them, with "for both sides where possible".
  several,
}

/// What a delete of [chats] asks and does, per kind of chat:
///
/// | Form | Title | Question | Check row | Button | Unticked | Ticked |
/// | --- | --- | --- | --- | --- | --- | --- |
/// | direct | Delete Chat | delete the chat with **name**? | Also delete for name | Delete Chat | forMe | forEveryone |
/// | saved | Delete Chat | delete **Saved Messages**? | — | Delete Chat | forMe | — |
/// | group | Leave Group | delete and leave the group **title**? | — | Delete Chat | leave | — |
/// | channel | Leave Channel | leave **title**? | — | Leave channel | leave | — |
/// | several | Delete N chats | delete selected chats? | Delete for both sides where possible (when a direct chat is among them) | Delete | each as its form unticked | direct ones forEveryone |
@immutable
final class ChatDeletePrompt {
  const ChatDeletePrompt._(this.chats, this.form, this._isSaved);

  /// The question for deleting [chats] (at least one); [isSaved] names the
  /// user's own saved chat.
  factory ChatDeletePrompt.of(
    List<ChatSummary> chats, {
    bool Function(ChatSummary chat)? isSaved,
  }) {
    if (chats.isEmpty) throw ArgumentError.value(chats, 'chats', 'is empty');
    final saved = isSaved ?? _never;
    return ChatDeletePrompt._(chats, switch (chats) {
      [_, _, ...] => ChatDeleteForm.several,
      [final chat] when saved(chat) => ChatDeleteForm.saved,
      [ChatSummary(kind: ChatKind.direct)] => ChatDeleteForm.direct,
      [ChatSummary(kind: ChatKind.group)] => ChatDeleteForm.group,
      [ChatSummary(kind: ChatKind.channel)] => ChatDeleteForm.channel,
      _ => ChatDeleteForm.several,
    }, saved);
  }

  static bool _never(ChatSummary chat) => false;

  /// The chats.
  final List<ChatSummary> chats;

  /// The question's form.
  final ChatDeleteForm form;

  final bool Function(ChatSummary chat) _isSaved;

  /// Whether the question has the check row.
  bool get hasCheckbox => switch (form) {
    ChatDeleteForm.direct => true,
    ChatDeleteForm.several => chats.any(
      (chat) => chat.kind == ChatKind.direct && !_isSaved(chat),
    ),
    _ => false,
  };

  /// How [chat] goes, the check row [ticked] or not.
  ChatDeletion deletionOf(ChatSummary chat, {required bool ticked}) =>
      switch (chat) {
        ChatSummary(kind: ChatKind.group || ChatKind.channel) =>
          ChatDeletion.leave,
        _ when _isSaved(chat) => ChatDeletion.forMe,
        _ => ticked ? ChatDeletion.forEveryone : ChatDeletion.forMe,
      };
}

/// The delete's question on the chrome's alert ([ChromeAlert]), in the
/// words of [ChatDeletePrompt]: the chat's avatar and the title, the
/// question (the chat's name bold), the check row where the form has one,
/// and Cancel beside the destructive confirming action.
abstract final class ChatDeleteDialog {
  /// Asks [prompt]; answers how each chat goes, or null when the user
  /// cancelled or dismissed it.
  static Future<Map<ChatSummary, ChatDeletion>?> show(
    BuildContext context,
    ChatDeletePrompt prompt,
  ) async {
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final first = prompt.chats.first;
    final name = first.title;
    final (title, question, check, confirm) = switch (prompt.form) {
      ChatDeleteForm.direct => (
        strings.deleteChatTitle,
        strings.deleteChatQuestion(name),
        strings.alsoDeleteFor(name),
        strings.deleteChatButton,
      ),
      ChatDeleteForm.saved => (
        strings.deleteChatTitle,
        strings.deleteSavedQuestion,
        null,
        strings.deleteChatButton,
      ),
      ChatDeleteForm.group => (
        strings.leaveGroupTitle,
        strings.deleteAndLeaveGroupQuestion(name),
        null,
        strings.deleteChatButton,
      ),
      ChatDeleteForm.channel => (
        strings.leaveChannelTitle,
        strings.leaveChannelQuestion(name),
        null,
        strings.leaveChannelButton,
      ),
      ChatDeleteForm.several => (
        strings.deleteChatsTitle(prompt.chats.length),
        strings.deleteChatsQuestion,
        strings.deleteForBothSides,
        strings.delete,
      ),
    };
    final leading = prompt.form == ChatDeleteForm.several
        ? null
        : ChatAvatar(
            chat: first.chat.value,
            title: name,
            size: ChromeAlert.leadingSize,
            textSize: 13,
            // The prompt's form came from the host's saved check: the
            // saved chat's bookmark, as in its row.
            saved: prompt.form == ChatDeleteForm.saved,
            savedIconSize: ChatAvatar.alertSavedIconSize,
            avatarVersion: first.avatarVersion,
          );
    final messageSpan = TextSpan(children: boldMarked(question));
    final bool confirmed;
    var ticked = false;
    if (check case final label? when prompt.hasCheckbox) {
      final answer = await ChromeAlert.showChecked(
        context,
        title: title,
        messageSpan: messageSpan,
        leading: leading,
        checkLabel: label,
        confirm: confirm,
        cancel: strings.cancel,
      );
      confirmed = answer?.confirmed ?? false;
      ticked = answer?.checked ?? false;
    } else {
      confirmed =
          await ChromeAlert.show(
            context,
            title: title,
            messageSpan: messageSpan,
            leading: leading,
            confirm: confirm,
            cancel: strings.cancel,
          ) ??
          false;
    }
    if (!confirmed) return null;
    return {
      for (final chat in prompt.chats)
        chat: prompt.deletionOf(chat, ticked: ticked),
    };
  }

  /// [text]'s spans: what sits between a pair of `**` is bold.
  static List<TextSpan> boldMarked(String text) => [
    for (final (index, part) in text.split('**').indexed)
      if (part.isNotEmpty)
        TextSpan(
          text: part,
          style: index.isOdd
              ? const TextStyle(fontWeight: FontWeight.w600)
              : null,
        ),
  ];
}
