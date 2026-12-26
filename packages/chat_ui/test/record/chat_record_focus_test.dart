/// The text field's focus and the keyboard through a recording: every way it
/// begins and ends, on every platform.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_rig.dart';

/// A text field with an on-screen keyboard, that writes down what it is told.
final class _Input implements ChatRecordInput {
  @override
  bool hasFocus = false;
  @override
  bool isKeyboardUp = false;
  @override
  bool dropsText = false;
  int shown = 0;

  @override
  void takeFocus({required bool raisesKeyboard}) {
    hasFocus = true;
    if (raisesKeyboard) isKeyboardUp = true;
  }

  @override
  void releaseFocus() {
    hasFocus = false;
    isKeyboardUp = false;
  }

  @override
  void showKeyboard() {
    shown++;
    isKeyboardUp = true;
  }
}

final class _Rig {
  _Rig(
    FakeAsync async, {
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    bool typing = true,
    bool assisted = false,
    bool onTop = true,
    Duration minimum = Duration.zero,
  }) : chat = ChatRecordRig(async, policy: policy, minimum: minimum) {
    input
      ..hasFocus = typing
      ..isKeyboardUp = typing;
    focus = ChatRecordFocus(
      record: chat.record,
      input: input,
      mayMove: () => onTop,
      isAssisted: () => assisted,
    );
    addTearDown(focus.dispose);
  }

  final ChatRecordRig chat;
  final _Input input = _Input();
  late final ChatRecordFocus focus;

  (bool, bool) get field => (input.hasFocus, input.isKeyboardUp);
}

void main() {
  // Inside a widget test, for the gesture binding a velocity is read by.
  void check(String name, void Function(FakeAsync async) body) =>
      testWidgets(name, (tester) async => fakeAsync(body));

  const second = Duration(seconds: 1);
  // The focus and the keyboard of the field.
  const typing = (true, true);
  const caret = (true, false);
  const away = (false, false);

  final endings = <ChatRecordEnding, void Function(ChatRecordRig chat)>{
    ChatRecordEnding.sent: (chat) => chat
      ..lock()
      ..record.activate(),
    ChatRecordEnding.cancelled: (chat) => chat
      ..lock()
      ..record.tap(RecordButton.cancel),
    ChatRecordEnding.previewDeleted: (chat) => chat
      ..preview()
      ..record.tap(RecordButton.cancel),
    ChatRecordEnding.tooShort: (chat) => chat
      ..hold()
      ..up(),
  };

  testWidgets('how a recording ended is told until the next begins', (
    tester,
  ) async {
    for (final MapEntry(key: ending, value: end) in endings.entries) {
      fakeAsync((async) {
        final chat = ChatRecordRig(
          async,
          minimum: ending == ChatRecordEnding.tooShort
              ? const Duration(seconds: 9)
              : Duration.zero,
        );
        expect(chat.record.value.ending, isNull);
        end(chat);
        async.elapse(second);
        expect(chat.phase, isA<RecordPhase$Idle>(), reason: ending.name);
        expect(chat.record.value.ending, ending);
        chat.lock();
        expect(chat.record.value.ending, isNull);
      });
    }
    fakeAsync((async) {
      final chat = ChatRecordRig(async);
      chat.session.refuseNext = const RecordRefusal.permission();
      final phases = <RecordPhase>[];
      chat.record.addListener(() => phases.add(chat.phase));
      chat.record.activate();
      async.elapse(second);
      expect(chat.record.value.ending, ChatRecordEnding.refused);
      expect(phases.whereType<RecordPhase$Refused>(), isEmpty);
    });
  });

  // What the field has: with it typed in before and not, while recording, and
  // after an ending of a recording that began.
  const table = {
    (SoundPlatform.android, PointerDeviceKind.touch): (
      typed: (during: typing, after: typing),
      idle: (during: away, after: caret),
    ),
    (SoundPlatform.ios, PointerDeviceKind.touch): (
      typed: (during: typing, after: typing),
      idle: (during: away, after: away),
    ),
    (SoundPlatform.desktop, PointerDeviceKind.mouse): (
      typed: (during: away, after: caret),
      idle: (during: away, after: caret),
    ),
    (SoundPlatform.web, PointerDeviceKind.touch): (
      typed: (during: away, after: away),
      idle: (during: away, after: away),
    ),
    (SoundPlatform.web, PointerDeviceKind.mouse): (
      typed: (during: away, after: caret),
      idle: (during: away, after: caret),
    ),
  };
  for (final MapEntry(key: (platform, kind), value: rows) in table.entries) {
    for (final (wasTyping, row) in [(true, rows.typed), (false, rows.idle)]) {
      for (final MapEntry(key: ending, value: end) in endings.entries) {
        final before = wasTyping ? 'typed in' : 'not typed in';
        check('${platform.name} ${kind.name}, $before: ${ending.name}', (
          async,
        ) {
          final rig = _Rig(
            async,
            policy: ChatRecordPolicy.of(platform),
            typing: wasTyping,
            minimum: ending == ChatRecordEnding.tooShort
                ? const Duration(seconds: 9)
                : Duration.zero,
          );
          final chat = rig.chat;
          // The press that tells the input class; it records nothing.
          chat
            ..down(kind: kind)
            ..wait(10)
            ..up()
            ..wait(1000);
          if (chat.phase is! RecordPhase$Idle) {
            chat.record.tap(RecordButton.cancel);
            chat.wait(1000);
            rig.input
              ..hasFocus = wasTyping
              ..isKeyboardUp = wasTyping;
          }
          final seen = <(bool, bool)>{};
          chat.record.addListener(() {
            if (chat.record.value.panel != ChatRecordPanel.none) {
              seen.add(rig.field);
              expect(rig.input.dropsText, isTrue);
            }
          });
          if (ending == ChatRecordEnding.tooShort) {
            chat
              ..lock()
              ..session.send();
          } else {
            end(chat);
          }
          async.elapse(second);
          expect(chat.record.value.ending, ending);
          expect(seen, {row.during});
          expect(rig.field, row.after);
          expect(rig.input.dropsText, isFalse);
          expect(rig.input.shown, 0);
        });
      }
    }
  }

  check('a press that never recorded touches nothing', (async) {
    final rig = _Rig(async, typing: false);
    rig.chat.tapButton();
    async.elapse(second);
    expect(rig.field, away);
  });

  for (final (policy, typed, untyped) in const [
    (ChatRecordPolicy.android, typing, away),
    (ChatRecordPolicy.ios, typing, away),
    (ChatRecordPolicy.desktop, typing, away),
    (ChatRecordPolicy.web, away, away),
  ]) {
    check('a refused start: ${policy.focus.touch.hold.name}', (async) {
      for (final (wasTyping, after) in [(true, typed), (false, untyped)]) {
        final rig = _Rig(async, policy: policy, typing: wasTyping);
        rig.chat.session.refuseNext = const RecordRefusal.permission();
        rig.chat.record.activate();
        async.elapse(second);
        expect(rig.chat.record.value.ending, ChatRecordEnding.refused);
        expect(rig.field, after);
      }
    });
  }

  check('the browser lets go before the system asks, the desktop does not', (
    async,
  ) {
    for (final (policy, during) in const [
      (ChatRecordPolicy.web, away),
      (ChatRecordPolicy.desktop, typing),
    ]) {
      final rig = _Rig(async, policy: policy);
      rig.chat.session.asksNext = true;
      rig.chat.record.activate();
      async.elapse(second);
      expect(rig.field, during);
      expect(rig.input.dropsText, isFalse, reason: 'nothing covers it yet');
      rig.chat.session.answer(allowed: true);
      async.elapse(second);
      expect(rig.field, away);
    }
  });

  group('after the system asked', () {
    for (final allowed in [true, false]) {
      for (final (policy, wasTyping, shown) in const [
        (ChatRecordPolicy.android, true, 1),
        (ChatRecordPolicy.android, false, 0),
        (ChatRecordPolicy.ios, true, 0),
      ]) {
        check('allowed $allowed, up before $wasTyping: shown $shown times', (
          async,
        ) {
          final rig = _Rig(async, policy: policy, typing: wasTyping);
          rig.chat.session.asksNext = true;
          rig.chat.record.activate();
          async.elapse(second);
          // The question takes the keyboard down with the app's window.
          rig.input.isKeyboardUp = false;
          expect(rig.input.shown, 0);
          rig.chat.session.answer(allowed: allowed);
          async.elapse(second);
          expect(rig.input.shown, shown);
          expect(rig.input.hasFocus, wasTyping);
        });
      }
    }

    check('the keyboard waits for the app to be in front again', (async) {
      void go(AppLifecycleState state) => TestWidgetsFlutterBinding.instance
          .handleAppLifecycleStateChanged(state);
      go(AppLifecycleState.resumed);
      final rig = _Rig(async);
      rig.chat.session.asksNext = true;
      rig.chat.record.activate();
      async.elapse(second);
      go(AppLifecycleState.inactive);
      rig.chat.session.answer(allowed: true);
      async.elapse(second);
      expect(rig.input.shown, 0);
      go(AppLifecycleState.resumed);
      expect(rig.input.shown, 1);
      go(AppLifecycleState.inactive);
      go(AppLifecycleState.resumed);
      expect(rig.input.shown, 1, reason: 'once');
    });
  });

  check('nothing takes the focus behind another page, or from a screen reader '
      'on Android', (async) {
    for (final rig in [
      _Rig(async, typing: false, onTop: false),
      _Rig(async, typing: false, assisted: true),
    ]) {
      endings[ChatRecordEnding.sent]!(rig.chat);
      async.elapse(second);
      expect(rig.field, away);
    }
    final desktop = _Rig(
      async,
      policy: ChatRecordPolicy.desktop,
      assisted: true,
    );
    endings[ChatRecordEnding.sent]!(desktop.chat);
    async.elapse(second);
    expect(desktop.field, caret);
  });

  check('a host\'s own: closes, comes back with the keyboard only where it '
      'was, takes text', (async) {
    const own = ChatRecordFocusRules(
      hold: ChatRecordFocusHold.never,
      after: {ChatRecordEnding.sent: ChatRecordFocusAfter.returns},
      raisesKeyboard: true,
      takesText: true,
    );
    final policy = ChatRecordPolicy.android.copyWith(
      focus: const ChatRecordFocusPolicy.all(own),
    );
    for (final (wasTyping, ending, after) in const [
      (true, ChatRecordEnding.sent, typing),
      (false, ChatRecordEnding.sent, away),
      (true, ChatRecordEnding.cancelled, away),
    ]) {
      final rig = _Rig(async, policy: policy, typing: wasTyping);
      rig.chat.record.addListener(() {
        expect(rig.input.dropsText, isFalse);
      });
      endings[ending]!(rig.chat);
      async.elapse(second);
      expect(rig.field, after);
    }
  });

  check('one let go of in the middle gives the field its text back', (async) {
    final rig = _Rig(async);
    rig.chat.lock();
    expect(rig.input.dropsText, isTrue);
    rig.focus.dispose();
    expect(rig.input.dropsText, isFalse);
    endings[ChatRecordEnding.sent]!(rig.chat);
  });
}
