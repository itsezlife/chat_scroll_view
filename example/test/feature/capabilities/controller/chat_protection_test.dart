/// Protection turns on live: the copy hook, the rows it takes away, the
/// selection on each platform, the capture block, and the denied copy.
///
/// **Seam:** [ChatProtectionBinding] over a capabilities listenable, a real
/// [ChatSelectionController] and a [RecordingCapabilityFeedback]; the menus
/// through [MessageMenuPolicy] and a presented [MessageMenuSession].
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageMenuContent,
        MessageMenuEntry,
        MessageMenuPolicy,
        MessageMenuQuery,
        MessageMenuSubject;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MediaItemAction;

import '../../../support/chat_actions_fake.dart';
import '../../../support/menu_surfaces.dart';

class _Source extends ChatDataSource {
  _Source() {
    upsertMessages(<IChatMessage>[
      for (final id in [1, 2, 3])
        ChatMessage$User(
          id: id,
          sender: 'User',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: 'message $id',
          isProtected: id == 3,
          media: [
            if (id == 2) MediaItemFixtures.photo(lifetime: MediaLifetime.once),
          ],
        ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

/// Commands of a chat under [host]'s protection.
final class _Protected extends ChatActions$Fake {
  _Protected(this.host);

  final ChatProtectionBinding host;

  @override
  ProtectionFlags protectionOf(Iterable<int> messageIds) =>
      host.flagsOfAll(messageIds);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late listen.ValueNotifier<ChatCapabilities> capabilities;
  late RecordingCapabilityFeedback feedback;
  late RecordingDiagnostics diagnostics;
  late _Source source;
  late List<bool> secureCalls;

  setUp(() {
    capabilities = listen.ValueNotifier(const ChatCapabilities());
    addTearDown(capabilities.dispose);
    feedback = RecordingCapabilityFeedback();
    diagnostics = RecordingDiagnostics.install();
    source = _Source();
    addTearDown(source.dispose);
    secureCalls = [];
  });

  (ChatProtectionBinding, ChatSelectionController) protect({
    ChatSelectionPolicy policy = const ChatSelectionPolicy.mobile(),
    bool applies = true,
  }) {
    late final ChatProtectionBinding host;
    final selection = ChatSelectionController(
      policy: policy,
      chatId: 'chat-1',
      onInteraction: (interaction) {
        if (interaction case final ChatCopyRefused refused) {
          host.reportRefused(refused);
        }
      },
    );
    host = ChatProtectionBinding(
      chatId: const ChatId('chat-1'),
      capabilities: capabilities,
      feedback: feedback,
      selection: selection,
      messageProtected: (id) => source.getMessage(id)?.isProtected ?? false,
      selfDestructs: (id) => source.getMessage(id)?.selfDestructs ?? false,
      setSecure: ({required secure}) async {
        secureCalls.add(secure);
        return applies;
      },
    );
    addTearDown(selection.dispose);
    addTearDown(host.dispose);
    return (host, selection);
  }

  void protectChat({bool copy = false, bool forward = false}) =>
      capabilities.value = capabilities.value.copyWith(
        protection: ChatProtection(copy: !copy, forward: !forward),
      );

  test('what goes once it was opened leaves the chat by no way but its '
      'words', () {
    final (host, selection) = protect();
    expect(host.flagsOf(2), ProtectionFlags.forward | ProtectionFlags.save);
    expect(host.canCopy(2), isTrue);
    expect(selection.isCopyAllowed(2), isTrue);
    expect(host.itemActionsOf(2, source.getMessage(2)!.media.single), {
      MediaItemAction.cancelDownload,
    });
  });

  test('a message protected by its own flag denies copy, forward and save', () {
    final (host, selection) = protect();

    expect(host.canCopy(1), isTrue);
    expect(host.canCopy(3), isFalse);
    expect(selection.isCopyAllowed(3), isFalse);
    expect(host.flagsOfAll([1]), ProtectionFlags.none);
    expect(
      host.flagsOfAll([1, 3]),
      ProtectionFlags.copy | ProtectionFlags.forward | ProtectionFlags.save,
    );
  });

  group('the menus', () {
    const text = MessageMenuSubject(hasText: true);
    const gif = MessageMenuSubject(
      content: MessageMenuContent.gif(key: ContentKey.document('7')),
    );
    for (final policy in const [
      MessageMenuPolicy.android(),
      MessageMenuPolicy.iOS(),
      MessageMenuPolicy.desktop(),
      MessageMenuPolicy.web(touch: false),
    ]) {
      test('lose Copy and Forward on ${policy.runtimeType}', () {
        final (host, _) = protect();
        List<MessageMenuEntry> entries(int id, MessageMenuSubject subject) =>
            policy
                .answer(
                  MessageMenuQuery(
                    subject: subject,
                    protection: host.flagsOfAll([id]),
                  ),
                )
                .entries;

        expect(
          entries(1, text),
          containsAll([MessageMenuEntry.copy, MessageMenuEntry.forward]),
        );
        expect(entries(1, gif), contains(MessageMenuEntry.saveGif));

        protectChat(copy: true, forward: true);
        final protected = entries(1, text);
        expect(protected, isNot(contains(MessageMenuEntry.copy)));
        expect(protected, isNot(contains(MessageMenuEntry.forward)));
        expect(protected, contains(MessageMenuEntry.reply));
        // Save is the chat's save right, still on.
        expect(entries(1, gif), contains(MessageMenuEntry.saveGif));

        // A message protected on its own takes Save away as well.
        expect(entries(3, gif), isNot(contains(MessageMenuEntry.saveGif)));
      });
    }

    testWidgets('a presented menu of a protected message has no Copy', (
      tester,
    ) async {
      final (host, selection) = protect();
      final menu = MessageMenuSession(
        dataSource: source,
        selection: selection,
        actions: _Protected(host),
        onOutcome: (_) {},
        surfaces: MenuSurfaces(),
      );
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => menu.present(
                    context,
                    const ChatMessageMenuRequest(
                      messageId: 3,
                      slotGlobal: Rect.fromLTWH(0, 100, 400, 80),
                      tapGlobal: Offset(140, 130),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Reply'), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
      expect(find.text('Forward'), findsNothing);
    });
  });

  group('Copy on a protected message', () {
    setUp(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null),
    );
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    test('is refused with one onDenied(copy)', () async {
      final (_, selection) = protect();
      protectChat(copy: true);
      selection
        ..putBody(1, Markdown.fromString('message 1'))
        ..startSelection(1)
        ..enterTextSelection(1);

      expect(await selection.copyTextSelection(), isFalse);

      expect(feedback.denials, [
        (action: CapabilityAction.copy, reason: const DenialReason.everyone()),
      ]);
      final denied = diagnostics.whereOp(CapabilitiesOp.denied).single;
      expect(denied.fields['consumer'], CapabilityConsumer.selection);
      expect(denied.correlation.scrollId, '1');
      expect(diagnostics.whereOp(ChatSelectionOp.copyRefused), hasLength(1));
    });

    test('of its own is denied as protected content', () {
      final (_, selection) = protect();
      selection.startSelection(3);

      expect(selection.refusesCopy(selection.selectedIds), isTrue);

      expect(
        feedback.denials.single.reason,
        const DenialReason.other(ChatProtectionBinding.protectedMessageTag),
      );
    });
  });

  group('turning protection on, live', () {
    test('keeps a mobile selection, its entries gone', () {
      final (host, selection) = protect();
      selection.startSelection(1);
      var notified = 0;
      selection.addListener(() => notified++);

      protectChat(copy: true);

      expect(selection.selectedIds, {1});
      expect(notified, greaterThan(0));
      expect(host.canCopy(1), isFalse);
      final event = diagnostics
          .whereOp(ChatProtectionOp.protectionApplied)
          .single;
      expect(event.fields, {
        'scope': 'chat',
        'bits': ProtectionFlags.copy.bits,
        'selection': 'kept',
      });
      expect(event.correlation.chatId, 'chat-1');
    });

    test('clears a desktop selection holding a protected message', () {
      final (_, selection) = protect(
        policy: const ChatSelectionPolicy.desktop(),
      );
      selection.startSelection(1);

      protectChat(forward: true);

      expect(selection.isSelectionMode, isFalse);
      expect(
        diagnostics
            .whereOp(ChatProtectionOp.protectionApplied)
            .single
            .fields['selection'],
        'cleared',
      );
    });

    test('reports none when no selection is held', () {
      protect(policy: const ChatSelectionPolicy.desktop());

      capabilities.value = capabilities.value.copyWith(
        protection: const ChatProtection(copy: false),
      );

      final event = diagnostics
          .whereOp(ChatProtectionOp.protectionApplied)
          .single;
      expect(event.fields['scope'], 'chat');
      expect(event.fields['selection'], 'none');
    });
  });

  group('capture blocking', () {
    test('sets the secure flag on and off, reporting each', () async {
      protect();

      capabilities.value = capabilities.value.copyWith(
        protection: const ChatProtection(captureBlocked: true),
      );
      await pumpEventQueue();
      capabilities.value = const ChatCapabilities();
      await pumpEventQueue();

      expect(secureCalls, [true, false]);
      expect(
        diagnostics
            .whereOp(ChatProtectionOp.captureBlocked)
            .map((e) => e.fields),
        [
          {'on': true, 'applied': true},
          {'on': false, 'applied': true},
        ],
      );
      // Capture alone is no protection of what leaves the chat.
      expect(diagnostics.whereOp(ChatProtectionOp.protectionApplied), isEmpty);
    });

    test('reports a platform without a flag as not applied', () async {
      capabilities.value = const ChatCapabilities(
        protection: ChatProtection(captureBlocked: true),
      );
      protect(applies: false);
      await pumpEventQueue();

      expect(
        diagnostics.whereOp(ChatProtectionOp.captureBlocked).single.fields,
        {'on': true, 'applied': false},
      );
    });

    test('stays while something else of the app still hides the window, and '
        'goes with the last', () async {
      const channel = MethodChannel('chat_scroll_view_example/system');
      final asked = <Object?>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(channel, (call) async {
              asked.add(call.arguments);
              return true;
            });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final once = SecureWindowClaim(SecureWindow.shared);
      await once.set(secure: true);
      final selection = ChatSelectionController();
      addTearDown(selection.dispose);
      capabilities.value = const ChatCapabilities(
        protection: ChatProtection(captureBlocked: true),
      );
      final host = ChatProtectionBinding(
        chatId: const ChatId('chat-1'),
        capabilities: capabilities,
        feedback: feedback,
        selection: selection,
        messageProtected: (_) => false,
      );
      await once.set(secure: false);
      await pumpEventQueue();
      expect(asked, [true]);

      host.dispose();
      await pumpEventQueue();
      expect(asked, [true, false]);
    });

    test('is lifted when the chat goes', () async {
      capabilities.value = const ChatCapabilities(
        protection: ChatProtection(captureBlocked: true),
      );
      final (host, _) = protect();
      host.dispose();
      await pumpEventQueue();

      expect(secureCalls, [true, false]);
    });
  });
}
