/// Reactions on the demo's rows: under the text, in the media bubble's own
/// bottom, under an emoji-only message; a press on a chip and a choice in
/// the menu's strip.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView` over a
/// chat bound to a `AppOutbox` (fake transfers, the fake server) and the
/// example's `MessageMenuSession`; observed through the widget tree and what the
/// server stores.
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_quick_reaction.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_reaction.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart' show expectChromeText;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/menu_surfaces.dart';
import '../../../support/reacting_chat_actions.dart';
import '../../../support/test_account.dart';
import '../../../support/test_l10n.dart';
import '../../../support/test_outbox.dart';
import '../../../support/test_quick_reaction.dart';
import '../../../support/test_reactions.dart';

const _chat = ChatId('c1');
const _heart = Reaction.emoji('❤️');
const _thumb = Reaction.emoji('👍');
const _peer = UserId(7);

void main() {
  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;
  late ChatServer$Fake server;
  late FakeOutboxTransfers transfers;
  late AppOutbox demo;
  late OutboxChat bound;
  late GeneratedChatDataSource source;
  late ChatSelectionController selection;
  late ValueNotifier<bool> cut;
  late List<int> tapped;
  late ReactionFlight flight;
  late QuickReactionSetting setting;
  late QuickReactionController control;
  late MessageQuickReaction quick;
  late List<int> replied;
  late bool busy;
  late List<ReactionChipPerson> opened;
  late List<int> clicked;
  late MessageReactionsBinding binding;

  void serve(AccountSeed seed) {
    server = ChatServer$Fake(seed: seed, peerDelay: Duration.zero);
    demo = TestOutbox.over(transfers, server: server, networkCut: cut);
    addTearDown(demo.dispose);
  }

  // The chat's kind where nobody may read who reacted.
  void serveChannel() => serve(
    TestAccount.of(const [
      SeedChat(id: _chat, title: _chat, kind: ChatDeliveryKind.channel),
    ]),
  );

  setUp(() async {
    setting = await TestQuickReaction.load(FakeKeyValueStore());
    replied = [];
    busy = false;
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    transfers = FakeOutboxTransfers();
    cut = ValueNotifier(false);
    serve(TestAccount.seed);
    source = GeneratedChatDataSource(messageCount: 1);
    tapped = [];
    flight = ReactionFlight(set: TestReactions.bundled);
    addTearDown(() => flight.dispose());
    opened = [];
    clicked = [];
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
  });

  ChatMessage$User message(
    String content, {
    String sender = 'Ann',
    List<MediaItem> media = const [],
  }) => ChatMessage$User(
    id: 0,
    sender: sender,
    createdAt: DateTime(2026, 1, 1, 9, 5),
    updatedAt: DateTime(2026, 1, 1, 9, 5),
    content: content,
    media: media,
  );

  Future<void> show(
    WidgetTester tester,
    ChatMessage$User message, {
    TextDirection direction = TextDirection.ltr,
    double width = 420,
    String? heard,
  }) async {
    source.upsertMessages([message]);
    // An item whose words are [heard] has its transcript open.
    final transcription = FakeTranscription();
    final transcripts = MediaTranscripts(
      chat: const CachedChatId(_chat),
      transcription: transcription,
      state: state,
      rows: const MediaRowPolicy.android(),
    );
    addTearDown(transcription.dispose);
    addTearDown(transcripts.dispose);
    if (heard != null) {
      for (final item in message.media) {
        transcription.restore((
          chat: transcripts.chat,
          message: message.id,
          item: item.id,
        ), heard);
        state.setTranscriptOpen(item.id, open: true);
      }
    }
    bound = demo.chat(_chat);
    bound.bind(source);
    await tester.runAsync(bound.restore);
    quick = MessageQuickReaction(
      setting: setting,
      choice: MessageReactionChoice(reactions: bound.reactions, flight: flight),
      set: TestReactions.of(
        AlwaysStoppedAnimation(AvailableReactions(const [_thumb, _heart])),
      ),
      isBusy: (_) => busy,
      onReply: replied.add,
    );
    control = QuickReactionController(
      onChosen: (id, reaction, picture) =>
          quick.pressControl(id as int, reaction, picture),
    );
    addTearDown(control.dispose);
    final media = MessageMediaBinding(
      chatId: _chat,
      resolver: FakeLinkPreviewResolver(),
      policy: const MessageMediaPolicy.android(),
    );
    final host = MessageBodyContext(
      documents: BundledDocuments.document,
      stickerFor: AnimatedEmojiPack.stickerFor,
      assets: scope,
      policy: emoji,
      media: media,
      reactions: binding = MessageReactionsBinding(
        chat: bound.reactions,
        set: TestReactions.bundled,
        kind: ChatKind.group,
        flight: flight,
        offeredAt: (id) =>
            selection.isSelectionMode ? const [] : quick.offeredAt(id),
        onOpenUser: (person) => opened.add(person),
      ),
    );
    selection = ChatSelectionController(
      policy: ChatSelectionPolicy.forPlatform(),
    );
    final controller = ChatScrollController();
    addTearDown(media.dispose);
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    tester.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: ChromeStringsScope(strings: TestL10n.chrome, child: child!),
        ),
        home: Directionality(
          textDirection: direction,
          child: ContentAssetProvider(
            scope: scope,
            child: MessageMediaStateScope(
              state: state,
              child: MediaTranscriptsScope(
                transcripts: transcripts,
                child: Scaffold(
                  body: ReactionFlightOverlay(
                    flight: flight,
                    child: QuickReactionLayer(
                      controller: control,
                      set: TestReactions.bundled,
                      child: ChatScrollView(
                        hasDoublePress: quick.isPossibleAt,
                        onDoublePress: (press) =>
                            quick.pressTwice(press.messageId),
                        dataSource: source,
                        controller: controller,
                        selectionController: selection,
                        onIdleMessageTap: (request) =>
                            tapped.add(request.messageId),
                        onSecondaryMessageTap: (request) =>
                            clicked.add(request.messageId),
                        messageBuilder:
                            (context, id, message, status, runLayout) =>
                                switch (message) {
                                  final message? => MessageBubble(
                                    message: message,
                                    selection: selection,
                                    host: host,
                                    isOutgoing: switch (message) {
                                      ChatMessage$User(:final sender) =>
                                        sender == 'You',
                                      _ => false,
                                    },
                                  ),
                                  null => const SizedBox(height: 40),
                                },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder chip(Reaction reaction) => find.byKey(ReactionChips.chipKey(reaction));

  void showReactions(MessageReactions? reactions) => source.updateMessage(
    (source.getMessage(0)! as ChatMessage$User).withReactions(reactions),
  );

  Future<void> peerChooses(WidgetTester tester, List<Reaction> set) async {
    for (final (index, reaction) in set.indexed) {
      server.react(
        _chat,
        0,
        user: UserId(_peer.value + index),
        reactions: [reaction],
      );
    }
    source.updateMessage(
      (source.getMessage(0)! as ChatMessage$User).withReactions(
        server.reactionsOf(_chat, 0),
      ),
    );
    // The bubble and its chips come to rest.
    await tester.pumpAndSettle();
  }

  // Lets the log's send and the server's answer through: one runs in the
  // test's clock, the other beside it.
  Future<void> heard(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(pumpEventQueue);
    }
    await tester.pump();
  }

  // Whether the time and the chips are all drawn and apart.
  void expectApart(WidgetTester tester, List<Reaction> reactions) {
    final time = tester.getRect(find.byType(MessageMeta));
    final row = find.byType(ReactionChips);
    // A phone's row hangs 2 out of the text at its start.
    final box = tester.getRect(row);
    final bubble = switch (Directionality.of(tester.element(row))) {
      TextDirection.ltr => box.expandToInclude(box.shift(const Offset(-2, 0))),
      TextDirection.rtl => box.expandToInclude(box.shift(const Offset(2, 0))),
    };
    for (final reaction in reactions) {
      final rect = tester.getRect(chip(reaction));
      expect(rect.overlaps(time), isFalse, reason: '$reaction and the time');
      expect(bubble.inflate(0.01).contains(rect.topLeft), isTrue);
      expect(rect.right, lessThanOrEqualTo(bubble.right + 0.01));
    }
  }

  for (final direction in TextDirection.values)
    for (final (name, content) in [
      ('one word', 'hi'),
      ('several lines', 'several words of a message ' * 8),
    ])
      for (final width in [420.0, 320.0])
        testWidgets('a text of $name, ${direction.name}, $width wide: the '
            'chips are under the text and off the time', (tester) async {
          await show(
            tester,
            message(content),
            direction: direction,
            width: width,
          );
          for (var many = 1; many <= 9; many++) {
            final set = [
              for (final emoji
                  in '👍,❤️,🔥,🥰,👏,😁,🤔,🎉,👎'.split(',').take(many))
                Reaction.emoji(emoji),
            ];
            await peerChooses(tester, set);
            expectApart(tester, set);
          }
          expect(tester.takeException(), isNull);
        });

  testWidgets('a photo with and without a caption: the chips are in the '
      'bubble, under the media, off the time', (tester) async {
    final photo = [
      MediaItem(
        id: const MediaItemId('p'),
        descriptor: const ContentDescriptor(
          key: ContentKey.document('p'),
          mimeType: 'image/jpeg',
          size: ContentSize(400, 300),
        ),
        kind: MediaItemKind.photo,
      ),
    ];
    for (final caption in ['', 'a caption']) {
      await show(tester, message(caption, media: photo));
      await peerChooses(tester, const [_heart, _thumb]);
      expectApart(tester, const [_heart, _thumb]);
      final media = tester.getRect(find.byType(MessageMediaBubbleLayout));
      expect(tester.getRect(chip(_heart)).top, greaterThan(media.top + 50));
      expect(find.byType(MediaBubble), findsOneWidget);
      if (caption.isNotEmpty) {
        expect(find.byType(MessageMeta), findsOneWidget);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a round video has its chips under the circle, on their own '
      'ground', (tester) async {
    await show(tester, message('', media: [MediaItemFixtures.round()]));
    await peerChooses(tester, const [_heart]);
    final row = tester.widget<ReactionChips>(find.byType(ReactionChips));
    expect(row.message, ReactionMessageKind.sticker);
    final media = tester.getRect(find.byType(MessageMediaBubbleLayout));
    expect(
      tester.getRect(chip(_heart)).top,
      greaterThanOrEqualTo(media.bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a desktop a photo without a caption has its chips under '
      'the bubble, one with a caption in it', (tester) async {
    final photo = [
      MediaItem(
        id: const MediaItemId('p'),
        descriptor: const ContentDescriptor(
          key: ContentKey.document('p'),
          mimeType: 'image/jpeg',
          size: ContentSize(400, 300),
        ),
        kind: MediaItemKind.photo,
      ),
    ];
    for (final (caption, outside) in [('', true), ('a caption', false)]) {
      await show(tester, message(caption, media: photo));
      await peerChooses(tester, const [_heart]);
      final row = tester.widget<ReactionChips>(find.byType(ReactionChips));
      expect(
        row.message,
        outside ? ReactionMessageKind.media : ReactionMessageKind.caption,
      );
      expect(row.time, outside ? isNull : isNotNull);
      final media = tester.getRect(find.byType(MessageMediaBubbleLayout));
      expect(
        tester.getRect(chip(_heart)).top,
        greaterThanOrEqualTo(media.bottom),
      );
    }
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  group('the row of the list goes to its new height along the change, and '
      'back when the last chip leaves', () {
    final photo = [
      MediaItem(
        id: const MediaItemId('p'),
        descriptor: const ContentDescriptor(
          key: ContentKey.document('p'),
          mimeType: 'image/jpeg',
          size: ContentSize(400, 300),
        ),
        kind: MediaItemKind.photo,
      ),
    ];
    final reactions = MessageReactions(const [ReactionCount(_heart, count: 1)]);

    final round = [MediaItemFixtures.round()];
    for (final (name, content, media, body, heard) in [
      ('a text', 'hello there', const <MediaItem>[], ChatMarkdownBody, null),
      ('a photo', '', photo, MessageMediaBubbleLayout, null),
      ('a caption', 'a caption', photo, MessageMediaBubbleLayout, null),
      ('an emoji', '😀😀', const <MediaItem>[], ChatEmojiBody, null),
      (
        'a sticker',
        StickerMessageBody.of(LottieStickerPack.stickers[2]),
        const <MediaItem>[],
        ChatEmojiBody,
        null,
      ),
      ('a round video', '', round, MessageMediaBubbleLayout, null),
      (
        'a round video with its words open',
        '',
        round,
        MessageMediaBubbleLayout,
        'what was said in it',
      ),
    ])
      for (final sender in ['Ann', 'You'])
        testWidgets('$name of $sender', (tester) async {
          await show(
            tester,
            message(content, media: media, sender: sender),
            heard: heard,
          );
          await tester.pumpAndSettle();
          if (heard != null) {
            expect(find.byType(ChatPlainTextBody), findsOneWidget);
          }
          final bubble = find.byType(MessageBubble);
          double height() => tester.getSize(bubble).height;
          final plain = height();
          final mounted = tester.state(find.byType(body));
          // There before the first chip: what moves it in and out.
          final row = tester.state(find.byType(ReactionChips));

          Future<double> change(MessageReactions? to) async {
            final before = height();
            showReactions(to);
            await tester.pump();
            expect(height(), moreOrLessEquals(before, epsilon: 0.5));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 60));
            final middle = height();
            await tester.pumpAndSettle();
            final after = height();
            expect(
              middle,
              inExclusiveRange(
                before < after ? before : after,
                before < after ? after : before,
              ),
            );
            return after;
          }

          expect(await change(reactions), greaterThan(plain + 20));
          expect(tester.state(find.byType(body)), same(mounted));
          expect(await change(null), plain);
          expect(chip(_heart), findsNothing);
          expect(tester.state(find.byType(body)), same(mounted));
          expect(tester.state(find.byType(ReactionChips)), same(row));
          expect(tester.takeException(), isNull);
        });

    testWidgets(
      'in one frame on a desktop',
      (tester) async {
        await show(tester, message('hello there'));
        await tester.pumpAndSettle();
        showReactions(reactions);
        await tester.pump();
        final height = tester.getSize(find.byType(MessageBubble)).height;
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(MessageBubble)).height, height);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  testWidgets('a burst on a chip changes what it shows at every press and '
      'sends the last set once; the message takes no tap', (tester) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart]);
    cut.value = true;

    var sent = 0;
    server.changes.listen((_) => sent++);
    for (var i = 0; i < 5; i++) {
      await tester.tap(chip(_heart));
      await tester.pump();
      expect(
        bound.reactions.effectiveAt(0).countOf(_heart)!.count,
        [2, 1][i % 2],
      );
    }
    // A small group shows who: the peer, and now the user.
    expect(
      tester
          .widget<ReactionChips>(find.byType(ReactionChips))
          .reactions
          .countOf(_heart)!
          .isMine,
      isTrue,
    );
    expect(
      find.descendant(of: chip(_heart), matching: find.byType(ChatAvatar)),
      findsNWidgets(2),
    );
    expect(tapped, isEmpty);
    expect(sent, 0);

    cut.value = false;
    for (final job in transfers.jobs.toList()) {
      transfers.setState(job.id, const PublishJobState.publishing());
    }
    await heard(tester);
    expect(sent, 1);
    expect(server.reactionsOf(_chat, 0)!.countOf(_heart)!.count, 2);
    await tester.pumpAndSettle();
  });

  testWidgets('a chip pressed on plays in place, one pressed off plays '
      'nothing', (tester) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart]);

    await tester.tap(chip(_heart));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final run = flight.runs.value.single;
    expect(run.picture, isNull);
    expect(run.effect, isNotNull);

    await tester.tap(chip(_heart));
    await tester.pump();
    await tester.pump();
    expect(flight.runs.value, isEmpty);
    await heard(tester);
    await tester.pumpAndSettle();
  });

  testWidgets('while messages are selected a press on a chip is the '
      "message's", (tester) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart]);
    selection.toggle(0);
    await tester.pump();

    await tester.tap(chip(_heart));
    await tester.pump();
    expect(bound.reactions.effectiveAt(0).own, isEmpty);
    expect(selection.isSelectionMode, isFalse);
  });

  testWidgets("a chip's long press opens who chose it, and starts no "
      'selection of the message under it', (tester) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart, _thumb, _thumb]);

    await tester.longPress(chip(_thumb));
    await tester.pumpAndSettle();
    expect(find.byType(ReactorRow), findsNWidgets(2));
    expect(selection.isSelectionMode, isFalse);
    expect(tapped, isEmpty);
    expect(bound.reactions.effectiveAt(0).own, isEmpty);

    await tester.tap(find.byType(ReactorRow).first);
    await tester.pumpAndSettle();
    expect(opened, [ReactionChipPerson.member(UserId(_peer.value + 2))]);
    expect(find.byType(ReactorRow), findsNothing);
  });

  testWidgets("in a selection a chip's long press is the message's", (
    tester,
  ) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart]);
    selection.toggle(0);
    await tester.pump();
    await tester.longPress(chip(_heart));
    await tester.pumpAndSettle();
    expect(find.byType(ReactorsList), findsNothing);
    expect(selection.isSelectionMode, isFalse);
  });

  testWidgets("where nobody may read who reacted, a chip's long press opens "
      'nothing', (tester) async {
    serveChannel();
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart]);
    await tester.longPress(chip(_heart));
    await tester.pumpAndSettle();
    expect(find.byType(ReactorsList), findsNothing);
  });

  Future<void> secondaryClick(WidgetTester tester, Finder at) async {
    await tester.tap(
      at,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a secondary click on a chip opens who chose it, on the message '
      'its menu', (tester) async {
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart, _thumb]);
    await secondaryClick(tester, chip(_heart));
    expect(find.byType(ReactorRow), findsOneWidget);
    expect(clicked, isEmpty);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(ReactorRow), findsNothing);

    await secondaryClick(tester, find.byType(ChatMarkdownBody));
    expect(clicked, [0]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a secondary click on a chip nobody may read opens the '
      "message's menu", (tester) async {
    serveChannel();
    await show(tester, message('hello'));
    await peerChooses(tester, const [_heart, _thumb, _thumb]);
    await secondaryClick(tester, chip(_heart));
    expect(find.byType(ReactorRow), findsNothing);
    expect(clicked, [0]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS])
    testWidgets('the message menu has a row of who reacted: its page opens in '
        'the menu and a person closes it, then opens', (tester) async {
      await show(tester, message('hello'));
      await peerChooses(tester, const [_heart, _thumb, _thumb]);
      final context = tester.element(find.byType(MessageBubble));
      final menu = MessageMenuSession(
        dataSource: source,
        selection: selection,
        reactions: MessageMenuReactions(
          binding: binding,
          recents: () => const [],
        ),
        actions: ChatActions$Fake(),
        onOutcome: (_) {},
        surfaces: MenuSurfaces(),
      );
      Future<void> open() async {
        menu
            .present(
              context,
              ChatMessageMenuRequest(
                gesture: platform == TargetPlatform.macOS
                    ? ChatMessageMenuGesture.secondaryTap
                    : ChatMessageMenuGesture.primaryTap,
                messageId: 0,
                slotGlobal: const Rect.fromLTWH(0, 200, 420, 60),
                tapGlobal: const Offset(140, 230),
              ),
            )
            .ignore();
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.byType(ReactorsMenuRow), findsOneWidget);
      await tester.tap(find.byType(ReactorsMenuRow));
      await tester.pumpAndSettle();
      expect(find.byType(ReactorRow), findsNWidgets(3));
      expectChromeText(tester, within: find.byType(ReactorsMenuPage));
      await tester.tap(find.byType(ReactorRow).first);
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
      expect(find.byType(ReactorsMenuPage), findsNothing);
      expect(menu.isPresenting, isFalse);

      for (var i = 0; i < 3; i++) {
        server.react(
          _chat,
          0,
          user: UserId(_peer.value + i),
          reactions: const [],
        );
      }
      showReactions(null);
      await tester.pumpAndSettle();
      await open();
      expect(menu.isPresenting, isTrue);
      expect(find.byType(ReactorsMenuRow), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));

  testWidgets('a choice in the menu\'s strip shows as a chip at once; the '
      'server refusing it takes it off', (tester) async {
    await show(tester, message('hello'));
    server.script(_chat, ChatServerScript.rejectReaction);
    final actions = ReactingChatActions$Fake(
      MessageReactionChoice(reactions: bound.reactions, flight: flight),
    );
    final menu = MessageMenuSession(
      dataSource: source,
      selection: selection,
      reactions: MessageMenuReactions(
        binding: binding,
        recents: () => const [],
      ),
      actions: actions,
      onOutcome: (_) {},
      surfaces: MenuSurfaces(),
    );
    final opened = menu.present(
      tester.element(find.byType(MessageBubble)),
      const ChatMessageMenuRequest(
        gesture: ChatMessageMenuGesture.primaryTap,
        messageId: 0,
        slotGlobal: Rect.fromLTWH(0, 200, 420, 60),
        tapGlobal: Offset(140, 230),
      ),
    );
    await tester.pumpAndSettle();
    final slot = find.byWidgetPredicate(
      (widget) => widget is MessageMenuReaction && widget.reaction == _heart,
    );
    final rect = tester.getRect(slot);

    cut.value = true;
    await tester.tap(slot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(flight.runs.value.single.picture, isNotNull);
    expect(
      find.descendant(of: chip(_heart), matching: find.byType(ReactionPicture)),
      findsNothing,
      reason: 'the picture is on its way',
    );
    cut.value = false;
    for (final job in transfers.jobs.toList()) {
      transfers.setState(job.id, const PublishJobState.publishing());
    }
    await tester.pumpAndSettle();
    await opened;
    expect(
      actions.origins.single!.center,
      within(distance: 1, from: rect.center),
    );

    await heard(tester);
    await tester.pumpAndSettle();
    expect(chip(_heart), findsNothing, reason: 'refused');

    bound.reactions.react(0, _heart, ReactionTrigger.pick);
    await tester.pump();
    expect(chip(_heart), findsOneWidget);
    await heard(tester);
  });

  group('the quick reaction', () {
    Finder text() => find.byType(MessageBubble);

    Future<void> twice(WidgetTester tester) async {
      await tester.tap(text());
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(text());
      await tester.pump();
    }

    testWidgets('a double press sets it, in place, and the next takes it off; '
        'no menu opens', (tester) async {
      await show(tester, message('hello there'));
      await twice(tester);
      expect(bound.reactions.effectiveAt(0).own, [_thumb]);
      expect(flight.runs.value.single.origin, isNull);
      await heard(tester);
      expect(server.reactionsOf(_chat, 0)!.own, [_thumb]);

      await tester.pump(const Duration(seconds: 3));
      await twice(tester);
      expect(bound.reactions.effectiveAt(0).own, isEmpty);
      await heard(tester);
      await tester.pumpAndSettle();
      expect(tapped, isEmpty);
    });

    testWidgets("replaces the user's other reaction", (tester) async {
      await setting.reaction.set(_heart);
      await show(tester, message('hello there'));
      bound.reactions.react(0, _thumb, ReactionTrigger.pick);
      await tester.pumpAndSettle();
      await twice(tester);
      expect(bound.reactions.effectiveAt(0).own, [_heart]);
      await heard(tester);
      await tester.pumpAndSettle();
    });

    testWidgets('a single press opens the menu 220 ms later', (tester) async {
      await show(tester, message('hello there'));
      await tester.tap(text());
      await tester.pump(const Duration(milliseconds: 219));
      expect(tapped, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tapped, [0]);
    });

    testWidgets('at once when a double press does nothing: the setting, the '
        'distinct limit, an edit', (tester) async {
      await show(tester, message('hello there'));
      await setting.action.set(DoublePressAction.nothing);
      await tester.tap(text());
      expect(tapped, [0]);

      await setting.action.set(DoublePressAction.react);
      busy = true;
      await tester.tap(text());
      expect(tapped, [0, 0]);

      busy = false;
      await peerChooses(tester, [
        for (final emoji in '😀,😁,😂,🤣,😃,😄,😅,😆,😉,😊,😋'.split(','))
          Reaction.emoji(emoji),
      ]);
      expect(quick.isPossibleAt(0), isFalse);
    });

    testWidgets('replies where the user chose it', (tester) async {
      await setting.action.set(DoublePressAction.reply);
      await show(tester, message('hello there'));
      await twice(tester);
      expect(replied, [0]);
      expect(bound.reactions.effectiveAt(0).own, isEmpty);
    });

    testWidgets(
      'the control at the bubble under a pointer reacts, with a flight from '
      'its picture',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        await show(tester, message('hello there'));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(
          tester.getCenter(find.byType(ChatMessageSurfaceBounds)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final picture = find.descendant(
          of: find.byType(CompositedTransformFollower),
          matching: find.byType(ReactionPicture),
        );
        expect(picture, findsWidgets);
        final at = tester.getCenter(picture.first);
        for (var i = 0; i < 3; i++) {
          await mouse.down(at);
          await mouse.up();
        }
        expect(bound.reactions.effectiveAt(0).own, [_thumb]);
        expect(flight.runs.value.single.origin, isNotNull);
        await heard(tester);
        await tester.pumpAndSettle();
      },
    );

    test('is kept on the device', () async {
      final store = FakeKeyValueStore();
      final first = await TestQuickReaction.load(store);
      expect(first.action.value.value, DoublePressAction.react);
      expect(first.reaction.value.value, isNull);
      expect(first.control.value.value, isTrue);
      await first.action.set(DoublePressAction.nothing);
      await first.reaction.set(_heart);
      await first.control.set(false);
      final again = await TestQuickReaction.load(store);
      expect(again.action.value.value, DoublePressAction.nothing);
      expect(again.reaction.value.value, _heart);
      expect(again.control.value.value, isFalse);
    });
  });
}
