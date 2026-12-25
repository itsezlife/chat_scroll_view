/// A chat filter write settled on the list's local change by its answer.
///
/// **Seam:** `ChatListFilterWrites` over `AccountCommands` and
/// `ChatListLocalChanges`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_list_rig.dart';

void main() {
  final work = ChatFilter(
    id: const ChatFilterId(4),
    title: 'Work',
    kinds: ChatFilterKinds.groups,
  );
  final shown = ChatFilters([work]);

  late ChatListLocalChanges local;
  setUp(() {
    local = ChatListLocalChanges()..applyFilters(ChatFilters.empty);
    addTearDown(local.dispose);
  });

  Future<void> writeAnswered(AccountCommandOutcome outcome) async {
    local.putFilters(shown);
    await ChatListFilterWrites(
      AccountCommands$Answering(outcome),
      local,
    ).write(ChatFilterWrite.save(work));
  }

  test('one the server applied is kept until the server agrees', () async {
    await writeAnswered(const AccountCommandOutcome.done());
    expect(local.pendingFilters, shown);
    expect(local.applyFilters(shown), shown);
    expect(local.pendingFilters, isNull);
  });

  for (final outcome in const [
    AccountCommandOutcome.refused('forbidden'),
    AccountCommandOutcome.unreachable(),
  ]) {
    test('one answered $outcome shows the server\'s filters again', () async {
      await writeAnswered(outcome);
      expect(local.pendingFilters, isNull);
    });
  }

  test('one not taken is told to the listener added last alone; one taken to '
      'nobody', () async {
    final server = AccountCommands$Answering();
    final writes = ChatListFilterWrites(server, local);
    final heard = <String>[];
    void list(AccountCommandOutcome _) => heard.add('list');
    void page(AccountCommandOutcome _) => heard.add('page');
    Future<void> write() {
      local.putFilters(shown);
      return writes.write(ChatFilterWrite.save(work));
    }

    writes
      ..addNotTakenListener(list)
      ..addNotTakenListener(page)
      ..addNotTakenListener(list);
    await write();
    expect(heard, isEmpty);

    server.outcome = const AccountCommandOutcome.unreachable();
    await write();
    writes.removeNotTakenListener(page);
    await write();
    writes.removeNotTakenListener(list);
    await write();
    expect(heard, ['page', 'list']);
  });
}
