/// The account the in-process server starts with: the bundled chats as its
/// update log lists them, and as the server tells of them.
///
/// **Seam:** `BundledAccount` and `AccountChats.facts`.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The chat list of the in-process backend over [seed].
  Future<List<ChatSummary>> summariesOf(
    AccountSeed seed, {
    Future<RichText?> Function(ChatId chatId)? draftOf,
  }) async {
    final monitor = ConnectionMonitor();
    addTearDown(monitor.dispose);
    final server = ChatServer$Fake(seed: seed);
    addTearDown(server.dispose);
    final backend = await AccountBackend$Fake.open(
      server: server,
      draftOf: draftOf ?? (_) async => null,
      monitor: monitor,
      media: OutgoingMedia(),
      describe: BundledPacks.describe,
      ids: LocalIdStore(FakeKeyValueStore()),
    );
    addTearDown(backend.dispose);
    return backend.log.chatsById([for (final chat in seed.listed) chat.id]);
  }

  test('lists each bundled chat with the message its history ends with, '
      'newest first, the archived ones last', () async {
    final seed = BundledAccount.seed();

    expect(
      [for (final chat in seed.listed) chat.id],
      [
        'design-review',
        'ada',
        'saved',
        'moderated',
        'slow-lane',
        'release-train',
        'grace',
        'perf-notes',
        'helper-bot',
        'weekly-digest',
        'old-project',
        'linus',
      ],
    );
    final summaries = await summariesOf(seed);
    for (final summary in summaries) {
      final history = await seed.histories.listedOf(
        ChatId.ofAccount(summary.chat),
        at: DateTime.utc(2026),
      );
      expect(history.newest?.id, history.count - 1, reason: summary.title);
      expect(summary.topMessage?.id, history.count - 1, reason: summary.title);
    }
    final dates = [for (final summary in summaries) summary.topMessage!.date];
    expect(dates, [...dates]..sort((a, b) => b.compareTo(a)));
    expect(
      {
        for (final summary in summaries)
          if (summary.folder == ChatFolder.archive) summary.chat.value,
      },
      {'weekly-digest', 'old-project', 'linus'},
    );
    expect(
      {
        for (final summary in summaries)
          if (summary.markedUnread) summary.chat.value,
      },
      {'weekly-digest'},
    );
    final ada = summaries[1];
    final saved = summaries[2];
    final bot = summaries[8];
    expect((ada.kind, ada.contact, ada.bot), (ChatKind.direct, true, false));
    // Kept on devices, so they never change.
    expect(
      [
        for (final summary in summaries)
          if (summary.peer case final peer?) peer.value,
      ],
      [1000001, 1000006, 1000008, 1000011],
    );
    expect((saved.kind, saved.contact), (ChatKind.direct, true));
    expect(
      [
        for (final summary in summaries)
          if (summary.saved) summary.title,
      ],
      ['Saved Messages'],
    );
    expect(saved.peer, isNull, reason: 'the saved chat has no other user');
    expect((bot.contact, bot.bot), (false, true));
    expect(summaries[5].kind, ChatKind.channel);
  });

  test('a draft the device kept is the account\'s draft of its chat; a blank '
      'one is none', () async {
    final summaries = await summariesOf(
      BundledAccount.seed(),
      draftOf: (chat) async => switch (chat) {
        'ada' => const RichText.plain('See you at'),
        'grace' => const RichText.plain('  '),
        _ => null,
      },
    );

    expect(
      {
        for (final summary in summaries)
          if (summary.draft case final draft?) summary.chat.value: draft.text,
      },
      {'ada': const RichText.plain('See you at')},
    );
  });

  test('the chats show every form of the rights', () {
    final named = {for (final chat in BundledAccount.chats) ?chat.rights};
    expect(
      named,
      containsAll([ChatServerRights.banned, ChatServerRights.slowMode]),
    );
    // The other two are a channel's and every other chat's.
    expect({
      for (final chat in BundledAccount.chats)
        if (chat.rights == null) chat.kind,
    }, contains(ChatDeliveryKind.channel));
  });

  test('the server says of each chat what its fixture has: the rights and '
      'the member count', () async {
    final fake = await createTestDependencies();
    addTearDown(fake.dispose);

    for (final chat in BundledAccount.chats) {
      final facts = await fake.account.backend.chats.facts(chat.id);
      expect(facts.memberCount, chat.memberCount, reason: chat.title);
      expect(
        (facts.rights!.media.isNotEmpty, facts.slowMode != null),
        (
          chat.rights == ChatServerRights.banned,
          chat.rights == ChatServerRights.slowMode,
        ),
        reason: chat.title,
      );
    }
  });
}
