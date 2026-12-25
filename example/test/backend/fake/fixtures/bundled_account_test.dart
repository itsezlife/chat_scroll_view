/// The account the in-process server starts with: the bundled chats as its
/// update log lists them, and as the app is told of them.
///
/// **Seam:** `BundledAccount` and `AccountBackend.chats`.
library;

import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show AccountChats;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_server_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lists each bundled chat with the message its history ends with, '
      'newest first, the archived ones last', () async {
    final seed = await BundledAccount.seed(
      user: 'Hixie',
      at: DateTime.utc(2026),
      draftOf: (_) async => null,
    );

    expect(
      [for (final chat in seed.chats) chat.id],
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
    for (final chat in seed.chats) {
      expect(chat.newest?.id, chat.shippedCount - 1, reason: chat.id);
    }
    final dates = [for (final chat in seed.chats) chat.date];
    expect(dates, [...dates]..sort((a, b) => b.compareTo(a)));
    expect(seed.archived, {'weekly-digest', 'old-project', 'linus'});
    expect(seed.unread, {'weekly-digest'});
    final ada = seed.chats[1];
    final saved = seed.chats[2];
    final bot = seed.chats[8];
    expect((ada.kind, ada.contact, ada.bot), (ChatKind.direct, true, false));
    expect(ada.peer, isNotNull);
    expect((saved.kind, saved.contact), (ChatKind.direct, true));
    expect(saved.peer, isNull, reason: 'the saved chat has no other user');
    expect((bot.contact, bot.bot), (false, true));
    expect(seed.chats[5].kind, ChatKind.channel);
  });

  test('a draft the device kept is the account\'s draft of its chat; a blank '
      'one is none', () async {
    final seed = await BundledAccount.seed(
      user: 'Hixie',
      at: DateTime.utc(2026),
      draftOf: (chat) async => switch (chat) {
        'ada' => const RichText.plain('See you at'),
        'grace' => const RichText.plain('  '),
        _ => null,
      },
    );

    expect(
      {
        for (final MapEntry(:key, :value) in seed.drafts.entries)
          key: value.text,
      },
      {'ada': const RichText.plain('See you at')},
    );
  });

  test('the chats show every form of the rights', () {
    expect({
      for (final chat in BundledAccount.chats)
        SeedChatRights.ofChat(chat.id, kind: chat.kind),
    }, SeedChatRights.values.toSet());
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
        SeedChatRights.ofChat(
          chat.id,
          kind: chat.kind,
        ).resolve(now, messageLength: 100),
        reason: chat.title,
      );
    }
    for (final kind in ChatDeliveryKind.values) {
      expect(
        of(supabase.account.backend.chats, const ChatId('backend.2'), kind),
        SeedChatRights.forKind(kind).resolve(now, messageLength: 100),
        reason: kind.name,
      );
    }
  });
}
