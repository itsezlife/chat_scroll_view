import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/app/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/chat_capabilities_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/demo_reaction_set.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_body_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_surface_bulletins.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_picker.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/message_menu_reaction.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:panel_catalog/panel_catalog.dart';

/// One message of a chat under the app's surfaces, with its chips, its
/// message menu and the full reaction picker, over the fake server: what the
/// chat screen composes for reactions.
final class ReactionChatRig {
  ReactionChatRig._(this.tester);

  /// Mounts the chat, [reactions] on its message chosen by peers.
  static Future<ReactionChatRig> open(
    WidgetTester tester, {
    ReactionCapabilities rights = const ReactionCapabilities(),
    List<Reaction> reactions = const [],
    List<Reaction> recents = const [],
  }) async {
    final rig = ReactionChatRig._(tester);
    for (final recent in recents.reversed) {
      await rig.recents.record(
        recent.key,
        kind: SemanticKind.reaction,
        source: PickSource.collection,
      );
    }
    await rig._mount(rights, reactions);
    return rig;
  }

  /// The chat's id.
  static const String chatId = 'c1';

  /// The custom emoji of the one installed pack.
  static const Reaction custom = Reaction.custom(ContentKey.document('cat'));

  /// The test.
  final WidgetTester tester;

  /// The device's recents.
  final FakeRecentsStore recents = FakeRecentsStore();

  /// The server.
  final DemoChatServer server = DemoChatServer(peerDelay: Duration.zero);

  /// Whether the server cannot be reached.
  final ValueNotifier<bool> cut = ValueNotifier(false);

  /// The action log's jobs.
  final FakeOutboxTransfers transfers = FakeOutboxTransfers();

  /// The flights.
  final ReactionFlight flight = ReactionFlight(set: const DemoReactionSet());

  /// Every surface's bulletins.
  final BulletinSurfaces surfaces = BulletinSurfaces();

  /// The chat's rights and denial feedback.
  late final ChatCapabilitiesHost rights;

  /// The chat.
  late final DemoOutboxChat chat;

  /// What the action log still has on its way.
  List<PendingAction> get pending => _demo.actions.pendingIn(chat.chatId);

  late final DemoOutbox _demo;
  late final MessageMenu _menu;
  late final MessageReactionChoice _choice;

  Future<void> _mount(ReactionCapabilities can, List<Reaction> peers) async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    final emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    final media = MessageMediaState();
    final demo = _demo = DemoOutbox(
      transfers: transfers,
      server: server,
      networkCut: cut,
      editLatency: Duration.zero,
    );
    final source = GeneratedChatDataSource(messageCount: 1)
      ..upsertMessages([
        UserChatMessage(
          id: 0,
          sender: 'Ann',
          createdAt: DateTime(2026, 1, 1, 9, 5),
          updatedAt: DateTime(2026, 1, 1, 9, 5),
          content: 'hello',
        ),
      ]);
    rights = ChatCapabilitiesHost(
      chatId: chatId,
      initial: DemoChatRights.member
          .resolve(DateTime(2026))
          .copyWith(reactions: can),
      bulletins: surfaces,
      hintBulletins: true,
    );
    final bulletins = BulletinController(
      policy: const BulletinPolicy.android(),
    );
    final packs = FakeCollectionSource([
      const FakeCollectionSpec(
        CollectionId.set('cats'),
        metadata: CollectionMetadata(title: 'Cats'),
        pages: FakePages([
          [CollectionItem.bare(ContentKey.document('cat'))],
        ]),
      ),
    ]);
    final search = FakeSearchSource({
      'x': FakePages([
        [CollectionItem.bare(const DemoReactionSet().order[20].key)],
      ]),
    });
    final selection = ChatSelectionController(
      policy: ChatSelectionPolicy.forPlatform(),
    );
    final scroll = ChatScrollController();
    chat = demo.chat(chatId);
    await tester.runAsync(
      () => chat.attach(
        source,
        capabilities: rights.capabilities,
        onDenied: rights.showDenied,
      ),
    );
    for (final (index, reaction) in peers.indexed) {
      server.react(chatId, 0, user: UserId(100 + index), reactions: [reaction]);
    }
    source.updateMessage(
      (source.getMessage(0)! as UserChatMessage).withReactions(
        server.reactionsOf(chatId, 0),
      ),
    );
    _choice = MessageReactionChoice(
      reactions: chat.reactions,
      flight: flight,
      recents: recents,
    );
    final order = const DemoReactionSet().order;
    _menu = MessageMenu(
      dataSource: source,
      selection: selection,
      clipboard: FakeRichClipboard(),
      reactionFlight: flight,
      reactionsOf: (id) =>
          chat.reactions.stripAt(id, setOrder: order, recents: _choice.recent),
      chosenOf: (id) => chat.reactions.effectiveAt(id).own.toSet(),
      picker: MessageMenuPicker(
        set: const DemoReactionSet(),
        assets: scope,
        packs: packs,
        search: search,
        customAvailable: () => rights.value.reactions.customReactions.isAllowed,
        onUnavailable: () =>
            chat.reactions.deny(ReactionDenial.customUnavailable),
      ),
      actions: MessageMenuActions(
        onDelete: (_) {},
        onEdit: (_) {},
        onReact: (id, reaction, picture, source) => _choice.choose(
          id,
          reaction,
          ReactionTrigger.pick,
          origin: picture,
          source: source,
        ),
      ),
    );
    final host = ChatBodyHost(
      assets: scope,
      policy: emoji,
      kind: ChatKind.group,
      reactionFlight: flight,
    );
    addTearDown(() {
      rights.dispose();
      demo.dispose();
      cut.dispose();
      flight.dispose();
      selection.dispose();
      scroll.dispose();
      bulletins.dispose();
      packs.dispose();
      search.dispose();
      media.dispose();
      emoji.dispose();
      recents.dispose();
      scope.dispose();
    });
    tester.view
      ..physicalSize = const Size(420, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: ChromeStringsScope(
            strings: demoChromeStrings,
            child: ChatSurfaceBulletins.scope(
              surfaces: surfaces,
              child: ContentAssetProvider(scope: scope, child: child!),
            ),
          ),
        ),
        home: MessageMediaStateScope(
          state: media,
          child: Scaffold(
            body: ReactionFlightOverlay(
              flight: flight,
              child: BulletinHost(
                controller: bulletins,
                child: ChatScrollView(
                  dataSource: source,
                  controller: scroll,
                  selectionController: selection,
                  messageBuilder: (context, id, message, status, runLayout) =>
                      switch (message) {
                        final message? => DemoMessageBubble(
                          message: message,
                          selection: selection,
                          host: host,
                          outbox: chat,
                        ),
                        null => const SizedBox(height: 40),
                      },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The chip of [reaction] under the message.
  Finder chip(Reaction reaction) => find.byKey(ReactionChips.chipKey(reaction));

  /// The strip's slot of [reaction].
  Finder slot(Reaction reaction) => find.byWidgetPredicate(
    (widget) => widget is MessageMenuReaction && widget.reaction == reaction,
  );

  /// The reactions the open menu's strip draws, in order.
  List<Reaction> get strip => [
    for (final slot in tester.widgetList<MessageMenuReaction>(
      find.byType(MessageMenuReaction),
    ))
      slot.reaction,
  ];

  /// The control that opens the picker.
  final Finder expand = find.byType(MessageMenuReactionExpand);

  /// Opens the message menu.
  Future<void> openMenu() async {
    unawaited(
      _menu.present(
        tester.element(find.byType(DemoMessageBubble)),
        const ChatMessageMenuRequest(
          gesture: ChatMessageMenuGesture.primaryTap,
          messageId: 0,
          slotGlobal: Rect.fromLTWH(0, 300, 420, 60),
          tapGlobal: Offset(140, 330),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens the picker from the open menu.
  Future<void> openPicker() async {
    await tester.tap(expand);
    await tester.pumpAndSettle();
  }

  /// The sections of the open picker.
  List<CatalogSection> get sections => tester
      .widget<PanelCatalogViewport>(find.byType(PanelCatalogViewport))
      .snapshots
      .value
      .sections;

  /// The words of [denial].
  Finder told(ReactionDenial denial) =>
      find.text(ChatDenialStrings.demo.reaction(denial));

  /// The words of [denial], on the chat's own bulletin host.
  Finder toldOnChat(ReactionDenial denial) =>
      find.descendant(of: find.byType(BulletinHost), matching: told(denial));

  /// The words of [denial], on the surface the open picker is on.
  Finder toldOnPicker(ReactionDenial denial) => find.descendant(
    of: find.ancestor(
      of: find.byType(ReactionPicker),
      matching: find.byType(BulletinSurface),
    ),
    matching: told(denial),
  );

  /// Lets the log's send and the server's answer through.
  Future<void> heard() async {
    for (final job in transfers.jobs.toList()) {
      transfers.setState(job.id, const PublishJobState.publishing());
    }
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(pumpEventQueue);
    }
    await tester.pump();
  }
}
