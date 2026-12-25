/// The folders page's commands: what the server was told, what a limit and
/// an unreachable server leave, and a burst of taps.
///
/// **Seam:** `ChatFoldersController` over `ChatListCommands` and a chat list
/// data source; `ChatListFilterWrites` over `AccountCommands` for the
/// server's answer.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_folders_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_folders_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_folder_preset.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Answering implements AccountCommands {
  _Answering(this.outcome);

  final AccountCommandOutcome outcome;

  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) async => outcome;

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Only the filters are written here');
}

ChatFilter _folder(int id) => ChatFilter(
  id: ChatFilterId(id),
  title: 'Folder $id',
  kinds: ChatFilterKinds.groups,
);

void main() {
  (FakeChatListCommands, ChatFoldersController) make({
    List<int> folders = const [2, 3, 4],
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    final commands = FakeChatListCommands(
      const [],
      filters: ChatFilters([for (final id in folders) _folder(id)]),
      policy: policy,
    );
    addTearDown(commands.fakeData.dispose);
    final controller = ChatFoldersController(
      data: commands.data,
      commands: commands,
    );
    addTearDown(controller.dispose);
    return (commands, controller);
  }

  List<int> shown(ChatFoldersController controller) => [
    for (final id in controller.state.data.filters.ids) id.value,
  ];

  test('a preset makes a folder, shown at once', () async {
    final (commands, controller) = make(folders: []);
    final result = await controller.create(
      ChatFolderPreset.groups,
      title: 'Teams',
    );
    expect(result, const ChatListCommandResult.done());
    expect(controller.state, isA<ChatFoldersState$Idle>());
    final made = controller.state.data.filters.all.single;
    expect(made.title, 'Teams');
    expect(made.kinds, ChatFilterKinds.groups);
    expect(commands.filterWrites, [ChatFilterWrite.save(made)]);
  });

  test('a delete takes the folder, a move orders the rest', () async {
    final (_, controller) = make();
    await controller.delete(const ChatFilterId(3));
    expect(shown(controller), [2, 4]);
    await controller.reorder(0, 2);
    expect(shown(controller), [4, 2]);
    await controller.reorder(1, 0);
    expect(shown(controller), [2, 4]);
  });

  test('a folder past the limit is refused with the limit, nothing '
      'changed', () async {
    final (commands, controller) = make(
      policy: const ChatListActionPolicy(filterLimit: 3),
    );
    const refused = ChatListCommandResult.filterLimit(3);
    expect(
      await controller.create(ChatFolderPreset.unread, title: 'Unread'),
      refused,
    );
    expect(
      controller.state,
      isA<ChatFoldersState$Failed>().having((s) => s.error, 'error', refused),
    );
    expect(shown(controller), [2, 3, 4]);
    expect(commands.filterWrites, isEmpty);
  });

  for (final outcome in const [
    AccountCommandOutcome.refused('forbidden'),
    AccountCommandOutcome.unreachable(),
  ]) {
    test('a delete the server answers $outcome comes back', () async {
      final (commands, controller) = make();
      await controller.delete(const ChatFilterId(3));
      expect(shown(controller), [2, 4]);
      await ChatListFilterWrites(
        _Answering(outcome),
        commands.local,
      ).write(commands.filterWrites.single);
      expect(shown(controller), [2, 3, 4]);
    });
  }

  test('a burst on a preset makes one folder', () async {
    final (commands, controller) = make(folders: []);
    final first = controller.create(ChatFolderPreset.unread, title: 'Unread');
    final second = controller.create(ChatFolderPreset.unread, title: 'Unread');
    expect(await second, isNull);
    expect(await first, const ChatListCommandResult.done());
    expect(commands.filterWrites, hasLength(1));
    expect(shown(controller), hasLength(1));
  });
}
