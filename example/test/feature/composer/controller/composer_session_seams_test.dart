/// A composer over the seams a host gives it: where drafts are kept and who
/// may be mentioned. No chat screen, no outbox, no server.
///
/// **Seam:** `ComposerSession`, `DraftStore` and `MentionDirectory`.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/draft_store_fake.dart';
import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_composer.dart';

const _chat = ChatId('chat');

/// Knows one user, Ann.
final class _Ann implements MentionDirectory {
  const _Ann();

  @override
  Set<MentionKind> get kinds => const {MentionKind.user};

  static const MentionSuggestion ann = MentionSuggestion.user(
    id: UserId(7),
    name: 'Ann',
    username: 'ann',
  );

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    MentionKind kind,
    String prefix, {
    required int limit,
    PageToken? after,
  }) async => const LibraryPage([ann]);

  @override
  Future<Set<UserId>> mentionable(ChatId chat, Set<UserId> ids) async =>
      ids.intersection({const UserId(7)});
}

/// Notes what is sent and edited.
final class _Actions extends ChatActions$Fake {
  _Actions({required this.sent, required this.edited});

  final List<String> sent;
  final List<String> edited;

  @override
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) async {
    sent.add(message.body);
    return const ChatActionOutcome.quiet();
  }

  @override
  Future<ChatActionOutcome> edit(
    int messageId,
    String text, {
    Map<MediaItemId, bool> spoilers = const {},
  }) async {
    edited.add('$messageId:$text');
    return const ChatActionOutcome.quiet();
  }
}

final class _NoSurfaces extends Fake implements ChatSurfaces {}

void main() {
  late DraftStore$Fake drafts;
  late List<String> sent;
  late List<String> edited;
  setUp(() {
    drafts = DraftStore$Fake();
    sent = [];
    edited = [];
  });

  Future<ComposerSession> open(
    WidgetTester tester, {
    ComposerDraft? saved,
    GeneratedChatDataSource? messages,
    bool readsLater = false,
  }) async {
    final app = (await tester.runAsync(TestComposer.open))!;
    addTearDown(app.dispose);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    if (saved != null) drafts.drafts[_chat] = saved;
    return ComposerSession(
      dependencies: ComposerDependencies(
        panel: app.panel,
        mentions: const _Ann(),
        clipboard: app.clipboard,
      ),
      view: tester.view,
      keyboard: keyboard,
      chat: ComposerChat(
        id: _chat,
        messages: messages,
        drafts: readsLater ? null : ComposerDrafts(store: drafts, saved: saved),
      ),
      actions: _Actions(sent: sent, edited: edited),
      surfaces: _NoSurfaces(),
      onOutcome: (_) async {},
    );
  }

  testWidgets('a text with a suggested mention is sent, and its draft goes', (
    tester,
  ) async {
    final session = await open(
      tester,
      saved: const ComposerDraft(markdown: 'hi '),
    );
    final RichText(:plain, :entities) = _Ann.ann.replacement;
    session.composer.restore(
      RichText('hi $plain', [
        for (final Entity(:offset, :length, :kind) in entities)
          Entity(offset + 3, length, kind),
      ]),
    );

    await session.submit();

    expect(sent, ['hi [@ann](mention:7)']);
    expect(session.composer.text.text, isEmpty);
    expect(drafts.drafts, isEmpty);
    session.dispose();
  });

  testWidgets('the saved draft is in the composer as it is made, its edit '
      'too, and the edit ends with its message', (tester) async {
    final messages = GeneratedChatDataSource(messageCount: 40);
    addTearDown(messages.dispose);
    final session = await open(
      tester,
      saved: const ComposerDraft(markdown: 'fixed', editing: 17),
      messages: messages,
    );
    expect(session.composer.text.text, 'fixed');
    expect(session.editing.value?.id, 17);

    messages.removeMessages([17]);
    expect(session.editing.value, isNull);
    expect(session.composer.text.text, isEmpty);

    // Leaving writes what is pending: there is nothing to keep.
    session.dispose();
    expect(drafts.writes, [null]);
    expect(edited, isEmpty);
  });

  testWidgets('spoken words that come before the draft go behind it', (
    tester,
  ) async {
    const saved = ComposerDraft(markdown: 'See you');
    final session = await open(tester, saved: saved, readsLater: true);
    session
      ..awaitDraft()
      ..addSpoken('at six')
      ..addSpoken('or seven');
    expect(session.composer.text.text, isEmpty);

    session.takeDrafts(ComposerDrafts(store: drafts, saved: saved));
    expect(session.composer.text.text, 'See you at six or seven');
    session.addSpoken('then');
    session.dispose();
    await tester.pump();
    expect(drafts.drafts[_chat]?.markdown, 'See you at six or seven then');
  });

  testWidgets('words whose draft never came are given back', (tester) async {
    final session = await open(tester, readsLater: true);
    session
      ..awaitDraft()
      ..addSpoken('at six');
    expect(session.takeHeldWords(), ['at six']);
    expect(session.takeHeldWords(), isEmpty);
    session.dispose();
  });
}
