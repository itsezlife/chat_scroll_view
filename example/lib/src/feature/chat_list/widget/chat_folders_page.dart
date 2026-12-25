import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinScope;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListCommandResult,
        ChatListCommandResult$Done,
        ChatListCommandResult$FilterChatLimit,
        ChatListCommandResult$FilterLimit,
        ChatListCommandResult$PinLimit,
        ChatListCommands,
        ChatListDataSource;
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatFilter, ChatFilterId, ChatFilterKinds, ChatFilters;
import 'package:flutter/material.dart'
    show
        InputBorder,
        InputDecoration,
        ReorderableDragStartListener,
        ReorderableListView,
        TextField;
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter/widgets.dart';

/// A folder the user can make in one tap: its words and its rule.
enum ChatFolderPreset {
  /// Direct chats with people and bots, not archived.
  personal('Personal'),

  /// Groups, not archived.
  groups('Groups'),

  /// Channels, not archived.
  channels('Channels'),

  /// Every unread chat, not archived.
  unread('Unread');

  const ChatFolderPreset(this.title);

  /// The folder's title.
  final String title;

  /// The folder of this preset under [id].
  ChatFilter filterOf(ChatFilterId id) => switch (this) {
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

/// The user's folders in the settings, minimal: the list in its order
/// (held by its handle to move), a new folder from a preset (Personal,
/// Groups, Channels, Unread), a rename, a delete after a question. Each
/// change goes through the chat list's commands, shown at once; a refusal
/// (too many folders) is a notice on this page.
class ChatFoldersPage extends StatefulWidget {
  /// The folders of [data], changed through [commands]; [contactsPage]
  /// opens the contacts, which the Personal folder reads.
  const ChatFoldersPage({
    required this.data,
    required this.commands,
    this.contactsPage,
    super.key,
  });

  /// The page's title.
  static const String title = 'Folders';

  /// Key of the "Create folder" row.
  static const ValueKey<String> createKey = ValueKey<String>('folders-create');

  /// Key of the contacts row.
  static const ValueKey<String> contactsKey = ValueKey<String>(
    'folders-contacts',
  );

  /// Key of folder [id]'s row.
  static ValueKey<String> rowKey(ChatFilterId id) =>
      ValueKey<String>('folders-row-${id.value}');

  /// Key of folder [id]'s menu button.
  static ValueKey<String> menuKey(ChatFilterId id) =>
      ValueKey<String>('folders-menu-${id.value}');

  /// The folders.
  final ChatListDataSource data;

  /// Where the changes go.
  final ChatListCommands commands;

  /// Makes the contacts page; no row when null.
  final Route<void> Function()? contactsPage;

  /// The page as a route that slides in.
  static Route<void> route({
    required ChatListDataSource data,
    required ChatListCommands commands,
    Route<void> Function()? contactsPage,
  }) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'folders'),
    builder: (context) => ChatFoldersPage(
      data: data,
      commands: commands,
      contactsPage: contactsPage,
    ),
  );

  @override
  State<ChatFoldersPage> createState() => _ChatFoldersPageState();
}

class _ChatFoldersPageState extends State<ChatFoldersPage> {
  @override
  void initState() {
    super.initState();
    widget.data.addFiltersListener(_onFilters);
  }

  @override
  void dispose() {
    widget.data.removeFiltersListener(_onFilters);
    super.dispose();
  }

  void _onFilters(ChatFilters _) {
    if (mounted) setState(() {});
  }

  // The notice of a refused change, on this page.
  void _notice(BuildContext context, ChatListCommandResult result) {
    final strings = ChromeStringsScope.chatListOf(context);
    final words = switch (result) {
      ChatListCommandResult$Done() => null,
      ChatListCommandResult$FilterLimit() => strings.folders.folderLimit,
      ChatListCommandResult$FilterChatLimit() => strings.folders.chatLimit,
      ChatListCommandResult$PinLimit() => strings.actions.pinLimitReached,
    };
    if (words != null) {
      BulletinScope.of(context).show(ChatBulletins.notice(words));
    }
  }

  void _create(BuildContext context, ChatFolderPreset preset) {
    final filters = widget.data.filters;
    _notice(
      context,
      widget.commands.saveFilter(preset.filterOf(filters.nextId)),
    );
  }

  Future<void> _delete(BuildContext context, ChatFilter filter) async {
    final strings = ChromeStringsScope.chatListOf(context);
    final confirmed = await AppNavigator.open(
      context,
      () => ChromeAlert.show(
        context,
        title: strings.folders.deleteTitle,
        message: strings.folders.deleteQuestion,
        confirm: strings.folders.delete,
        cancel: strings.actions.cancel,
      ),
    );
    if (confirmed ?? false) widget.commands.deleteFilter(filter.id);
  }

  void _rename(ChatFilter filter) => unawaited(
    AppNavigator.push(
      context,
      ChatFolderNamePage.route(filter: filter, commands: widget.commands),
    ),
  );

  void _reorder(int from, int to) {
    final ids = [...widget.data.filters.ids];
    final id = ids.removeAt(from);
    ids.insert(to > from ? to - 1 : to, id);
    widget.commands.reorderFilters(ids);
  }

  static String _detailOf(ChatFilter filter) {
    final kinds = [
      if (filter.kinds.contains(ChatFilterKinds.contacts)) 'contacts',
      if (filter.kinds.contains(ChatFilterKinds.nonContacts)) 'non-contacts',
      if (filter.kinds.contains(ChatFilterKinds.groups)) 'groups',
      if (filter.kinds.contains(ChatFilterKinds.channels)) 'channels',
      if (filter.kinds.contains(ChatFilterKinds.bots)) 'bots',
    ];
    final named = filter.namedCount;
    return [
      if (filter.kinds == ChatFilterKinds.all) 'All chats' else ?_join(kinds),
      if (filter.excludeRead) 'unread only',
      if (named > 0) '$named added',
    ].join(', ');
  }

  static String? _join(List<String> words) {
    if (words.isEmpty) return null;
    final first = words.first;
    return [
      '${first[0].toUpperCase()}${first.substring(1)}',
      ...words.skip(1),
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final filters = widget.data.filters;
    final palette = ChromeThemeScope.paletteOf(context);
    final strings = ChromeStringsScope.chatListOf(context);
    return SettingsPageFrame(
      title: ChatFoldersPage.title,
      children: (context) => [
        SettingsSection(
          title: 'My folders',
          footer:
              'Hold a folder by its handle to move it. The order is the '
              "tabs' order over the chat list.",
          rows: [
            if (filters.all.isNotEmpty)
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorder: _reorder,
                children: [
                  for (final (index, filter) in filters.all.indexed)
                    Builder(
                      key: ChatFoldersPage.rowKey(filter.id),
                      builder: (context) => SettingsRow(
                        title: filter.title,
                        detail: _detailOf(filter),
                        onTap: () => _rename(filter),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ChromeMenuAnchor(
                              look: const GlassMenuLook(),
                              entries: () => [
                                ChromeMenuEntry.action(
                                  id: 'rename',
                                  icon: const ChromeIcon(ChromeIconId.edit),
                                  label: 'Rename',
                                  onSelected: () => _rename(filter),
                                ),
                                ChromeMenuEntry.action(
                                  id: 'delete',
                                  icon: const ChromeIcon(ChromeIconId.delete),
                                  label: strings.folders.delete,
                                  destructive: true,
                                  onSelected: () =>
                                      unawaited(_delete(context, filter)),
                                ),
                              ],
                              child: ChromeMenuTrigger(
                                child: Builder(
                                  builder: (context) => GestureDetector(
                                    key: ChatFoldersPage.menuKey(filter.id),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => unawaited(
                                      ChromeMenuAnchor.of(context).open(),
                                    ),
                                    child: Semantics(
                                      button: true,
                                      label: 'More options',
                                      child: Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: ChromeIcon(
                                          ChromeIconId.more,
                                          color: palette.onSurfaceMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: ChromeIcon(
                                  ChromeIconId.reorder,
                                  color: palette.onSurfaceMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ChromeMenuAnchor(
              look: const GlassMenuLook(),
              entries: () => [
                for (final preset in ChatFolderPreset.values)
                  ChromeMenuEntry.action(
                    id: 'preset-${preset.name}',
                    icon: const ChromeIcon(ChromeIconId.folder),
                    label: preset.title,
                    onSelected: () => _create(context, preset),
                  ),
              ],
              child: ChromeMenuTrigger(
                child: Builder(
                  builder: (context) => SettingsRow(
                    key: ChatFoldersPage.createKey,
                    title: 'Create folder',
                    trailing: Text(
                      'From a preset',
                      style: ChromeTypography.of(
                        context,
                      ).copyWith(fontSize: 15, color: palette.accent),
                    ),
                    onTap: () => unawaited(ChromeMenuAnchor.of(context).open()),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.contactsPage case final contactsPage?)
          SettingsSection(
            title: 'People',
            footer:
                'Who is a contact decides which direct chats the folders '
                'of contacts and non-contacts show.',
            rows: [
              SettingsRow(
                key: ChatFoldersPage.contactsKey,
                title: 'Contacts',
                onTap: () =>
                    unawaited(AppNavigator.push(context, contactsPage())),
              ),
            ],
          ),
      ],
    );
  }
}

/// A folder's name, edited: a field of at most [ChatFilter.titleLimit]
/// characters and "Save", which renames it through the chat list's
/// commands and goes back. An empty name saves nothing.
class ChatFolderNamePage extends StatefulWidget {
  /// The name of [filter], saved through [commands].
  const ChatFolderNamePage({
    required this.filter,
    required this.commands,
    super.key,
  });

  /// Key of the name field.
  static const ValueKey<String> fieldKey = ValueKey<String>('folder-name');

  /// Key of the save button.
  static const ValueKey<String> saveKey = ValueKey<String>('folder-save');

  /// The folder.
  final ChatFilter filter;

  /// Where the rename goes.
  final ChatListCommands commands;

  /// The page as a route that slides in.
  static Route<void> route({
    required ChatFilter filter,
    required ChatListCommands commands,
  }) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'folder-name'),
    builder: (context) =>
        ChatFolderNamePage(filter: filter, commands: commands),
  );

  @override
  State<ChatFolderNamePage> createState() => _ChatFolderNamePageState();
}

class _ChatFolderNamePageState extends State<ChatFolderNamePage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.filter.title,
  )..addListener(_onName);
  bool _saved = false;

  void _onName() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _valid {
    final name = _name.text.trim();
    return name.isNotEmpty && name.runes.length <= ChatFilter.titleLimit;
  }

  // One save, then back.
  void _save() {
    if (_saved || !_valid) return;
    _saved = true;
    widget.commands.saveFilter(
      widget.filter.copyWith(title: _name.text.trim()),
    );
    unawaited(Navigator.of(context).maybePop());
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return SettingsPageFrame(
      title: 'Folder name',
      actions: [
        SettingsHeaderTextButton(
          key: ChatFolderNamePage.saveKey,
          label: 'Save',
          onPressed: _valid ? _save : null,
        ),
      ],
      children: (context) => [
        SettingsSection(
          title: 'Name',
          footer: 'Up to ${ChatFilter.titleLimit} characters.',
          rows: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SettingsMetrics.sideInset,
                vertical: 12,
              ),
              child: TextField(
                key: ChatFolderNamePage.fieldKey,
                controller: _name,
                autofocus: true,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(ChatFilter.titleLimit),
                ],
                // A field wants a baseline the chrome's root style leaves
                // out.
                style: base.copyWith(
                  fontSize: SettingsMetrics.textSize,
                  color: palette.onSurface,
                  textBaseline: TextBaseline.alphabetic,
                ),
                cursorColor: palette.accent,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                ),
                onSubmitted: (_) => _save(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
