/// One chat's capabilities as the demo host resolves them: each demo chat's
/// rights, the one signal with its diagnostics, the denial feedback that
/// becomes a bulletin, slow mode's sends and the lift of an unlockable ban.
///
/// **Seams:** [ChatServerRights.of] and [ChatCapabilitiesBinding] (its
/// `capabilities`, `feedback`, `send`, `accessAction`), with a
/// [BulletinController] standing for the screen's bulletin host.
library;

import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/seed_capabilities.dart';
import '../../../support/test_l10n.dart';

final _now = DateTime(2026, 11, 27, 12);
final _strings = ChatDenialStrings.of(TestL10n.en);

void main() {
  group('each demo chat kind yields its capabilities', () {
    test('a member may do everything within the backend limits', () {
      final value = SeedCapabilities.of(ChatServerRights.member, _now);
      expect(
        value,
        const ChatCapabilities(
          limits: ChatLimits(
            messageLength: AppConfig.defaultMessageLengthMax,
            fileSize: 2000 * 1024 * 1024,
          ),
          editing: EditingCapabilities.unrestricted,
        ),
      );
    });

    test('the message limit is the one the backend is configured with', () {
      for (final rights in ChatServerRights.values) {
        final value = SeedCapabilities.of(rights, _now, messageLength: 100);
        expect(value.limits.messageLength, 100, reason: '$rights');
      }
    });

    test('a read-only channel replaces the input row', () {
      final value = SeedCapabilities.of(ChatServerRights.readOnly, _now);
      expect(value.writeAccess, const WriteAccess.readOnly());
      expect(value.sending, const SendingCapabilities());
    });

    test('a group with a ban denies kinds with their reasons, and stickers '
        'until a boost', () {
      final value = SeedCapabilities.of(ChatServerRights.banned, _now);
      final media = value.sending.media;
      final tomorrow = _now.add(const Duration(days: 1));
      expect(value.writeAccess, const WriteAccess.canWrite());
      expect(value.sending.text, const Capability.allowed());
      expect(
        media.reasonFor(MediaKind.photo),
        DenialReason.restricted(until: tomorrow),
      );
      expect(
        media.reasonFor(MediaKind.video),
        DenialReason.restricted(until: tomorrow),
      );
      expect(media.reasonFor(MediaKind.file), const DenialReason.everyone());
      expect(
        media.reasonFor(MediaKind.animation),
        const DenialReason.everyone(),
      );
      expect(media.reasonFor(MediaKind.voice), const DenialReason.restricted());
      expect(media.reasonFor(MediaKind.audio), isNull);
      expect(media.reasonFor(MediaKind.roundVideo), isNull);
      expect(
        value.sending.stickers,
        const Capability.denied(DenialReason.unlockable('boost')),
      );
    });

    test('a slow-mode group sends once every 30 s, free to send now', () {
      final value = SeedCapabilities.of(ChatServerRights.slowMode, _now);
      expect(
        value.slowMode,
        const SlowMode.active(interval: Duration(seconds: 30)),
      );
      expect(value.slowMode.canSendAt(_now), isTrue);
    });

    test('every chat lets every message be edited, which is not what a chat '
        'has by default', () {
      for (final rights in ChatServerRights.values) {
        expect(
          SeedCapabilities.of(rights, _now).editing,
          EditingCapabilities.unrestricted,
          reason: '$rights',
        );
      }
      expect(
        const ChatCapabilities().editing,
        isNot(EditingCapabilities.unrestricted),
      );
    });

    test('every value keeps the rules of a chat capabilities value', () {
      for (final rights in ChatServerRights.values) {
        expect(
          SeedCapabilities.of(rights, _now).brokenRules,
          isEmpty,
          reason: '$rights',
        );
      }
    });
  });

  test('a message that cannot be edited is told by what keeps it, in a '
      'sentence of its own', () {
    for (final strings in [
      ChatDenialStrings.of(TestL10n.en),
      ChatDenialStrings.of(TestL10n.ru),
    ]) {
      final texts = {
        for (final obstacle in EditObstacle.values)
          strings.text(
            CapabilityAction.editMedia,
            DenialReason.notEditable(obstacle),
            now: _now,
          ),
      };
      expect(texts, hasLength(EditObstacle.values.length));
      expect(texts, isNot(contains('')));
    }
    expect(
      _strings.text(
        CapabilityAction.editMedia,
        const DenialReason.notEditable(EditObstacle.notDownloaded),
        now: _now,
      ),
      'Download the file first.',
    );
  });

  group('the host', () {
    late RecordingDiagnostics diagnostics;
    late BulletinController bulletins;
    late DateTime now;
    late List<Bulletin> shown;

    ChatCapabilitiesBinding host(ChatServerRights rights, {bool hint = true}) {
      final made = ChatCapabilitiesBinding(
        initial: SeedCapabilities.of(rights, now),
        chatId: const ChatId('chat-7'),
        bulletins: BulletinSurfaces()..register(bulletins),
        strings: () => _strings,
        hintBulletins: hint,
        now: () => now,
      );
      addTearDown(made.dispose);
      return made;
    }

    setUp(() {
      diagnostics = RecordingDiagnostics.install();
      now = _now;
      bulletins = BulletinController();
      addTearDown(bulletins.dispose);
      shown = [];
      bulletins.current.addListener(() {
        if (bulletins.current.value case final handle?) {
          shown.add(handle.bulletin);
        }
      });
    });

    test('takes the rights the server changed: what was lifted here is the '
        "server's again, the wait of slow mode and the reactions stay", () {
      final chat = host(ChatServerRights.slowMode)
        ..followSendInFlight(ValueNotifier(true));
      const reactions = ReactionCapabilities(
        canReact: Capability.denied(DenialReason.everyone()),
      );
      chat
        ..startInterval()
        ..update((value) => value.copyWith(reactions: reactions));
      final waits = now.add(const Duration(seconds: 30));

      chat.takeRights(
        SeedCapabilities.of(ChatServerRights.banned, now).copyWith(
          slowMode: const SlowMode.active(interval: Duration(minutes: 1)),
        ),
      );
      expect(
        chat.value.slowMode,
        SlowMode.active(
          interval: const Duration(minutes: 1),
          nextSendAt: waits,
          pending: true,
        ),
      );
      expect(chat.value.reactions, reactions);
      expect(chat.value.sending.stickers, isNot(const Capability.allowed()));

      chat.lift('boost');
      expect(chat.value.sending.stickers, const Capability.allowed());
      final banned = SeedCapabilities.of(ChatServerRights.banned, now);
      chat.takeRights(banned);
      expect(chat.value, banned.copyWith(reactions: reactions));
    });

    test('reports each change of the value under the chat id, with no '
        'user content', () {
      final chat = host(ChatServerRights.member);
      void listener() {}
      chat.capabilities.addListener(listener);
      addTearDown(() => chat.capabilities.removeListener(listener));

      chat.update((c) => c.copyWith(writeAccess: const WriteAccess.readOnly()));

      expect(diagnostics.whereOp(CapabilitiesOp.valueChanged), [
        isChatEvent(
          level: ChatEventLevel.debug,
          category: ChatEventCategory.capabilities,
          correlation: const ChatCorrelation(chatId: 'chat-7'),
          fields: allOf(
            containsPair('groups', 'writeAccess'),
            containsPair('writeAccess', 'readOnly'),
          ),
        ),
      ]);
    });

    test('words a denial in place from its strings', () {
      final chat = host(ChatServerRights.readOnly);
      expect(
        chat.feedback.denialText(
          CapabilityAction.sendText,
          const DenialReason.noWriteAccess(WriteAccess.readOnly()),
        ),
        _strings.readOnly,
      );
      expect(
        chat.feedback.denialText(
          CapabilityAction.sendPhoto,
          DenialReason.restricted(until: DateTime(2026, 11, 28, 9, 5)),
        ),
        'The admins of this chat have restricted you from sending photos '
        'until 28.11 09:05.',
      );
      expect(
        chat.feedback.denialText(
          CapabilityAction.sendNow,
          DenialReason.restricted(until: _now.add(const Duration(seconds: 75))),
        ),
        'Slow mode is on. You can send again in 1:15.',
      );
    });

    test('shows every attempt as a bulletin, one per attempt, and reports '
        'it', () {
      final chat = host(ChatServerRights.banned);
      for (var i = 0; i < 3; i++) {
        chat.feedback.onDenied(
          CapabilityAction.sendFile,
          const DenialReason.everyone(),
          consumer: CapabilityConsumer.picker,
          correlation: const ChatCorrelation(chatId: 'chat-7'),
        );
      }

      expect(shown, hasLength(3));
      expect(
        shown.first.message,
        'The admins of this chat have turned off sending files.',
      );
      expect(shown.first.action, isNull);
      expect(diagnostics.whereOp(CapabilitiesOp.denied), hasLength(3));
    });

    test('a hint on the touch families, a toast elsewhere', () {
      host(ChatServerRights.banned).feedback.onDenied(
        CapabilityAction.sendVoice,
        const DenialReason.restricted(),
        consumer: CapabilityConsumer.composer,
      );
      host(ChatServerRights.banned, hint: false).feedback.onDenied(
        CapabilityAction.sendVoice,
        const DenialReason.restricted(),
        consumer: CapabilityConsumer.composer,
      );

      expect(
        shown[0].duration,
        const BulletinDuration.exactly(ChromeHintTiming.controlHint),
      );
      expect(shown[1].duration, isNull);
    });

    test('an unlockable denial offers the lift, which lifts what that kind '
        'unlocks', () {
      final chat = host(ChatServerRights.banned);
      chat.feedback.onDenied(
        CapabilityAction.sendSticker,
        const DenialReason.unlockable('boost'),
        consumer: CapabilityConsumer.panel,
      );

      final action = shown.single.action;
      expect(action, isA<BulletinAction$Button>());
      (action! as BulletinAction$Button).onPressed();

      expect(chat.value.sending.stickers, const Capability.allowed());
      // A ban that is not the boost's stays.
      expect(
        chat.value.sending.media.reasonFor(MediaKind.file),
        const DenialReason.everyone(),
      );
    });

    test("the restriction bar's action lifts an unlockable ban; other bars "
        'have none', () {
      final chat = host(ChatServerRights.member);
      const banned = WriteAccess.restricted(DenialReason.unlockable('boost'));
      chat.update((c) => c.copyWith(writeAccess: banned));

      final action = chat.accessAction(banned);
      expect(action?.label, 'Boost to lift');
      action!.onTap();
      action.onTap();
      expect(chat.value.writeAccess, const WriteAccess.canWrite());

      expect(chat.accessAction(const WriteAccess.readOnly()), isNull);
      expect(
        chat.accessAction(
          const WriteAccess.restricted(DenialReason.restricted()),
        ),
        isNull,
      );
    });

    test('a send in slow mode is pending until it lands, and the next send '
        'waits an interval from it', () async {
      final chat = host(ChatServerRights.slowMode);
      SlowMode? during;
      await chat.send(() async => during = chat.value.slowMode);

      expect(
        during,
        SlowMode.active(
          interval: const Duration(seconds: 30),
          nextSendAt: _now.add(const Duration(seconds: 30)),
          pending: true,
        ),
      );
      expect(
        chat.value.slowMode,
        isA<SlowMode$Active>().having((s) => s.pending, 'pending', isFalse),
      );
      expect(chat.value.slowMode.canSendAt(_now), isFalse);
      expect(
        chat.value.slowMode.canSendAt(_now.add(const Duration(seconds: 30))),
        isTrue,
      );
    });

    test('a send outside slow mode leaves the value alone', () async {
      final chat = host(ChatServerRights.member);
      final before = chat.value;
      var sent = false;
      await chat.send(() async => sent = true);
      expect(sent, isTrue);
      expect(chat.value, same(before));
    });

    test("a send through the outbox starts the wait, and the outbox's send "
        'in flight is the pending send', () {
      final chat = host(ChatServerRights.slowMode);
      final inFlight = ValueNotifier(false);
      addTearDown(inFlight.dispose);
      chat.followSendInFlight(inFlight);

      chat.startInterval();
      inFlight.value = true;

      expect(
        chat.value.slowMode,
        SlowMode.active(
          interval: const Duration(seconds: 30),
          nextSendAt: _now.add(const Duration(seconds: 30)),
          pending: true,
        ),
      );
      inFlight.value = false;
      expect(
        chat.value.slowMode,
        isA<SlowMode$Active>().having((s) => s.pending, 'pending', isFalse),
      );
    });

    test('outside slow mode the send in flight changes nothing', () {
      final chat = host(ChatServerRights.member);
      final before = chat.value;
      final inFlight = ValueNotifier(false);
      addTearDown(inFlight.dispose);
      chat
        ..followSendInFlight(inFlight)
        ..startInterval();
      inFlight.value = true;

      expect(chat.value, same(before));
    });
  });

  group("the reaction rights are the server's", () {
    ChatCapabilitiesBinding host(ChatServerRights rights) {
      final chat = ChatCapabilitiesBinding(
        chatId: const ChatId('c'),
        initial: SeedCapabilities.of(rights, _now),
        bulletins: BulletinSurfaces(),
        strings: () => _strings,
        now: () => _now,
      );
      addTearDown(chat.dispose);
      return chat;
    }

    const off = ReactionCapabilities(reactionsMode: ReactionsMode.none());

    test(
      'read as the chat opens and again when asked, once at a time',
      () async {
        final chat = host(ChatServerRights.member);
        final answers = <Completer<ReactionCapabilities>>[];
        chat.followReactionRights(() {
          final answer = Completer<ReactionCapabilities>();
          answers.add(answer);
          return answer.future;
        });
        final again = chat.refreshReactionRights();
        expect(answers, hasLength(1));
        answers.single.complete(off);
        await again;
        await pumpEventQueue();
        expect(chat.value.reactions, off);

        final next = chat.refreshReactionRights();
        answers.last.complete(const ReactionCapabilities());
        await next;
        expect(chat.value.reactions, const ReactionCapabilities());
      },
    );

    test('kept when the read fails, and when they changed meanwhile', () async {
      final diagnostics = RecordingDiagnostics.install();
      final chat = host(ChatServerRights.member);
      for (final (error, level) in <(Exception, ChatEventLevel)>[
        (const ReactionsUnreachable(), ChatEventLevel.info),
        (const FormatException('not the rules'), ChatEventLevel.warning),
      ]) {
        chat.followReactionRights(() => throw error);
        await pumpEventQueue();
        expect(chat.value.reactions, const ReactionCapabilities());
        expect(diagnostics.whereOp(ChatReactionRightsOp.readFailed), [
          isChatEvent(
            level: level,
            correlation: const ChatCorrelation(chatId: 'c'),
            error: error,
          ),
        ]);
        diagnostics.clear();
      }

      final late = Completer<ReactionCapabilities>();
      chat.followReactionRights(() => late.future);
      const mine = ReactionCapabilities(ownReactionsMax: 3);
      chat.update((value) => value.copyWith(reactions: mine));
      late.complete(off);
      await pumpEventQueue();
      expect(chat.value.reactions, mine);
    });

    test('every refusal of a reaction has words of its own', () {
      for (final strings in [
        ChatDenialStrings.of(TestL10n.en),
        ChatDenialStrings.of(TestL10n.ru),
      ]) {
        expect({
          for (final denial in ReactionDenial.values)
            strings.text(
              CapabilityAction.react,
              DenialReason.reaction(denial),
              now: _now,
            ),
        }, hasLength(ReactionDenial.values.length));
      }
    });
  });
}
