/// The demo's presence end to end without a backend: its peers drive the
/// chat header's subtitle and the chat list row, the device's own status
/// follows the app's lifecycle, the composer's typing is throttled, and the
/// last seen privacy changes what the peers see.
///
/// **Seam:** `PresenceSource$Fake` over an in-memory `ChatServer$Fake` and its
/// update log, read through `Presence` / `AccountPresence`, on a clock the
/// test moves with the fake timers.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListRow;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy_publisher.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_presence_feed.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_presence_subtitle.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

const _peer = UserId(SeedPerson.firstId);
const _direct = ChatId('ada');
const _group = ChatId('design');
const _ada = SeedPerson(_peer, 'Ada Lovelace');
const _anna = SeedPerson(UserId(501), 'Anna');
const _boris = SeedPerson(UserId(502), 'Boris');

ChatMessage$User _newest(String body) => ChatMessage$User(
  id: 9,
  sender: 'Ada',
  createdAt: DateTime.utc(2025),
  updatedAt: DateTime.utc(2025),
  content: body,
);

/// The demo account of one direct chat and one group, on a clock the test
/// moves ([advance]).
final class _Rig {
  _Rig._(this.server, this.log, this.demo);

  static DateTime clock = DateTime(2026, 6, 1, 12);

  static Future<_Rig> create() async {
    clock = DateTime(2026, 6, 1, 12);
    final server = ChatServer$Fake(
      seed: TestAccount.of(
        shipped: 10,
        people: const [_ada, _anna, _boris],
        const [
          SeedChat(
            id: _direct,
            title: 'Ada',
            kind: ChatDeliveryKind.privateChat,
            actors: [_peer],
          ),
          SeedChat(
            id: _group,
            title: 'Design',
            kind: ChatDeliveryKind.group,
            actors: [UserId(501), UserId(502)],
            memberCount: 45,
          ),
        ],
        newest: {_direct: _newest('hi'), _group: _newest('hello')},
      ),
      peerDelay: Duration.zero,
    );
    final log = await SyncSource$Fake.load(
      server: server,
      describe: BundledPacks.describe,
    );
    final demo = PresenceSource$Fake(
      log: log,
      server: server,
      now: () => clock,
    );
    return _Rig._(server, log, demo);
  }

  final ChatServer$Fake server;
  final SyncSource$Fake log;
  final PresenceSource$Fake demo;
  AccountPresence? _account;

  ChatSummary summaryOf(CachedChatId chat) => ChatSummary(
    chat: chat,
    title: chat == _direct ? 'Ada' : 'Design',
    kind: chat == _direct ? ChatKind.direct : ChatKind.group,
    peer: chat == _direct ? _peer : null,
  );

  AccountPresence account() => _account ??= AccountPresence(
    source: demo,
    self: TestAccount.me.id,
    policy: PresencePolicy.android,
    summaryOf: summaryOf,
    senderOf: (_, _) => null,
    now: () => clock,
  )..start();

  /// Ends the test's timers before the binding checks for them.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    dispose();
    await tester.pump();
  }

  void dispose() {
    _account?.dispose();
    demo.dispose();
    log.dispose();
    server.dispose();
  }
}

Future<void> _advance(WidgetTester tester, Duration by) async {
  const step = Duration(milliseconds: 100);
  var left = by;
  while (left > Duration.zero) {
    final next = left < step ? left : step;
    _Rig.clock = _Rig.clock.add(next);
    await tester.pump(next);
    left -= next;
  }
}

Widget _host(Widget child) => ChromeThemeScope(
  palette: const ChromePalette.light(),
  child: ChromeStringsScope(
    strings: ChromeStringsPresets.english,
    child: MaterialApp(
      home: ChromeTextRoot(
        child: MediaQuery(
          data: const MediaQueryData(alwaysUse24HourFormat: true),
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  ),
);

final _online = ValueNotifier(ConnectionStatus.online);

void main() {
  testWidgets('the header: a typing peer replaces the status, which comes '
      'back when the typing ends', (tester) async {
    final rig = await _Rig.create();
    final account = rig.account();
    await tester.pumpWidget(
      _host(
        ChatPresenceSubtitle(
          presence: account.presence,
          chat: _direct,
          kind: ChatKind.direct,
          peer: _peer,
          connection: _online,
          now: () => _Rig.clock,
        ),
      ),
    );
    await _advance(tester, const Duration(milliseconds: 500));
    expect(find.text('online'), findsOneWidget);

    rig.demo.peersAct(_direct, SendActionKind.typing);
    await tester.pump();
    expect(find.text('typing'), findsOneWidget);
    expect(find.byType(SendActionIndicator), findsOneWidget);

    // The action's life ends: the status line is back.
    await _advance(tester, const Duration(seconds: 6));
    expect(find.text('typing'), findsNothing);
    expect(find.text('online'), findsOneWidget);

    rig.demo.peerOffline(_peer, ago: const Duration(days: 1));
    await tester.pump();
    expect(find.textContaining('last seen yesterday at 12:'), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatPresenceSubtitle));
    await rig.finish(tester);
  });

  testWidgets('a peer types before it posts; the message ends the typing', (
    tester,
  ) async {
    final rig = await _Rig.create();
    final account = rig.account();
    final activity = account.presence.activityOf(_direct);
    rig.demo.typeThenPost(_direct, 'A short reply');
    await tester.pump();
    expect(activity.value.actions.single.kind, SendActionKind.typing);
    expect(rig.server.isOpen(_direct), isFalse);
    await _advance(
      tester,
      PresenceSource$Fake.typingLeadOf('A short reply'.length),
    );
    final posted = rig.server.history(_direct).single;
    expect(posted.body, 'A short reply');
    // The host hears every committed incoming message.
    account.presence.heardMessage(_direct, posted.senderId!);
    expect(activity.value.isEmpty, isTrue);
    await rig.finish(tester);
  });

  Widget header(_Rig rig, CachedChatId chat) => _host(
    ChatPresenceSubtitle(
      presence: rig.account().presence,
      chat: chat,
      kind: chat == _group ? ChatKind.group : ChatKind.direct,
      peer: chat == _group ? null : _peer,
      connection: _online,
      fallback: chat == _group ? 'a group' : null,
      now: () => _Rig.clock,
    ),
  );

  testWidgets('a slow server: the header says what it knows without it, then '
      'the answer', (tester) async {
    final rig = await _Rig.create();
    rig.server.requests.latency = const Duration(seconds: 3);

    await tester.pumpWidget(header(rig, _group));
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('a group'), findsOneWidget);
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('45 members'), findsOneWidget);

    await tester.pumpWidget(header(rig, _direct));
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('online'), findsNothing);
    expect(find.textContaining('last seen'), findsNothing);
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('online'), findsOneWidget);
    await rig.finish(tester);
  });

  testWidgets('a refused member count leaves what the header knows, and is '
      'asked for again at the next poll', (tester) async {
    final rig = await _Rig.create();
    final requests = rig.server.requests;
    requests.refusals[ChatServerRequest.chatOnline] = 'not_now';

    await tester.pumpWidget(header(rig, _group));
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('a group'), findsOneWidget);
    expect(tester.takeException(), isNull);

    requests.refusals.clear();
    await _advance(tester, PresencePolicy.android.groupOnlinePoll);
    expect(find.textContaining('45 members'), findsOneWidget);

    // Refused once it was known: the last answer stays.
    requests.refusals[ChatServerRequest.chatOnline] = 'not_now';
    await _advance(tester, PresencePolicy.android.groupOnlinePoll);
    expect(find.textContaining('45 members'), findsOneWidget);
    await rig.finish(tester);
  });

  testWidgets('a refused status shows none, and is asked for again when the '
      'chat is next shown', (tester) async {
    final rig = await _Rig.create();
    final requests = rig.server.requests;
    requests.refusals[ChatServerRequest.statuses] = 'not_now';

    await tester.pumpWidget(header(rig, _direct));
    await _advance(tester, const Duration(seconds: 2));
    expect(find.text('online'), findsNothing);
    expect(find.textContaining('last seen'), findsNothing);
    expect(tester.takeException(), isNull);

    requests.refusals.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(header(rig, _direct));
    await _advance(tester, const Duration(seconds: 1));
    expect(find.text('online'), findsOneWidget);
    await rig.finish(tester);
  });

  testWidgets('a group: two typers by name, and "N members, M online" '
      'polled while open', (tester) async {
    final rig = await _Rig.create();
    final account = rig.account();
    await tester.pumpWidget(
      _host(
        ChatPresenceSubtitle(
          presence: account.presence,
          chat: _group,
          kind: ChatKind.group,
          connection: _online,
          fallback: 'loading',
          now: () => _Rig.clock,
        ),
      ),
    );
    await _advance(tester, const Duration(seconds: 2));
    // Asked as the chat opened: Anna alone is online, which reads as the
    // members alone.
    expect(find.text('45 members'), findsOneWidget);

    rig.demo.peersAct(_group, SendActionKind.typing, count: 2);
    await tester.pump();
    expect(find.text('Anna, Boris are typing'), findsOneWidget);
    rig.demo.peersStop(_group);
    await tester.pump();

    rig.demo.peerOnline(_boris.id);
    // The count is asked again at the preset's poll: Anna, Boris and the
    // user, online since a second after the start.
    await _advance(tester, PresencePolicy.android.groupOnlinePoll);
    expect(find.text('45 members, 3 online'), findsOneWidget);
    await rig.finish(tester);
  });

  testWidgets('the list row: the action in the preview and the online dot', (
    tester,
  ) async {
    final rig = await _Rig.create();
    final account = rig.account();
    final summary = rig.summaryOf(_direct);
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 400,
          height: 80,
          child: ChatListPresenceRow(
            presence: account.chatList,
            chat: summary,
            builder: (context, {required activity, required online}) =>
                ChatListRowCell(
                  row: ChatListRow.of(summary),
                  now: _Rig.clock,
                  activity: activity,
                  online: online,
                ),
          ),
        ),
      ),
    );
    await _advance(tester, const Duration(milliseconds: 500));
    final dot = tester.widget<ChatListOnlineDot>(
      find.byType(ChatListOnlineDot),
    );
    expect(dot.online, isTrue);

    rig.demo.peersAct(_direct, SendActionKind.uploadingPhoto);
    await _advance(tester, const Duration(milliseconds: 300));
    expect(find.text('sending a photo'), findsOneWidget);

    rig.demo.peerOffline(_peer);
    await _advance(tester, const Duration(milliseconds: 300));
    expect(
      tester.widget<ChatListOnlineDot>(find.byType(ChatListOnlineDot)).online,
      isFalse,
    );
    await rig.finish(tester);
  });

  testWidgets('own status: online a second after shown, offline two '
      'seconds after hidden', (tester) async {
    final rig = await _Rig.create();
    rig.account();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await _advance(tester, const Duration(milliseconds: 900));
    expect(rig.demo.ownStatus.value, isNull);
    await _advance(tester, const Duration(milliseconds: 200));
    expect(rig.demo.ownStatus.value, isA<UserStatus$Online>());
    expect(rig.demo.heartbeats, 1);

    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await _advance(tester, const Duration(milliseconds: 1900));
    expect(rig.demo.ownStatus.value, isA<UserStatus$Online>());
    await _advance(tester, const Duration(milliseconds: 200));
    expect(rig.demo.ownStatus.value, isA<UserStatus$Offline>());
    expect(rig.demo.heartbeats, 2);
    await rig.finish(tester);
  });

  testWidgets('the composer: a burst of typing sends one action a window, '
      'none while editing', (tester) async {
    final rig = await _Rig.create();
    final account = rig.account();
    // The peer's status is known (online): it is not a quiet peer.
    final unwatch = account.presence.watchUsers([_peer]);
    addTearDown(unwatch);
    await _advance(tester, const Duration(milliseconds: 1100));
    final text = ValueNotifier('');
    final editing = ValueNotifier<Object?>(null);
    addTearDown(text.dispose);
    addTearDown(editing.dispose);
    final feed = ChatPresenceFeed(
      presence: account,
      chat: _direct,
      text: text,
      hasText: () => text.value.isNotEmpty,
      editing: editing,
    );
    for (var i = 0; i < 20; i++) {
      text.value += 'a';
      await _advance(tester, const Duration(milliseconds: 50));
    }
    expect(rig.demo.sentActions.map((sent) => sent.kind), [
      SendActionKind.typing,
    ]);
    await _advance(tester, const Duration(seconds: 5));
    text.value += 'b';
    await tester.pump();
    expect(rig.demo.sentActions, hasLength(2));

    editing.value = 'message 4';
    await _advance(tester, const Duration(seconds: 6));
    text.value += 'c';
    await tester.pump();
    expect(rig.demo.sentActions, hasLength(2));
    feed.dispose();
    await rig.finish(tester);
  });

  testWidgets('privacy: nobody shows the peers a bucket, everybody the '
      'exact status', (tester) async {
    final rig = await _Rig.create();
    rig.account();
    final setting = await LastSeenPrivacy.setting.load(FakeKeyValueStore());
    addTearDown(setting.dispose);
    final publisher = LastSeenPrivacyPublisher(
      setting.value,
      rig.demo.setPrivacy,
    );
    await _advance(tester, const Duration(seconds: 2));
    expect(rig.demo.seenByPeers, isA<UserStatus$Online>());

    await setting.set(LastSeenPrivacy.nobody);
    expect(rig.demo.privacy.value, LastSeenPrivacy.nobody);
    expect(rig.demo.seenByPeers, const UserStatus.recently());

    await setting.set(LastSeenPrivacy.everybody);
    expect(rig.demo.seenByPeers, isA<UserStatus$Online>());

    publisher.dispose();
    await setting.set(LastSeenPrivacy.nobody);
    expect(rig.demo.privacy.value, LastSeenPrivacy.everybody);
    await rig.finish(tester);
  });

  test('the privacy setting is kept across launches', () async {
    final store = FakeKeyValueStore();
    final first = await LastSeenPrivacy.setting.load(store);
    await first.set(LastSeenPrivacy.nobody);
    first.dispose();
    final second = await LastSeenPrivacy.setting.load(store);
    expect(second.value.value, LastSeenPrivacy.nobody);
    second.dispose();
  });
}
