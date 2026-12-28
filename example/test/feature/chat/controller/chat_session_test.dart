/// The session of an open chat: the order its groups are made and freed in,
/// what is freed when one of them fails, and what it takes from where the
/// chat is shown.
///
/// **Seam:** `ChatSession` over a chat its repository opened, with surfaces
/// that show nothing; no widget is built.
library;

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionAllowed;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_session_environment.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/attach_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart'
    show DeliveryGlyph;
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromePalette, ComposerTokens;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaLoadingStyle;

import '../../../support/disposal_watch.dart';
import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const ChatId _chat = ChatId('chat');

/// Surfaces of a chat nobody looks at: words, and nothing to show.
final class _BlankSurfaces implements ChatSurfaces {
  @override
  AppLocalizations get l10n => TestL10n.en;

  @override
  AttachSurfaces get attach => _BlankAttach();

  @override
  void announce(DeliveryGlyph delivery) {}

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} shows something');
}

/// What attaching shows, which these sessions never open.
final class _BlankAttach extends Fake implements AttachSurfaces {}

/// Hears the groups of a session, and fails as [failAt] is made.
final class _Groups {
  final List<ChatSessionGroup> made = [];
  final List<ChatSessionGroup> freed = [];
  ChatSessionGroup? failAt;

  void watch(ChatSessionGroup group, {required bool created}) {
    (created ? made : freed).add(group);
    if (created && group == failAt) throw StateError('failed at ${group.name}');
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late OpenedChat opened;
  late SoftKeyboardPort$Fake keyboard;
  late ChatReader reader;
  late _Groups groups;

  setUp(() async {
    dependencies = await createTestDependencies();
    final source = GeneratedChatDataSource(messageCount: 50);
    opened = await ChatRepository$Lab(
      dependencies.chat,
      source: () async => source,
    ).open(_chat);
    keyboard = SoftKeyboardPort$Fake();
    reader = ChatReader(
      chatId: _chat,
      account: dependencies.account,
      notifications: dependencies.notifications,
    );
    groups = _Groups();
  });
  tearDown(() async {
    reader.dispose();
    await keyboard.dispose();
    dependencies.dispose();
  });

  ChatSessionEnvironment environment({bool previewing = false}) =>
      ChatSessionEnvironment(
        size: const Size(400, 800),
        safeTop: 40,
        safeBottom: 20,
        previewing: previewing,
        composer: ComposerTokens.fromPalette(const ChromePalette.dark()),
        documentStyle: const DocumentRowStyle(),
        stages: MediaLoadingStyle.$Android.stages,
        spoilersMove: true,
      );

  ChatSession session({
    ChatOpenMissed missed = const ChatOpenMissed(),
    bool previewing = false,
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) => ChatSession(
    dependencies: dependencies.chat,
    chat: opened,
    missed: missed,
    kind: kind,
    title: 'Chat',
    surfaces: _BlankSurfaces(),
    bulletinSurfaces: BulletinSurfaces(),
    reader: reader,
    environment: environment(previewing: previewing),
    view: binding.platformDispatcher.implicitView!,
    softKeyboard: keyboard,
    watch: groups.watch,
  );

  test('makes its groups in the stated order and frees them in the reverse of '
      'it, once', () {
    final made = session();
    expect(groups.made, ChatSessionGroup.values);
    expect(groups.freed, isEmpty);

    made
      ..dispose()
      ..dispose();
    expect(groups.freed, ChatSessionGroup.values.reversed);
  });

  for (final failing in ChatSessionGroup.values) {
    test('a failure at ${failing.name} frees what was made, last first, and '
        'the chat can be shown again', () async {
      // Once through, so what the app makes on first use is there already.
      session().dispose();
      await pumpEventQueue();
      groups
        ..made.clear()
        ..freed.clear()
        ..failAt = failing;
      final watch = DisposalWatch();
      addTearDown(watch.stop);

      expect(session, throwsStateError);
      await pumpEventQueue();

      expect(groups.made.last, failing);
      expect(groups.freed, groups.made.reversed);
      expect(watch.undisposed, isEmpty);

      groups.failAt = null;
      session().dispose();
    });
  }

  test('a preview takes no selection, and the open chat does', () {
    final made = session(previewing: true);
    addTearDown(made.dispose);
    expect(
      made.viewport.selection.selectionAllowed?.call(1),
      ChatSelectionAllowed.none,
    );

    made.environment = environment();
    expect(
      made.viewport.selection.selectionAllowed?.call(1),
      ChatSelectionAllowed.full,
    );
  });

  test('a chat whose changes were missed while it opened looks for its first '
      'unread message, unless it was read elsewhere', () {
    final stale = session(missed: const ChatOpenMissed(historyStale: true));
    expect(stale.reading.boundary.unseenFromId, isNotNull);
    stale.dispose();

    final read = session(
      missed: const ChatOpenMissed(historyStale: true, readElsewhere: true),
    );
    addTearDown(read.dispose);
    expect(read.reading.boundary.unseenFromId, isNull);
  });

  test('a photo or a video is offered to be viewed once in a chat with one '
      'person alone', () {
    for (final kind in ChatDeliveryKind.values) {
      final made = session(kind: kind);
      expect(
        made.composer.attach.limits.timerAllowed,
        kind == ChatDeliveryKind.privateChat,
        reason: kind.name,
      );
      made.dispose();
    }
  });

  test('a send clears the unread boundary of the open', () {
    final made = session(missed: const ChatOpenMissed(historyStale: true));
    addTearDown(made.dispose);
    expect(made.reading.boundary.unseenFromId, isNotNull);

    made.actions.sendText('hello');
    expect(made.reading.boundary.unseenFromId, isNull);
  });
}
