/// The account the in-process server starts with: the bundled chats as its
/// update log lists them, and as the app is told of them.
///
/// **Seam:** `BundledAccount` and `AccountBackend.chats`.
library;

import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show AccountChats;
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_server_fake.dart';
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
      commandLatency: Duration.zero,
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
    expect({
      for (final chat in BundledAccount.chats)
        chat.rights ?? SeedRights.forKind(chat.kind),
    }, SeedRights.values.toSet());
  });

  test('the backend names the chats the build ships and which one is the '
      'user\'s own; a real server ships none', () async {
    final fake = await createTestDependencies();
    addTearDown(fake.dispose);
    final bundled = fake.account.backend.chats.bundled;
    expect(bundled, hasLength(12));
    expect(bundled.first.title, 'Design review');
    expect(
      [
        for (final chat in bundled)
          if (chat.folder == ChatFolder.archive) chat.chat.value,
      ],
      ['weekly-digest', 'old-project', 'linus'],
    );
    expect(
      [
        for (final chat in bundled)
          if (fake.account.backend.chats.isSaved(chat.chat)) chat.title,
      ],
      ['Saved Messages'],
    );

    final supabase = await createTestDependencies(
      config: const AppConfig(backend: AppBackend.supabase, backendChatId: 2),
      supabase: BackendServer$Fake().project,
    );
    addTearDown(supabase.dispose);
    expect(supabase.account.backend.chats.bundled, isEmpty);
    expect(
      supabase.account.backend.chats.isSaved(const CachedChatId('backend.2')),
      isFalse,
    );
  });

  test('the backend says what the user may do in a chat: the bundled chats '
      'by their fixtures, a real server\'s by their kind', () async {
    final fake = await createTestDependencies();
    addTearDown(fake.dispose);
    final supabase = await createTestDependencies(
      config: const AppConfig(backend: AppBackend.supabase, backendChatId: 2),
      supabase: BackendServer$Fake().project,
    );
    addTearDown(supabase.dispose);
    final now = DateTime.utc(2026);

    ChatCapabilities of(
      AccountChats chats,
      ChatId chat,
      ChatDeliveryKind kind,
    ) => chats.capabilitiesOf(chat, kind: kind, messageLength: 100, now: now);

    for (final chat in BundledAccount.chats) {
      expect(
        of(fake.account.backend.chats, chat.id, chat.kind),
        (chat.rights ?? SeedRights.forKind(chat.kind)).resolve(
          now,
          messageLength: 100,
        ),
        reason: chat.title,
      );
    }
    for (final kind in ChatDeliveryKind.values) {
      expect(
        of(supabase.account.backend.chats, const ChatId('backend.2'), kind),
        SeedRights.forKind(kind).resolve(now, messageLength: 100),
        reason: kind.name,
      );
    }
  });
}
