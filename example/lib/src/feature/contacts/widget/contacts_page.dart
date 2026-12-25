import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/widget/command_notice.dart';
import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/controller/contacts_controller.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show ChatIdentityScope;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;
import 'package:control/control.dart';
import 'package:flutter/widgets.dart';

/// The user's contacts, minimal: the people of the direct chats who are
/// contacts, each with a remove (after a question), and "Add contact", a
/// menu of the other direct chats' people. [ContactsController] makes the
/// changes; how each one ended is a notice on this page. The saved chat is
/// the user's own, not listed.
class ContactsPage extends StatelessWidget {
  /// The contacts among [data]'s direct chats, changed through [commands].
  const ContactsPage({required this.data, required this.commands, super.key});

  /// Key of the "Add contact" row.
  static const ValueKey<String> addKey = ValueKey<String>('contacts-add');

  /// Key of the remove button of [chat]'s person.
  static ValueKey<String> removeKey(CachedChatId chat) =>
      ValueKey<String>('contacts-remove-${chat.value}');

  /// The chats, their contact flags among them.
  final ChatListDataSource data;

  /// Where a change goes.
  final AccountCommands commands;

  /// The page as a route that slides in.
  static Route<void> route({
    required ChatListDataSource data,
    required AccountCommands commands,
  }) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'contacts'),
    builder: (context) => ContactsPage(data: data, commands: commands),
  );

  @override
  Widget build(BuildContext context) {
    final identity = context.getInheritedWidgetOfExactType<ChatIdentityScope>();
    return ControllerScope(
      () => ContactsController(
        data: data,
        commands: commands,
        isSaved: identity?.isSaved ?? (_) => false,
      ),
      child: SettingsPageFrame(
        title: context.l10n.pageContacts,
        children: (context) => const [_ContactsSection()],
      ),
    );
  }
}

/// The contacts and "Add contact", over the page's [ContactsController].
class _ContactsSection extends StatelessWidget {
  const _ContactsSection();

  Future<void> _change(
    BuildContext context,
    ChatSummary chat, {
    required bool contact,
  }) async {
    final l10n = context.l10n;
    final outcome = await context.controllerOf<ContactsController>().change(
      chat,
      contact: contact,
    );
    if (!context.mounted) return;
    CommandNotice.show(
      context,
      outcome,
      (outcome) => switch ((outcome.isDone, contact)) {
        (false, _) => l10n.contactsUnreachable,
        (true, true) => l10n.contactsAdded(chat.title),
        (true, false) => l10n.contactsRemoved(chat.title),
      },
    );
  }

  Future<void> _remove(BuildContext context, ChatSummary chat) async {
    final l10n = context.l10n;
    final confirmed = await AppNavigator.open(
      context,
      () => ChromeAlert.show(
        context,
        title: l10n.contactsRemoveTitle,
        message: l10n.contactsRemoveQuestion(chat.title),
        confirm: l10n.actionRemove,
        cancel: ChromeStringsScope.chatListOf(context).actions.cancel,
      ),
    );
    if ((confirmed ?? false) && context.mounted) {
      await _change(context, chat, contact: false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenValueBuilder(
    listenable: context.controllerOf<ContactsController>().select(
      (state) => state.data,
    ),
    builder: (context, data) {
      final l10n = context.l10n;
      final palette = ChromeThemeScope.paletteOf(context);
      final contacts = data.contacts;
      final others = data.others;
      return SettingsSection(
        title: l10n.contactsSection,
        footer: contacts.isEmpty ? l10n.contactsEmpty : null,
        rows: [
          for (final chat in contacts)
            SettingsRow(
              title: chat.title,
              detail: chat.bot ? l10n.contactsBot : null,
              trailing: SettingsRowButton(
                key: ContactsPage.removeKey(chat.chat),
                icon: ChromeIconId.delete,
                label: l10n.contactsRemoveLabel(chat.title),
                color: palette.destructive,
                onTap: data.changing.contains(chat.chat)
                    ? null
                    : () => unawaited(_remove(context, chat)),
              ),
            ),
          ChromeMenuAnchor(
            look: const GlassMenuLook(),
            entries: () => [
              for (final chat in others)
                ChromeMenuEntry.action(
                  id: 'add-${chat.chat.value}',
                  label: chat.title,
                  onSelected: () =>
                      unawaited(_change(context, chat, contact: true)),
                ),
            ],
            child: ChromeMenuTrigger(
              child: Builder(
                builder: (context) => SettingsRow(
                  key: ContactsPage.addKey,
                  title: l10n.contactsAdd,
                  detail: others.isEmpty ? l10n.contactsAllAdded : null,
                  onTap: others.isEmpty
                      ? null
                      : () => unawaited(ChromeMenuAnchor.of(context).open()),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
