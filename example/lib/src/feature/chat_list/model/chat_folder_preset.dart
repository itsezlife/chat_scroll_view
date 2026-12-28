import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:content_model/content_model.dart'
    show ChatFilter, ChatFilterId, ChatFilterKinds;

/// A folder the user can make in one tap: its words and its rule.
enum ChatFolderPreset {
  /// Direct chats with people and bots, not archived.
  personal,

  /// Groups, not archived.
  groups,

  /// Channels, not archived.
  channels,

  /// Every unread chat, not archived.
  unread;

  /// The folder's title in [l10n]'s language.
  String title(AppLocalizations l10n) => l10n.folderPreset(name);

  /// The folder of this preset under [id], called [title].
  ChatFilter filterOf(ChatFilterId id, {required String title}) =>
      switch (this) {
        personal => ChatFilter(
          id: id,
          title: title,
          kinds:
              ChatFilterKinds.contacts |
              ChatFilterKinds.nonContacts |
              ChatFilterKinds.bots,
          excludeArchived: true,
        ),
        groups => ChatFilter(
          id: id,
          title: title,
          kinds: ChatFilterKinds.groups,
          excludeArchived: true,
        ),
        channels => ChatFilter(
          id: id,
          title: title,
          kinds: ChatFilterKinds.channels,
          excludeArchived: true,
        ),
        unread => ChatFilter(
          id: id,
          title: title,
          kinds: ChatFilterKinds.all,
          excludeRead: true,
          excludeArchived: true,
        ),
      };
}
