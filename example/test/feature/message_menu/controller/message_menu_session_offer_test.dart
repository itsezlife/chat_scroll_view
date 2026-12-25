/// What the message menu's session offers over a request and what a chosen
/// row runs, with nothing on screen; then the one menu a burst of presses
/// opens and the one command a burst of taps on its row runs.
///
/// **Seam:** `MessageMenuSession.offerOf` and `run` over the chat's commands
/// (`ChatActions`) and its delivery; `present` for the bursts.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_ui/chat_ui.dart' show MessageMenuEntry, MessageMenuPolicy;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show PackId;
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/menu_surfaces.dart';
import '../../../support/message_delivery_fake.dart';

const _android = MessageMenuPolicy.android();
const _iOS = MessageMenuPolicy.iOS();
const _desktop = MessageMenuPolicy.desktop();

class _Source extends ChatDataSource {
  _Source() {
    upsertMessages(<IChatMessage>[
      for (final id in [1, 2, 3])
        ChatMessage$User(
          id: id,
          sender: 'User',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: 'hello $id',
        ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

ChatMessageMenuRequest _press(
  int id, {
  ChatMessageMenuGesture gesture = ChatMessageMenuGesture.primaryTap,
  ChatMessageMenuMembership membership = ChatMessageMenuMembership.idle,
  Object? part,
}) => ChatMessageMenuRequest(
  messageId: id,
  slotGlobal: const Rect.fromLTWH(0, 100, 400, 80),
  tapGlobal: const Offset(300, 130),
  gesture: gesture,
  membership: membership,
  inlineHit: part == null
      ? null
      : ChatInlineHit.bodyPart(
          messageId: id,
          partId: part,
          role: ChatBodyPartRole.menu,
          rect: const Rect.fromLTWH(0, 100, 20, 20),
        ),
);

ChatMessageMenuResult _row(String id) => ChatMessageMenuItemResult(id);

void main() {
  late _Source source;
  late ChatSelectionController selection;
  late MessageDelivery$Fake delivery;
  late ChatActions$Fake actions;
  late FakePackSource packs;
  late List<int> logs;
  late List<ChatActionOutcome> outcomes;
  late MessageMenuSession menu;

  setUp(() {
    source = _Source();
    selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.desktop(),
    );
    delivery = MessageDelivery$Fake();
    actions = ChatActions$Fake(delivery: delivery);
    packs = FakePackSource(const []);
    logs = [];
    outcomes = [];
    menu = MessageMenuSession(
      dataSource: source,
      selection: selection,
      actions: actions,
      onOutcome: outcomes.add,
      onLogs: logs.add,
      emojiPacks: MessageEmojiPacks(
        of: (id) => [if (id == 1) const PackId('cats')],
        source: packs,
      ),
      surfaces: MenuSurfaces(),
    );
  });
  tearDown(() {
    packs.dispose();
    delivery.dispose();
    selection.dispose();
    source.dispose();
  });

  test('a gesture that opens no menu on the platform is offered nothing', () {
    expect(menu.offerOf(_press(1), _desktop), isNull);
    expect(menu.offerOf(_press(1), _android), isNotNull);
  });

  test('the host\'s entries close the menu of one message, the packs where '
      'it has any', () {
    expect(menu.offerOf(_press(1), _android)?.entries, [
      MessageMenuEntry.reply,
      MessageMenuEntry.copy,
      MessageMenuEntry.forward,
      MessageMenuEntry.pin,
      MessageMenuEntry.edit,
      MessageMenuEntry.delete,
      MessageMenuEntry.logs,
      MessageMenuEntry.emojiPacks,
    ]);
    expect(
      menu.offerOf(_press(2), _android)?.entries,
      isNot(contains(MessageMenuEntry.emojiPacks)),
    );
  });

  test('a message that failed is offered its retry, from the badge alone on '
      'iOS', () async {
    delivery.show(2, DeliveryGlyph.notSent);
    const badge = FailedBadgePart(2, pointerKind: PointerDeviceKind.touch);

    final offer = menu.offerOf(_press(2, part: badge), _iOS);

    expect(offer?.entries, [
      MessageMenuEntry.retry,
      MessageMenuEntry.deleteUnsent,
      MessageMenuEntry.logs,
    ]);
    expect(offer?.strip.reactions, isEmpty);
    expect(
      menu.offerOf(_press(2), _iOS)?.entries,
      isNot(contains(MessageMenuEntry.retry)),
    );
  });

  test('over a selection the rows act on the messages selected as the menu '
      'opened', () async {
    selection.replaceSelectedIds({2, 3});
    final offer = menu.offerOf(
      _press(
        2,
        gesture: ChatMessageMenuGesture.secondaryTap,
        membership: ChatMessageMenuMembership.uponSelected,
      ),
      _desktop,
    )!;

    selection.clear();
    await menu.run(offer, _row(MessageMenuActionId.delete));

    expect(actions.heard, ['delete 2 3']);
    expect(outcomes, hasLength(1));
  });

  test('a chosen row tells what its command came to', () async {
    final offer = menu.offerOf(_press(1), _android)!;

    await menu.run(offer, _row(MessageMenuActionId.emojiPacks));
    await menu.run(offer, _row(MessageMenuActionId.reply));

    expect(outcomes, [
      isA<ChatActionOutcome$OpensEmojiPacks>().having(
        (outcome) => outcome.packs,
        'packs',
        [const PackId('cats')],
      ),
      isA<ChatActionOutcome$NotBuilt>(),
    ]);
  });

  test("the menu's own rows run no command", () async {
    final offer = menu.offerOf(_press(3), _android)!;

    await menu.run(offer, _row(MessageMenuActionId.messageLogs));
    await menu.run(offer, _row(MessageMenuActionId.select));

    expect(logs, [3]);
    expect(selection.selectedIds, {3});
    expect(actions.heard, isEmpty);
    expect(outcomes, isEmpty);
  });

  testWidgets('a burst of presses opens one menu, and a burst of taps on a '
      'row runs it once', (tester) async {
    late BuildContext page;
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    for (var i = 0; i < 3; i++) {
      menu.present(page, _press(1)).ignore();
    }
    await tester.pumpAndSettle();
    expect(find.text('Forward'), findsOneWidget);

    final row = tester.getCenter(find.text('Forward'));
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(row);
    }
    await tester.pumpAndSettle();

    expect(actions.heard, ['forward 1']);
    expect(menu.isPresenting, isFalse);
  });
}
