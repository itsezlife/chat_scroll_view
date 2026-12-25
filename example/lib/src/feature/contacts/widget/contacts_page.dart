import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinScope;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show ChatIdentityScope;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatKind, ChatSummary;
import 'package:flutter/widgets.dart';

/// The user's contacts, minimal: the people of the direct chats who are
/// contacts, each with a remove (after a question), and "Add contact", a
/// menu of the other direct chats' people. The change goes to the server
/// ([AccountCommands]) and shows when the account's log brings each chat's
/// summary back; one change per person at a time, and a refusal is a notice
/// on this page. The saved chat is the user's own, not listed.
class ContactsPage extends StatefulWidget {
  /// The contacts among [data]'s direct chats, changed through [commands].
  const ContactsPage({required this.data, required this.commands, super.key});

  /// The page's title.
  static const String title = 'Contacts';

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
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  // The people whose change is on its way: their rows take no other.
  final Set<CachedChatId> _pending = {};

  @override
  void initState() {
    super.initState();
    widget.data.addChatsListener(_onChats);
  }

  @override
  void dispose() {
    widget.data.removeChatsListener(_onChats);
    super.dispose();
  }

  void _onChats(List<ChatSummary> _) {
    if (mounted) setState(() {});
  }

  List<ChatSummary> _people(BuildContext context) => [
    for (final chat in widget.data.chats)
      if (chat.kind == ChatKind.direct &&
          !ChatIdentityScope.isSavedIn(context, chat.chat))
        chat,
  ];

  Future<void> _set(
    BuildContext context,
    ChatSummary chat, {
    required bool contact,
  }) async {
    if (!_pending.add(chat.chat)) return;
    final bulletins = BulletinScope.of(context);
    setState(() {});
    final outcome = await widget.commands.contact(chat, contact: contact);
    if (!mounted) return;
    setState(() => _pending.remove(chat.chat));
    bulletins.show(
      ChatBulletins.notice(switch ((outcome.isDone, contact)) {
        (false, _) => "Couldn't reach the server. Try again.",
        (true, true) => '${chat.title} added to contacts',
        (true, false) => '${chat.title} removed from contacts',
      }),
    );
  }

  Future<void> _remove(BuildContext context, ChatSummary chat) async {
    if (_pending.contains(chat.chat)) return;
    final confirmed = await AppNavigator.open(
      context,
      () => ChromeAlert.show(
        context,
        title: 'Remove contact',
        message: 'Remove ${chat.title} from your contacts?',
        confirm: 'Remove',
        cancel: ChromeStringsScope.chatListOf(context).actions.cancel,
      ),
    );
    if ((confirmed ?? false) && context.mounted) {
      await _set(context, chat, contact: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final people = _people(context);
    final contacts = [
      for (final chat in people)
        if (chat.contact) chat,
    ];
    final others = [
      for (final chat in people)
        if (!chat.contact && !_pending.contains(chat.chat)) chat,
    ];
    return SettingsPageFrame(
      title: ContactsPage.title,
      children: (context) => [
        SettingsSection(
          title: 'My contacts',
          footer: contacts.isEmpty
              ? 'No contacts yet: add the person of a direct chat.'
              : null,
          rows: [
            for (final chat in contacts)
              SettingsRow(
                title: chat.title,
                detail: chat.bot ? 'bot' : null,
                trailing: Semantics(
                  button: true,
                  label: 'Remove ${chat.title}',
                  child: GestureDetector(
                    key: ContactsPage.removeKey(chat.chat),
                    behavior: HitTestBehavior.opaque,
                    onTap: _pending.contains(chat.chat)
                        ? null
                        : () => unawaited(_remove(context, chat)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ChromeIcon(
                        ChromeIconId.delete,
                        color: _pending.contains(chat.chat)
                            ? palette.onSurfaceMuted
                            : palette.destructive,
                      ),
                    ),
                  ),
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
                        unawaited(_set(context, chat, contact: true)),
                  ),
              ],
              child: ChromeMenuTrigger(
                child: Builder(
                  builder: (context) => SettingsRow(
                    key: ContactsPage.addKey,
                    title: 'Add contact',
                    detail: others.isEmpty
                        ? 'Everyone you chat with is a contact'
                        : null,
                    onTap: others.isEmpty
                        ? null
                        : () => unawaited(ChromeMenuAnchor.of(context).open()),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
