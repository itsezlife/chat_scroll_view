import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_open_failed_card.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show ChatOpeningArea;
import 'package:content_model/content_model.dart'
    show Entity, EntityKind, MessageCache, RichText;
import 'package:content_model/testing.dart'
    show FakeKeyValueStore, FakeMessageCache;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:panel_catalog/panel_catalog.dart';

import '../../../support/backend_transport_fake.dart';
import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_history.dart';
import '../../../support/test_l10n.dart';

/// The chat screen runs from a generated, backend-free message source.
///
/// The acceptance scenario for the panel over the real chat screen
/// (`integration_test/panel_over_chat_test.dart`) depends on this: it has no
/// backend and no bundled comments asset to lean on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late GeneratedChatDataSource source;
  late SoftKeyboardPort$Fake keyboard;

  setUp(() async {
    keyboard = SoftKeyboardPort$Fake();
    source = GeneratedChatDataSource(messageCount: 200);
  });

  tearDown(() async {
    await keyboard.dispose();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => source,
          ),
        ),
      ),
    );
    // Open position resolves over a few async hops, then the first layout.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('shows the generated messages without a backend', (tester) async {
    await pumpApp(tester);

    expect(find.byType(ChatOpenFailedCard), findsNothing);
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsNothing);
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.byType(MessageBubble), findsWidgets);
  });

  testWidgets('the unsent text is kept under the chat id, and not at all '
      'for a chat that does not outlive the launch', (tester) async {
    for (final outlives in [true, false]) {
      final storage = FakeKeyValueStore();
      final dependencies = (await tester.runAsync(
        () => createTestDependencies(storage: storage),
      ))!;
      await tester.pumpWidget(
        dependencies.inject(
          App(
            key: ValueKey(outlives),
            softKeyboard: keyboard,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => GeneratedChatDataSource(messageCount: 50),
              outlivesLaunch: outlives,
            ),
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      tester
          .widget<ComposerView>(find.byType(ComposerView))
          .controller
          .insertText('half a line');
      await tester.pump(const Duration(seconds: 3));
      // The screen's dispose saves what is pending.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(
        storage.entries.containsKey('chat_draft:chat'),
        outlives,
        reason: '${storage.entries.keys}',
      );
      dependencies.dispose();
    }
  });

  testWidgets('a chat opened from the chat list leaves the shared clock '
      'running', (tester) async {
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => source,
          ),
        ),
      ),
    );
    await SyncedChatList.load(tester);

    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(ChatScrollView), findsOneWidget);
    // The chat is the page the animations belong to: nothing was laid over it.
    expect(dependencies.assets.clock.pausedLayers, isEmpty);
  });

  testWidgets('a dialog opened over the chat holds the shared clock until it '
      'closes', (tester) async {
    await pumpApp(tester);
    final clock = dependencies.assets.clock;
    expect(clock.pausedLayers, isEmpty);

    final shown = showDialog<void>(
      context: tester.element(find.byType(ChatScrollView)),
      builder: (_) => const AlertDialog(content: Text('over the chat')),
    );
    await tester.pumpAndSettle();
    expect(clock.pausedLayers, {PlaybackPauseLayer.overlayShown});

    Navigator.of(tester.element(find.text('over the chat'))).pop();
    await shown;
    await tester.pumpAndSettle();
    expect(clock.pausedLayers, isEmpty);
  });

  testWidgets('the composer panel button opens the catalogue panel', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(PanelCatalogViewport), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.panel)),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(PanelCatalogViewport), findsOneWidget);
  });

  testWidgets('a chat whose messages take a moment to read opens with '
      'nothing in their place; what stands for them shows only once the read '
      'takes long', (tester) async {
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    final read = Completer<ChatDataSource>();
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () => read.future,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsNothing);

    await tester.pump(ChatScope.openingDelay);
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsOneWidget);

    read.complete(source);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsNothing);
    expect(find.byType(MessageBubble), findsWidgets);
  });

  group('over a backend chat', () {
    final sentBodies = <String>[];

    // A chat of three stored messages; a send is stored as given and comes
    // back as message 4.
    Future<Map<String, dynamic>> invoke(
      String name,
      Map<String, Object?> body,
    ) async {
      Map<String, Object?> message(int id, String content) => {
        'id': id,
        'chat_id': 1,
        'sender_id': 2,
        'created_at': 1583108356 + id,
        'updated_at': 1583108356 + id,
        'kind': 0,
        'flags': 0,
        'reply_to_id': null,
        'content': content,
        'rich_content': null,
        'extra': {'legacy_sender': 'alice'},
      };
      switch (name) {
        case 'load_chat':
          return {
            'chat': {
              'id': 1,
              'last_message': {'id': 3},
            },
          };
        case 'get_read_state':
          return {'last_read_message_id': 3};
        case 'update_read_state':
          return <String, dynamic>{};
        case 'load_messages':
          return {
            'messages': [
              message(1, 'see https://one.example now'),
              message(2, '[docs](https://flutter.dev) and https://two.example'),
              message(3, 'nothing to link here'),
            ],
            'has_older': false,
            'has_newer': false,
            'oldest_id': 1,
            'newest_id': 3,
            'requested_from': body['from_id'],
            'requested_to': body['to_id'],
          };
        case 'send_message':
          sentBodies.add(body['content']! as String);
          return {'message': message(4, body['content']! as String)};
      }
      fail('unexpected $name');
    }

    // The app over the backend, which takes the chat's sends.
    Future<Dependencies> onBackend() => createTestDependencies(
      config: const AppConfig(backend: AppBackend.supabase, backendChatId: 1),
      supabase: SupabaseProject(
        url: 'http://fake.backend',
        transport: BackendTransport$Fake(
          invoke: invoke,
          rpc: (name, _) => switch (name) {
            'join_demo' => {
              'user_id': 1,
              'state': {'pts': 0, 'date': 0},
            },
            _ => const <String, Object?>{},
          },
        ),
      ),
    );

    late Dependencies dependencies;
    ChatHistory? source;

    setUp(sentBodies.clear);

    Future<ChatHistory> connect(
      BackendAnswer<Map<String, dynamic>> invoke, {
      MessageCache? cache,
    }) => TestHistory.connect(
      BackendTransport$Fake(
        invoke: invoke,
        rpc: (_, _) => const <String, Object?>{},
      ).client,
      cache: cache,
    );

    Future<void> openChat(WidgetTester tester) async {
      await tester.pumpWidget(
        dependencies.inject(
          App(
            softKeyboard: SoftKeyboardPort$Fake(),
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => source = await connect(invoke),
            ),
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    // Leaving sends the read mark the chat held; its call runs out here.
    Future<void> leaveChat(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 5; i++) {
        await tester.pump(Duration.zero);
      }
    }

    ComposerView composerView(WidgetTester tester) =>
        tester.widget<ComposerView>(find.byType(ComposerView));

    testWidgets('a message is detected once as it is materialised, never on '
        'mount', (tester) async {
      dependencies = (await tester.runAsync(onBackend))!;
      addTearDown(dependencies.dispose);
      final before = ChatBodyMarkdown.detectionRuns;

      await openChat(tester);
      final afterOpen = ChatBodyMarkdown.detectionRuns;

      // Three messages arrive; the one with a link is trusted and not run.
      expect(afterOpen - before, 2);
      expect(
        source!.getMessage(1)?.text,
        'see [https://one.example](https://one.example) now',
      );
      expect(
        source!.getMessage(2)?.text,
        '[docs](https://flutter.dev) and https://two.example',
      );

      // Every message mounts again at another size; none is detected again.
      tester.view
        ..physicalSize = const Size(500, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(ChatBodyMarkdown.detectionRuns, afterOpen);
      await leaveChat(tester);
    });

    testWidgets('a send is detected, encoded and replaced by the stored '
        'body', (tester) async {
      dependencies = (await tester.runAsync(onBackend))!;
      addTearDown(dependencies.dispose);
      await openChat(tester);

      composerView(tester).controller.insertText('look https://a.b @al');
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      const wire = 'look [https://a.b](https://a.b) [@al](username:al)';
      expect(sentBodies, [wire]);
      expect(source!.getMessage(4)?.text, wire);
      await leaveChat(tester);
    });

    testWidgets('a photo is refused as a denial of the chat, never sent as '
        'text', (tester) async {
      dependencies = (await tester.runAsync(onBackend))!;
      addTearDown(dependencies.dispose);
      await openChat(tester);

      final chat = dependencies.account.outbox.chat(
        dependencies.config.startChat,
      );
      final [message] = chat.sendPlanned(
        [PlannedSend.single(AttachItems.photo('p'), form: SendForm.media)],
        bodies: ['A caption'],
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(chat.binding.isFailedAt(message!.position), isTrue);
      expect(sentBodies, isEmpty);
      final said = ChatDenialStrings.of(TestL10n.en).text(
        CapabilityAction.sendPhoto,
        const DenialReason.everyone(),
        now: DateTime.now(),
      );
      expect(find.text(said), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await leaveChat(tester);
    });

    testWidgets('the unsent text survives leaving the chat and reopening it, '
        'and a send clears it', (tester) async {
      dependencies = (await tester.runAsync(onBackend))!;
      addTearDown(dependencies.dispose);
      await openChat(tester);
      composerView(tester).controller.restore(
        RichText('make it loud', const [Entity(8, 4, EntityKind.bold)]),
      );
      await tester.pump();

      await leaveChat(tester);
      await openChat(tester);

      expect(
        composerView(tester).controller.richText,
        RichText('make it loud', const [Entity(8, 4, EntityKind.bold)]),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await leaveChat(tester);
      await openChat(tester);

      expect(composerView(tester).controller.richText.plain, isEmpty);
      await leaveChat(tester);
    });

    testWidgets('a chat read before opens from the message cache with its '
        'rows, no spinner, while the server is slow to answer', (tester) async {
      dependencies = (await tester.runAsync(onBackend))!;
      addTearDown(dependencies.dispose);
      final cache = FakeMessageCache();
      // The first run reads the chat online: its span reaches the cache.
      await tester.runAsync(() async {
        final first = await connect(invoke, cache: cache);
        await first.fetchRange(fromId: 0, toId: 63);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        first.dispose();
      });

      // The next run: the server takes its time over the chat and the read
      // mark; the rows it stores answer at once.
      final slow = Completer<void>();
      addTearDown(() {
        if (!slow.isCompleted) slow.complete();
      });
      Future<Map<String, dynamic>> slowInvoke(
        String name,
        Map<String, Object?> body,
      ) async {
        if (name == 'load_chat' || name == 'get_read_state') {
          await slow.future;
        }
        return invoke(name, body);
      }

      await tester.pumpWidget(
        dependencies.inject(
          App(
            softKeyboard: SoftKeyboardPort$Fake(),
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async =>
                  source = await connect(slowInvoke, cache: cache),
            ),
          ),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(ChatOpeningArea.spinnerKey), findsNothing);
      }

      expect(source!.openedFromCache, isTrue);
      expect(find.byType(MessageBubble), findsWidgets);
      await leaveChat(tester);
    });
  });
}
