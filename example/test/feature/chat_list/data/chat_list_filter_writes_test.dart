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

/// Answers each filter write with the next of [answers].
final class _Answering implements AccountCommands {
  _Answering(this.answers);

  final List<AccountCommandOutcome> answers;

  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) async =>
      answers.removeAt(0);

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Only the filters are written here');
}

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
      _Answering([outcome]),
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
}
