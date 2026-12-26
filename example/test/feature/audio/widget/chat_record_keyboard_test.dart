/// The keyboard, the text's focus and the chat's bottom inset through a
/// recording, on every platform.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake recorder
/// and a keyboard the test moves.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/sound_screen_rig.dart';

const double _keyboard = 300;

final Finder _field = find.byKey(const ValueKey<String>('text'));

/// What the user does with a recording that records.
enum _End {
  letGo,
  slidAway,
  lockedAndSent,
  lockedAndCancelled,
  previewSent,
  previewDeleted;

  bool get sends =>
      this == letGo || this == lockedAndSent || this == previewSent;
}

final class _Chat {
  _Chat(this.rig, this.kind);

  static Future<_Chat> open(
    WidgetTester tester,
    SoundPlatform platform, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async =>
      _Chat(await SoundScreenRig.pump(tester, platform: platform), kind);

  final SoundScreenRig rig;
  final PointerDeviceKind kind;

  WidgetTester get tester => rig.tester;
  ComposerController get composer =>
      tester.widget<ComposerView>(find.byType(ComposerView)).controller;
  ChatRecordController get record => tester
      .widget<ChatRecordButton>(find.byType(ChatRecordButton).last)
      .skin
      .record;

  /// What the list keeps free at its bottom.
  double get inset => tester
      .widget<ChatRecordPicture>(find.byType(ChatRecordPicture))
      .covered
      .value;

  bool get isKeyboardUp => tester.testTextInput.isVisible;

  /// The input type the field was last attached with.
  String get attached {
    final attach = tester.testTextInput.log.lastWhere(
      (call) => call.method == 'TextInput.setClient',
    );
    final config =
        (attach.arguments as List<Object?>)[1]! as Map<String, dynamic>;
    return '${(config['inputType']! as Map<String, dynamic>)['name']}';
  }

  Offset get button => tester.getCenter(
    find.byKey(const ValueKey<String>(ChatComposerActions.primary)).last,
  );

  Future<void> type() async {
    await tester.tap(_field);
    await rig.settle(4);
    rig.keyboard.rest(_keyboard);
    await rig.settle();
  }

  Future<void> close() async {
    composer.unfocus();
    rig.keyboard.rest(0);
    await rig.settle();
  }

  /// Records, and ends it as [end] says; [onFrame] is asked after each frame.
  Future<void> run(_End end, {VoidCallback? onFrame}) async {
    Future<void> frames(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        onFrame?.call();
      }
    }

    // The control tells a burst of presses by the device's own clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    final press = await tester.startGesture(button, kind: kind);
    final clicks =
        record.policy.gesture.rulesFor(
              RecordInputClass.touch,
              record.layout.width,
            )
            is RecordPressRules$Click;
    if (clicks) await press.up();
    final isDown = !clicks;
    await frames(8);
    expect(record.value.isRecording, isTrue);
    rig.session.record(const Duration(seconds: 3));
    await frames(4);
    switch (end) {
      case _End.letGo:
        break;
      case _End.slidAway:
        for (var i = 0; i < 10; i++) {
          if (isDown) await press.moveBy(const Offset(-20, 0));
          await frames(1);
        }
      case _End.lockedAndSent ||
          _End.lockedAndCancelled ||
          _End.previewSent ||
          _End.previewDeleted:
        rig.session.lock();
        await frames(4);
    }
    if (isDown) await press.up();
    await frames(4);
    if (end == _End.previewSent || end == _End.previewDeleted) {
      record.tap(RecordButton.pause);
      await frames(20);
      expect(record.value.panel, ChatRecordPanel.preview);
    }
    switch (end) {
      case _End.lockedAndCancelled || _End.previewDeleted:
        record.tap(RecordButton.cancel);
      case _End.lockedAndSent || _End.previewSent:
        record.activate();
      case _End.letGo when record.value.isRecording:
        record.activate();
      case _End.slidAway when record.value.isRecording:
        record.tap(RecordButton.cancel);
      case _End.letGo || _End.slidAway:
        break;
    }
    await frames(40);
    expect(record.value.panel, ChatRecordPanel.none);
    expect(record.value.ending, switch (end) {
      _ when end.sends => ChatRecordEnding.sent,
      _End.previewDeleted => ChatRecordEnding.previewDeleted,
      _ => ChatRecordEnding.cancelled,
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (platform, target) in [
    (SoundPlatform.android, TargetPlatform.android),
    (SoundPlatform.ios, TargetPlatform.iOS),
  ]) {
    for (final kind in RecordKind.values) {
      testWidgets(
        '${platform.name}, ${kind.name}: a keyboard that is up stays up and '
        'the list stays where it is, however it ends',
        (tester) async {
          final chat = await _Chat.open(tester, platform);
          if (kind == RecordKind.round) {
            await tester.tapAt(chat.button);
            await chat.rig.settle();
          }
          await chat.type();
          expect(chat.isKeyboardUp, isTrue);
          final inset = chat.inset;
          expect(inset, greaterThan(_keyboard));
          for (final end in _End.values) {
            tester.testTextInput.log.clear();
            await chat.run(
              end,
              onFrame: () {
                expect(chat.isKeyboardUp, isTrue, reason: end.name);
                expect(chat.composer.hasFocus, isTrue, reason: end.name);
                expect(chat.inset, inset, reason: end.name);
              },
            );
            expect(chat.record.value.kind, kind);
            expect(
              tester.testTextInput.log.map((call) => call.method),
              isNot(contains('TextInput.setClient')),
            );
          }
          expect(chat.rig.keyboard.hideCount, 0);
          await chat.rig.leave();
        },
        variant: TargetPlatformVariant.only(target),
      );
    }

    testWidgets(
      '${platform.name}: a keyboard that is down stays down',
      (tester) async {
        final chat = await _Chat.open(tester, platform);
        for (final end in [_End.letGo, _End.lockedAndCancelled]) {
          await chat.close();
          final inset = chat.inset;
          tester.testTextInput.log.clear();
          await chat.run(end, onFrame: () => expect(chat.inset, inset));
          final takes = platform == SoundPlatform.android;
          expect(chat.composer.hasFocus, takes);
          if (takes) expect(chat.attached, 'TextInputType.none');
        }
        await chat.rig.leave();
      },
      variant: TargetPlatformVariant.only(target),
    );
  }

  testWidgets('what is typed under a recording is dropped, and what is typed '
      'after it is not', (tester) async {
    final chat = await _Chat.open(tester, SoundPlatform.android);
    await chat.type();
    await chat.run(
      _End.lockedAndSent,
      onFrame: () {
        if (chat.record.value.panel == ChatRecordPanel.none) return;
        tester.testTextInput.enterText('unseen');
        expect(chat.composer.text.text, isEmpty);
      },
    );
    tester.testTextInput.enterText('seen');
    await chat.rig.settle();
    expect(chat.composer.text.text, 'seen');
    chat.composer.clear();
    await chat.rig.leave();
  });

  testWidgets('the emoji panel in the keyboard\'s place stays too', (
    tester,
  ) async {
    final chat = await _Chat.open(tester, SoundPlatform.android);
    await chat.type();
    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.panel)).last,
    );
    await chat.rig.settle(4);
    chat.rig.keyboard.rest(0);
    await chat.rig.settle();
    final inset = chat.inset;
    expect(inset, greaterThan(_keyboard));
    await chat.run(_End.letGo, onFrame: () => expect(chat.inset, inset));
    expect(chat.composer.hasFocus, isTrue);
    await chat.rig.leave();
  });

  testWidgets(
    'a desktop gives the keys to the recording and the text has them after '
    'it, had it before or not',
    (tester) async {
      final chat = await _Chat.open(
        tester,
        SoundPlatform.desktop,
        kind: PointerDeviceKind.mouse,
      );
      for (final wasTyping in [true, false]) {
        for (final end in [_End.lockedAndSent, _End.lockedAndCancelled]) {
          if (wasTyping) {
            chat.composer.requestFocus();
          } else {
            FocusManager.instance.primaryFocus?.unfocus();
          }
          await chat.rig.settle();
          await chat.run(
            end,
            onFrame: () {
              if (chat.record.value.panel != ChatRecordPanel.none) {
                expect(chat.composer.hasFocus, isFalse);
              }
            },
          );
          expect(chat.composer.hasFocus, isTrue);
        }
      }
      await chat.rig.leave();
    },
  );

  testWidgets(
    'a recording thrown away by the question gives the text the keys',
    (tester) async {
      final chat = await _Chat.open(
        tester,
        SoundPlatform.desktop,
        kind: PointerDeviceKind.mouse,
      );
      chat.record.key(RecordKey.recordVoice);
      await chat.rig.settle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await chat.rig.settle();
      await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
      await chat.rig.settle(30);
      expect(chat.record.value.ending, ChatRecordEnding.cancelled);
      expect(chat.composer.hasFocus, isTrue);
      await chat.rig.leave();
    },
  );

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('in a browser the keyboard closes at the start; after a '
        '${kind.name} press the text has the focus: '
        '${kind == PointerDeviceKind.mouse}', (tester) async {
      final chat = await _Chat.open(tester, SoundPlatform.web, kind: kind);
      await chat.type();
      await chat.run(
        _End.lockedAndSent,
        onFrame: () {
          if (chat.record.value.panel != ChatRecordPanel.none) {
            expect(chat.composer.hasFocus, isFalse);
            expect(chat.isKeyboardUp, isFalse);
          }
        },
      );
      expect(chat.composer.hasFocus, kind == PointerDeviceKind.mouse);
      await chat.rig.leave();
    });
  }

  testWidgets('the system\'s question over: the keyboard it took is asked for '
      'again', (tester) async {
    final chat = await _Chat.open(tester, SoundPlatform.android);
    await chat.type();
    chat.rig.session.asksNext = true;
    chat.record.activate();
    await chat.rig.settle(4);
    tester.testTextInput.log.clear();
    chat.rig.keyboard.rest(0);
    await chat.rig.settle(4);
    chat.rig.session.answer(allowed: true);
    await chat.rig.settle(4);
    expect(
      tester.testTextInput.log.map((call) => call.method),
      contains('TextInput.show'),
    );
    chat.record.tap(RecordButton.cancel);
    await chat.rig.settle(30);
    await chat.rig.leave();
  });

  testWidgets('the text comes back in as the row has gone', (tester) async {
    final chat = await _Chat.open(tester, SoundPlatform.android);
    await chat.run(_End.letGo);
    expect(
      find.descendant(of: _field, matching: find.byType(ChatRecordField)),
      findsOneWidget,
    );
    await chat.rig.leave();
  });
}
