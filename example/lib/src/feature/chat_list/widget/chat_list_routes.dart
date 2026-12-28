import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_folders_page.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/widget/contacts_page.dart';
import 'package:content_model/content_model.dart' show ChatFilterId;
import 'package:flutter/widgets.dart' show Route;

/// The pages over a chat list's own chats and commands, for the list and
/// for the settings it opens.
abstract final class ChatListRoutes {
  /// The folders' page of [session]'s account.
  static Route<void> folders(ChatListSession session) => ChatFoldersPage.route(
    data: session.data,
    commands: session.commands,
    writes: session.filterWrites,
    contactsPage: () => contacts(session),
  );

  /// The contacts' page of [session]'s account.
  static Route<void> contacts(ChatListSession session) => ContactsPage.route(
    data: session.data,
    commands: session.dependencies.accountCommands,
  );

  /// The page editing the folder [id]; the folders' page for null ("All
  /// chats") or a folder that has gone.
  static Route<void> folder(ChatListSession session, ChatFilterId? id) =>
      switch (id) {
        final id? => switch (session.data.filters.byId(id)) {
          final filter? => ChatFolderNamePage.route(
            filter: filter,
            commands: session.commands,
          ),
          null => folders(session),
        },
        null => folders(session),
      };
}
