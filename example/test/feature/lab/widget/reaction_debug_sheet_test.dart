import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/reaction_peers.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/reaction_debug_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_l10n.dart';

void main() {
  const chat = ChatId('c1');
  final order = const AppReactionSet().order;
  late ChatCapabilitiesBinding rights;
  late ChatServer$Fake server;
  late SyncSource$Fake log;
  late ReactionPeers peers;
  late int refused;

  ReactionCapabilities reactions() => rights.value.reactions;

  Future<void> open(WidgetTester tester) async {
    refused = 0;
    rights = ChatCapabilitiesBinding(
      chatId: chat,
      initial: SeedRights.member.resolve(
        DateTime(2026),
        messageLength: AppConfig.defaultMessageLengthMax,
      ),
      strings: () => ChatDenialStrings.of(TestL10n.en),
      bulletins: BulletinSurfaces(),
    );
    server = ChatServer$Fake(
      seed: TestAccount.of(shipped: 3, const [
        SeedChat(id: chat, title: chat, kind: ChatDeliveryKind.group),
      ]),
      peerDelay: Duration.zero,
    );
    log = (await tester.runAsync(
      () => SyncSource$Fake.load(
        server: server,
        latency: Duration.zero,
        describe: BundledPacks.describe,
      ),
    ))!;
    peers = ReactionPeers(
      log: log,
      chatId: chat,
      recent: () => const [(id: 2, own: true)],
      reactions: order,
    );
    addTearDown(() {
      peers.dispose();
      log.dispose();
      server.dispose();
      rights.dispose();
    });
    tester.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => ReactionDebugSheet.show(
                  context,
                  rights: rights,
                  order: order,
                  peers: peers,
                  onRefuseNext: () => refused++,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('reads the chrome face', (tester) async {
    await open(tester);
    expectChromeText(tester, within: find.byType(ReactionDebugSheet));
  });

  testWidgets('a peer reacts, the message fills up to the chat\'s limit, the '
      'next reaction is refused', (tester) async {
    await open(tester);
    int kinds() => server.reactionsOf(chat, 2)?.counts.length ?? 0;

    await press(tester, ReactionDebugSheet.ownKey);
    expect(kinds(), 1);
    await press(tester, ReactionDebugSheet.fillKey);
    expect(kinds(), reactions().distinctReactionsMax);
    await press(tester, ReactionDebugSheet.refuseKey);
    expect(refused, 1);
  });

  testWidgets('the peers play until switched off', (tester) async {
    await open(tester);
    await press(tester, ReactionDebugSheet.playKey);
    expect(peers.running.value, isTrue);
    await press(tester, ReactionDebugSheet.playKey);
    expect(peers.running.value, isFalse);
  });

  testWidgets('the mode, the custom reactions and the limit switch', (
    tester,
  ) async {
    await open(tester);
    for (final (choice, matcher) in [
      (ReactionsModeChoice.short, ReactionsMode.list(order.take(3).toList())),
      (ReactionsModeChoice.long, ReactionsMode.list(order.take(20).toList())),
      (ReactionsModeChoice.none, const ReactionsMode.none()),
      (ReactionsModeChoice.all, const ReactionsMode.all()),
    ]) {
      await press(tester, ReactionDebugSheet.modeKey(choice));
      expect(reactions().reactionsMode, matcher);
    }

    await press(tester, ReactionDebugSheet.rightKey);
    expect(reactions().canReact.isAllowed, isFalse);
    await press(tester, ReactionDebugSheet.rightKey);
    expect(reactions().canReact.isAllowed, isTrue);

    final custom = reactions().customReactions.isAllowed;
    await press(tester, ReactionDebugSheet.customKey);
    expect(reactions().customReactions.isAllowed, !custom);

    await press(tester, ReactionDebugSheet.ownLimitKey);
    expect(reactions().ownReactionsMax, 3);
    await press(tester, ReactionDebugSheet.ownLimitKey);
    expect(reactions().ownReactionsMax, ReactionLimits.defaultOwn);
  });
}
