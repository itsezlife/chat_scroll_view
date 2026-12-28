import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListCommandResult,
        ChatListCommandResult$Done,
        ChatListCommands,
        ChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_folders_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_folder_preset.dart';
import 'package:content_model/content_model.dart'
    show ChatFilterId, ChatFilters;
import 'package:control/control.dart';

/// The user's folders and the changes the folders page makes to them.
///
/// Each change goes through the chat list's commands, which show it at once
/// and send it to the account's server; the answer is the command's own (a
/// limit refuses it, nothing changed). A change the server did not take
/// afterwards goes back in the chat list, and here with it, through the
/// folders this follows; the state then fails with the server's
/// [AccountCommandOutcome], for the page's notice. One command at a time: another while one runs is
/// dropped, so a burst of taps on a preset makes one folder.
final class ChatFoldersController extends StateController<ChatFoldersState>
    with DroppableControllerHandler {
  /// The folders of [data], changed through [commands], whose [writes]
  /// answer for the server.
  ChatFoldersController({
    required ChatListDataSource data,
    required ChatListCommands commands,
    required ChatListFilterWrites writes,
  }) : _source = data,
       _commands = commands,
       _writes = writes,
       super(
         initialState: ChatFoldersState.initial(
           data: ChatFoldersStateEntity(filters: data.filters),
         ),
       ) {
    _source.addFiltersListener(_onFilters);
    _writes.addNotTakenListener(_onNotTaken);
  }

  final ChatListDataSource _source;
  final ChatListCommands _commands;
  final ChatListFilterWrites _writes;

  /// Makes the folder of [preset] called [title], after the others.
  Future<ChatListCommandResult?> create(
    ChatFolderPreset preset, {
    required String title,
  }) => _run(
    'create',
    () => _commands.saveFilter(
      preset.filterOf(_source.filters.nextId, title: title),
    ),
  );

  /// Deletes the folder [id]; its chats stay where they are.
  Future<ChatListCommandResult?> delete(ChatFilterId id) =>
      _run('delete', () => _commands.deleteFilter(id));

  /// Moves the folder at [from] before the one at [to], as the folders
  /// stand (`ReorderableListView.onReorder`'s indices).
  Future<ChatListCommandResult?> reorder(int from, int to) =>
      _run('reorder', () {
        final ids = [..._source.filters.ids];
        final id = ids.removeAt(from);
        ids.insert(to > from ? to - 1 : to, id);
        return _commands.reorderFilters(ids);
      });

  // Runs [command] and answers what it said; null when dropped.
  Future<ChatListCommandResult?> _run(
    String name,
    ChatListCommandResult Function() command,
  ) => handle(
    () async {
      setState(ChatFoldersState.processing(data: state.data, message: name));
      final result = command();
      setState(switch (result) {
        ChatListCommandResult$Done() => ChatFoldersState.idle(
          data: state.data,
          message: 'done',
        ),
        _ => ChatFoldersState.failed(
          data: state.data,
          message: 'refused',
          error: result,
        ),
      });
      return result;
    },
    error: (error, stackTrace) async => setState(
      ChatFoldersState.failed(data: state.data, message: 'threw', error: error),
    ),
    name: name,
  );

  void _onFilters(ChatFilters filters) {
    final data = state.data.copyWith(filters: filters);
    const message = 'folders';
    setState(
      state.isProcessing
          ? ChatFoldersState.processing(data: data, message: message)
          : ChatFoldersState.idle(data: data, message: message),
    );
  }

  void _onNotTaken(AccountCommandOutcome outcome) => setState(
    ChatFoldersState.failed(
      data: state.data,
      message: 'untaken',
      error: outcome,
    ),
  );

  @override
  void dispose() {
    _writes.removeNotTakenListener(_onNotTaken);
    _source.removeFiltersListener(_onFilters);
    super.dispose();
  }
}
