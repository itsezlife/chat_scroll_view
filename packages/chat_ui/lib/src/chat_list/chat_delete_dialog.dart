import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatDeletion, ChatKind, ChatSummary;
import 'package:flutter/material.dart';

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
/// | Form | Title | Question | Checkbox | Button | Unticked | Ticked |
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

  /// Whether the question has the checkbox.
  bool get hasCheckbox => switch (form) {
    ChatDeleteForm.direct => true,
    ChatDeleteForm.several => chats.any(
      (chat) => chat.kind == ChatKind.direct && !_isSaved(chat),
    ),
    _ => false,
  };

  /// How [chat] goes, the checkbox [ticked] or not.
  ChatDeletion deletionOf(ChatSummary chat, {required bool ticked}) =>
      switch (chat) {
        ChatSummary(kind: ChatKind.group || ChatKind.channel) =>
          ChatDeletion.leave,
        _ when _isSaved(chat) => ChatDeletion.forMe,
        _ => ticked ? ChatDeletion.forEveryone : ChatDeletion.forMe,
      };
}

/// The delete's question as a dialog, in the words and the order of
/// [ChatDeletePrompt]: an avatar and the title, the question (the chat's
/// name bold), the checkbox where the form has one, and Cancel beside the
/// red confirming button.
///
/// [show] answers how each chat goes, or null when the user cancelled.
class ChatDeleteDialog extends StatefulWidget {
  /// The question of [prompt].
  const ChatDeleteDialog({required this.prompt, super.key});

  /// Key of the confirming button.
  static const ValueKey<String> confirmKey = ValueKey('chat-delete-confirm');

  /// Key of the checkbox.
  static const ValueKey<String> checkboxKey = ValueKey('chat-delete-checkbox');

  /// What is asked.
  final ChatDeletePrompt prompt;

  /// Asks [prompt]; answers each chat's deletion, or null for a cancel.
  static Future<Map<ChatSummary, ChatDeletion>?> show(
    BuildContext context,
    ChatDeletePrompt prompt,
  ) {
    // A route over a focused field closes the keyboard first and never
    // gives it back.
    FocusManager.instance.primaryFocus?.unfocus();
    return showDialog<Map<ChatSummary, ChatDeletion>>(
      context: context,
      builder: (context) =>
          ChromeTextRoot(child: ChatDeleteDialog(prompt: prompt)),
    );
  }

  @override
  State<ChatDeleteDialog> createState() => _ChatDeleteDialogState();
}

class _ChatDeleteDialogState extends State<ChatDeleteDialog> {
  bool _ticked = false;
  bool _answered = false;

  void _answer(BuildContext context, {required bool confirmed}) {
    // A burst of taps answers once.
    if (_answered) return;
    _answered = true;
    final prompt = widget.prompt;
    Navigator.of(context).pop(
      confirmed
          ? {
              for (final chat in prompt.chats)
                chat: prompt.deletionOf(chat, ticked: _ticked),
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final prompt = widget.prompt;
    final first = prompt.chats.first;
    final name = first.title;
    final (title, question, checkbox, button) = switch (prompt.form) {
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
    final textStyle = base.copyWith(fontSize: 16, color: palette.onSurface);
    return Dialog(
      backgroundColor: palette.surfaceRaised,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  if (prompt.form != ChatDeleteForm.several) ...[
                    ChatAvatar(
                      chat: first.chat.value,
                      title: name,
                      size: 30,
                      textSize: 13,
                    ),
                    const SizedBox(width: 13),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: base.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Text.rich(
                TextSpan(children: _boldMarked(question)),
                style: textStyle,
              ),
            ),
            if (checkbox != null && prompt.hasCheckbox)
              InkWell(
                key: ChatDeleteDialog.checkboxKey,
                onTap: () => setState(() => _ticked = !_ticked),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _ticked,
                        activeColor: palette.accent,
                        onChanged: (value) =>
                            setState(() => _ticked = value ?? false),
                      ),
                      Expanded(child: Text(checkbox, style: textStyle)),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _answer(context, confirmed: false),
                    child: Text(
                      strings.cancel,
                      style: base.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                  ),
                  TextButton(
                    key: ChatDeleteDialog.confirmKey,
                    onPressed: () => _answer(context, confirmed: true),
                    child: Text(
                      button,
                      style: base.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.destructive,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // The question's spans: what sits between a pair of `**` is bold.
  static List<TextSpan> _boldMarked(String text) => [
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
