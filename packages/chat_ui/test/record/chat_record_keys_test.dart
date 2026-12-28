/// The keys of the record control on a desktop.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;
  const second = Duration(seconds: 1);
  const settle = Duration(milliseconds: 600);
  final standard = ChatRecordKeyMap.standard(platform: TargetPlatform.windows);

  // A chat whose composer's text has the focus, as it has once it is open.
  Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordKeyMap? keys,
    ChatRecordPolicy policy = ChatRecordPolicy.desktop,
    FocusNode? field,
    TextEditingController? text,
    List<KeyEvent>? unheard,
  }) async {
    final focus = field ?? FocusNode();
    final typed = text ?? TextEditingController();
    if (field == null) addTearDown(focus.dispose);
    if (text == null) addTearDown(typed.dispose);
    late final SkinRig rig;
    rig = await SkinRig.pump(
      tester,
      style: ChatRecordStyle.desktop,
      policy: policy,
      input: ChromeInputClass.mouse,
      size: const Size(800, 500),
      keys: keys ?? standard,
      confirm: (question) => ChatRecordAlert.ask(
        tester.element(find.byType(RigButton)),
        question,
        kind: rig.record.value.kind,
        isWaiting: rig.record.value.phase is RecordPhase$Preview,
      ),
      chat: (_) => Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: EditableText(
            controller: typed,
            focusNode: focus,
            style: const TextStyle(fontSize: 14),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
          ),
        ),
      ),
    );
    if (unheard != null) {
      FocusManager.instance.addLateKeyEventHandler((event) {
        unheard.add(event);
        return KeyEventResult.ignored;
      });
    }
    focus.requestFocus();
    await tester.pump();
    return rig;
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? modifier,
  }) async {
    if (modifier != null) await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    if (modifier != null) await tester.sendKeyUpEvent(modifier);
    await tester.pump();
    await tester.pump();
  }

  Future<void> start(SkinRig rig) async {
    await press(
      rig.tester,
      LogicalKeyboardKey.keyR,
      modifier: LogicalKeyboardKey.controlLeft,
    );
    await rig.run(second);
  }

  Future<void> pause(SkinRig rig) async {
    rig.skin.pause();
    await rig.tester.pump();
    await rig.run(second);
    expect(rig.record.value.phase, isA<RecordPhase$Preview>());
  }

  testWidgets('R-37: Ctrl+R records at once and locked, from the composer\'s '
      'text', (tester) async {
    final rig = await pump(tester);
    await press(
      tester,
      LogicalKeyboardKey.keyR,
      modifier: LogicalKeyboardKey.controlLeft,
    );
    expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
    expect(rig.record.value.kind, RecordKind.voice);
    rig.stop();
  });

  testWidgets('R-37: on a Mac it is Cmd+R', (tester) async {
    final rig = await pump(
      tester,
      keys: ChatRecordKeyMap.standard(platform: TargetPlatform.macOS),
    );
    await start(rig);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    await press(
      tester,
      LogicalKeyboardKey.keyR,
      modifier: LogicalKeyboardKey.metaLeft,
    );
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('R-37: a round video has no key until a host gives it one', (
    tester,
  ) async {
    expect(standard.bindings.values, isNot(contains(RecordKey.recordRound)));
    final rig = await pump(
      tester,
      keys: standard.copyWith({
        const SingleActivator(LogicalKeyboardKey.keyR, alt: true):
            RecordKey.recordRound,
      }),
    );
    await press(
      tester,
      LogicalKeyboardKey.keyR,
      modifier: LogicalKeyboardKey.altLeft,
    );
    expect(rig.record.value.kind, RecordKind.round);
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('R-37: Space plays and pauses the preview, once for a held key', (
    tester,
  ) async {
    final rig = await pump(tester);
    await start(rig);
    await press(tester, LogicalKeyboardKey.space);
    expect(rig.record.value.isRecording, isTrue, reason: 'not before');
    await pause(rig);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 3; i++) {
      expect(
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space),
        isTrue,
        reason: 'it is this key\'s still, not the page\'s',
      );
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(rig.playback!.isPlaying, isTrue);
    await press(tester, LogicalKeyboardKey.space);
    expect(rig.playback!.isPlaying, isFalse);
    rig.stop();
  });

  for (final enter in [
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
  ]) {
    testWidgets('R-34, R-37: ${enter.keyLabel} sends what is locked and what '
        'waits', (tester) async {
      final rig = await pump(tester);
      await start(rig);
      await press(tester, enter);
      await rig.run(second);
      expect(rig.sent, hasLength(1));
      await start(rig);
      await pause(rig);
      await press(tester, enter);
      await rig.run(second);
      expect(rig.sent, hasLength(2));
    });
  }

  for (final (platform, modifier) in [
    (TargetPlatform.windows, LogicalKeyboardKey.controlLeft),
    (TargetPlatform.macOS, LogicalKeyboardKey.metaLeft),
    (TargetPlatform.macOS, LogicalKeyboardKey.controlLeft),
  ]) {
    testWidgets('R-37: where the user sends with a modifier, '
        '${modifier.keyLabel} and Enter send on ${platform.name} and Enter '
        'does not', (tester) async {
      final rig = await pump(
        tester,
        keys: ChatRecordKeyMap.standard(
          platform: platform,
          submitsWithModifier: true,
        ),
      );
      rig.record.key(RecordKey.recordVoice);
      await rig.run(second);
      await press(tester, LogicalKeyboardKey.enter);
      expect(rig.record.value.isRecording, isTrue);
      expect(rig.sent, isEmpty);
      await press(tester, LogicalKeyboardKey.enter, modifier: modifier);
      expect(rig.sent, hasLength(1));
      await rig.run(second);
    });
  }

  testWidgets('R-37: Escape asks, held keys ask once, a no goes on and a yes '
      'throws it away', (tester) async {
    final rig = await pump(tester);
    await start(rig);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await rig.run(settle);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(find.text(strings.discardVoiceText), findsOneWidget);
    // Nothing is sent from under the question.
    expect(rig.record.key(RecordKey.submit), isFalse);
    expect(rig.sent, isEmpty);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-cancel')));
    await rig.run(settle);
    expect(rig.record.value.isRecording, isTrue);
    await pause(rig);
    await press(tester, LogicalKeyboardKey.escape);
    await rig.run(settle);
    expect(find.text(strings.discardVoiceTakeText), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await rig.run(second);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    expect(rig.sent, isEmpty);
  });

  testWidgets('R-37: Escape asks about a recording that is held', (
    tester,
  ) async {
    final rig = await pump(tester);
    final hold = await rig.holdMouse();
    await press(tester, LogicalKeyboardKey.escape);
    await rig.run(settle);
    expect(find.byType(ChromeAlert), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await rig.run(second);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    await hold.up();
    await rig.run(second);
    expect(rig.sent, isEmpty);
  });

  testWidgets('the keys it has no use for are the page\'s', (tester) async {
    final unheard = <KeyEvent>[];
    final rig = await pump(tester, unheard: unheard);
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.keyR,
    ]) {
      unheard.clear();
      await tester.sendKeyEvent(key);
      expect(unheard, isNotEmpty, reason: key.debugName);
    }
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    unheard.clear();
    await start(rig);
    expect(
      unheard.where((it) => it.logicalKey == LogicalKeyboardKey.keyR),
      isEmpty,
    );
    rig.stop();
  });

  testWidgets('another field on the page keeps the keys it types with', (
    tester,
  ) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    final rig = await pump(tester, field: field);
    await start(rig);
    expect(field.hasFocus, isFalse, reason: 'the recording takes the keys');
    await pause(rig);
    field.requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.space);
    expect(rig.playback!.isPlaying, isFalse);
    await press(tester, LogicalKeyboardKey.enter);
    expect(rig.sent, isEmpty);
    await press(tester, LogicalKeyboardKey.escape);
    await rig.run(settle);
    expect(find.byType(ChromeAlert), findsOneWidget);
    rig.stop();
    await tester.pump(second);
  });

  testWidgets('a host that keeps the focus in the text keeps it with keys too, '
      'and without a field it goes to them', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    final rig = await pump(
      tester,
      policy: ChatRecordPolicy.desktop.copyWith(
        focus: ChatRecordFocusPolicy.ios,
      ),
      field: field,
    );
    await start(rig);
    expect(field.hasFocus, isTrue);
    await press(tester, LogicalKeyboardKey.escape);
    await rig.run(settle);
    expect(find.byType(ChromeAlert), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await rig.run(second);
    field.unfocus();
    await tester.pump();
    rig.record.key(RecordKey.recordVoice);
    await rig.run(second);
    await press(tester, LogicalKeyboardKey.enter);
    await rig.run(second);
    expect(rig.sent, hasLength(1));
  });

  testWidgets('R-37: a platform without keys leaves them all and the focus '
      'where it is', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    final rig = await pump(tester, policy: ChatRecordPolicy.web, field: field);
    await start(rig);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    rig.record.activate();
    await rig.run(second);
    expect(field.hasFocus, isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(rig.sent, isEmpty);
    rig.stop();
  });

  test('a map is a value a host changes', () {
    expect(
      ChatRecordKeyMap.standard(platform: TargetPlatform.linux).bindings.length,
      standard.bindings.length,
    );
    const only = ChatRecordKeyMap({
      SingleActivator(LogicalKeyboardKey.f5): RecordKey.recordVoice,
    });
    final own = only.copyWith({
      const SingleActivator(LogicalKeyboardKey.f6): RecordKey.submit,
    });
    expect(own.bindings, hasLength(2));
    expect(only.bindings, hasLength(1));
  });
}
