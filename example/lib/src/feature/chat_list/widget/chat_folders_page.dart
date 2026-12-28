import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListCommandResult,
        ChatListCommandResult$Done,
        ChatListCommandResult$FilterChatLimit,
        ChatListCommandResult$FilterLimit,
        ChatListCommandResult$PinLimit,
        ChatListCommands,
        ChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/widget/command_notice.dart';
import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_folders_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_folders_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_folder_preset.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatFilter, ChatFilterId, ChatFilterKinds;
import 'package:control/control.dart';
import 'package:flutter/material.dart'
    show
        InputBorder,
        InputDecoration,
        ReorderableDragStartListener,
        ReorderableListView,
        TextField;
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter/widgets.dart';

/// The user's folders in the settings, minimal: the list in its order
/// (held by its handle to move), a new folder from a preset (Personal,
/// Groups, Channels, Unread), a rename, a delete after a question.
/// [ChatFoldersController] makes the changes, shown at once; a refusal (too
/// many folders) is a notice on this page, and so is a change the server
/// did not take, which goes back.
class ChatFoldersPage extends StatelessWidget {
  /// The folders of [data], changed through [commands], whose [writes]
  /// answer for the server; [contactsPage] opens the contacts, which the Personal folder reads.
  const ChatFoldersPage({
    required this.data,
    required this.commands,
    required this.writes,
    this.contactsPage,
    super.key,
  });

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

  /// The writes [commands] sends, for those the server does not take.
  final ChatListFilterWrites writes;

  /// Makes the contacts page; no row when null.
  final Route<void> Function()? contactsPage;

  /// The page as a route that slides in.
  static Route<void> route({
    required ChatListDataSource data,
    required ChatListCommands commands,
    required ChatListFilterWrites writes,
    Route<void> Function()? contactsPage,
  }) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'folders'),
    builder: (context) => ChatFoldersPage(
      data: data,
      commands: commands,
      writes: writes,
      contactsPage: contactsPage,
    ),
  );

  // A change the server did not take: the folders are back, and this page
  // says why.
  static void _onState(
    BuildContext context,
    ChatFoldersController controller,
    ChatFoldersState previous,
    ChatFoldersState current,
  ) {
    if (current case ChatFoldersState$Failed(
      error: final AccountCommandOutcome outcome,
    )) {
      CommandNotice.show(
        context,
        outcome,
        (_) => context.l10n.foldersNotChanged,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ControllerScope(
      () =>
          ChatFoldersController(data: data, commands: commands, writes: writes),
      child: SettingsPageFrame(
        title: l10n.pageFolders,
        children: (context) => [
          StateConsumer<ChatFoldersController, ChatFoldersState>(
            listener: _onState,
            child: _FoldersSection(commands: commands),
          ),
          if (contactsPage case final contactsPage?)
            SettingsSection(
              title: l10n.foldersPeopleSection,
              footer: l10n.foldersPeopleHint,
              rows: [
                SettingsRow(
                  key: ChatFoldersPage.contactsKey,
                  title: l10n.pageContacts,
                  onTap: () =>
                      unawaited(AppNavigator.push(context, contactsPage())),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The folders and "Create folder", over the page's
/// [ChatFoldersController].
class _FoldersSection extends StatelessWidget {
  const _FoldersSection({required this.commands});

  /// Where the name page writes a rename.
  final ChatListCommands commands;

  // Runs one of the controller's commands; a refusal is a notice on this
  // page.
  Future<void> _run(
    BuildContext context,
    Future<ChatListCommandResult?> Function(ChatFoldersController folders)
    command,
  ) async {
    final strings = ChromeStringsScope.chatListOf(context);
    final result = await command(context.controllerOf<ChatFoldersController>());
    if (!context.mounted) return;
    CommandNotice.show(
      context,
      result,
      (result) => switch (result) {
        ChatListCommandResult$Done() => null,
        ChatListCommandResult$FilterLimit() => strings.folders.folderLimit,
        ChatListCommandResult$FilterChatLimit() => strings.folders.chatLimit,
        ChatListCommandResult$PinLimit() => strings.actions.pinLimitReached,
      },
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
    if ((confirmed ?? false) && context.mounted) {
      await _run(context, (folders) => folders.delete(filter.id));
    }
  }

  void _rename(BuildContext context, ChatFilter filter) => unawaited(
    AppNavigator.push(
      context,
      ChatFolderNamePage.route(filter: filter, commands: commands),
    ),
  );

  static String _detailOf(ChatFilter filter, AppLocalizations l10n) {
    final kinds = [
      if (filter.kinds.contains(ChatFilterKinds.contacts))
        l10n.folderKind('contacts'),
      if (filter.kinds.contains(ChatFilterKinds.nonContacts))
        l10n.folderKind('nonContacts'),
      if (filter.kinds.contains(ChatFilterKinds.groups))
        l10n.folderKind('groups'),
      if (filter.kinds.contains(ChatFilterKinds.channels))
        l10n.folderKind('channels'),
      if (filter.kinds.contains(ChatFilterKinds.bots)) l10n.folderKind('bots'),
    ];
    final named = filter.namedCount;
    return [
      if (filter.kinds == ChatFilterKinds.all)
        l10n.folderAllChats
      else
        ?_join(kinds),
      if (filter.excludeRead) l10n.folderUnreadOnly,
      if (named > 0) l10n.folderChatsAdded(named),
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
  Widget build(BuildContext context) => ListenValueBuilder(
    listenable: context.controllerOf<ChatFoldersController>().select(
      (state) => state.data.filters,
    ),
    builder: (context, filters) {
      final l10n = context.l10n;
      final palette = ChromeThemeScope.paletteOf(context);
      return SettingsSection(
        title: l10n.foldersSection,
        footer: l10n.foldersHint,
        rows: [
          if (filters.all.isNotEmpty)
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorder: (from, to) => unawaited(
                _run(context, (folders) => folders.reorder(from, to)),
              ),
              children: [
                for (final (index, filter) in filters.all.indexed)
                  SettingsRow(
                    key: ChatFoldersPage.rowKey(filter.id),
                    title: filter.title,
                    detail: _detailOf(filter, l10n),
                    onTap: () => _rename(context, filter),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _menu(context, filter),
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
              ],
            ),
          ChromeMenuAnchor(
            look: const GlassMenuLook(),
            entries: () => [
              for (final preset in ChatFolderPreset.values)
                ChromeMenuEntry.action(
                  id: 'preset-${preset.name}',
                  icon: const ChromeIcon(ChromeIconId.folder),
                  label: preset.title(l10n),
                  onSelected: () => unawaited(
                    _run(
                      context,
                      (folders) =>
                          folders.create(preset, title: preset.title(l10n)),
                    ),
                  ),
                ),
            ],
            child: ChromeMenuTrigger(
              child: Builder(
                builder: (context) => SettingsRow(
                  key: ChatFoldersPage.createKey,
                  title: l10n.folderCreate,
                  trailing: Text(
                    l10n.folderFromPreset,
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
      );
    },
  );

  // Rename and delete. The entries run from [context], the page's, not the
  // row's: a deleted folder's row is gone before its notice.
  Widget _menu(BuildContext context, ChatFilter filter) => ChromeMenuAnchor(
    look: const GlassMenuLook(),
    entries: () => [
      ChromeMenuEntry.action(
        id: 'rename',
        icon: const ChromeIcon(ChromeIconId.edit),
        label: context.l10n.actionRename,
        onSelected: () => _rename(context, filter),
      ),
      ChromeMenuEntry.action(
        id: 'delete',
        icon: const ChromeIcon(ChromeIconId.delete),
        label: ChromeStringsScope.chatListOf(context).folders.delete,
        destructive: true,
        onSelected: () => unawaited(_delete(context, filter)),
      ),
    ],
    child: ChromeMenuTrigger(
      child: Builder(
        builder: (context) => SettingsRowButton(
          key: ChatFoldersPage.menuKey(filter.id),
          icon: ChromeIconId.more,
          label: context.l10n.actionMoreOptions,
          onTap: () => unawaited(ChromeMenuAnchor.of(context).open()),
        ),
      ),
    ),
  );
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
    final l10n = context.l10n;
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return SettingsPageFrame(
      title: l10n.pageFolderName,
      actions: [
        SettingsHeaderTextButton(
          key: ChatFolderNamePage.saveKey,
          label: l10n.actionSave,
          onPressed: _valid ? _save : null,
        ),
      ],
      children: (context) => [
        SettingsSection(
          title: l10n.folderNameSection,
          footer: l10n.folderNameLimit(ChatFilter.titleLimit),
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
