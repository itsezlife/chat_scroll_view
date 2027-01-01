/// Speech written down in a chat: over a recording, and in place of one.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a recorder that
/// hears what the test says.
library;

import 'dart:async';

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_page.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/sound_screen_rig.dart';

const _words = SpokenText([
  SpokenWord('See', start: Duration.zero, end: Duration(milliseconds: 500)),
  SpokenWord(
    ' example.com',
    start: Duration(milliseconds: 500),
    end: Duration(seconds: 1),
  ),
]);

void main() {
  final words = find.byKey(ChatRecordTranscript.fieldKey);
  final button = find.byKey(
    const ValueKey<String>(ChatComposerActions.primary),
  );

  Future<void> record(SoundScreenRig rig, {SpokenText said = _words}) async {
    final press = await rig.tester.startGesture(
      rig.tester.getCenter(button.last),
    );
    await rig.settle(8);
    rig.session
      ..record(const Duration(seconds: 3))
      ..lock();
    await press.up();
    rig.session.hear(said);
    await rig.settle();
  }

  ComposerController composerOf(WidgetTester tester) =>
      tester.widget<ComposerView>(find.byType(ComposerView)).controller;

  testWidgets(
    'the words of a locked recording go as a message with its links',
    (tester) async {
      final rig = await SoundScreenRig.pump(
        tester,
        live: FakeRecordRecogniser(),
      );
      await record(rig);
      expect(words, findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatRecordTranscript));
      await tester.tap(find.bySemanticsLabel('Send as text'));
      await rig.settle(30);
      expect(words, findsNothing);
      expect(rig.own, isEmpty, reason: 'no voice goes with it');
      await rig.publish();
      final [stored] = rig.server.history(SoundScreenRig.chat);
      expect(stored.body, 'See [example.com](https://example.com)');
      await rig.leave();
    },
  );

  testWidgets('the switch counts from the next recording on, while the app '
      'runs', (tester) async {
    final rig = await SoundScreenRig.pump(tester, live: FakeRecordRecogniser());
    final speech = rig.dependencies.speech;
    await tester.runAsync(() => speech.writeLiveText(on: false));
    await record(rig);
    expect(words, findsNothing);
    rig.session.send();
    await rig.settle(30);
    expect(rig.own.single.items, hasLength(1));

    await tester.runAsync(() => speech.writeLiveText(on: true));
    await record(rig);
    expect(words, findsOneWidget);
    rig.session.cancel();
    await rig.settle(30);
    await rig.leave();
  });

  testWidgets('a device without an engine records as before', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await record(rig);
    expect(words, findsNothing);
    rig.session.cancel();
    await rig.settle(30);
    await rig.leave();
  });

  testWidgets('the settings open over the recording, which is there after '
      'them', (tester) async {
    final rig = await SoundScreenRig.pump(tester, live: FakeRecordRecogniser());
    await record(rig);
    final gear = find.bySemanticsLabel('Speech settings');
    for (var i = 0; i < 3; i++) {
      await tester.tap(gear, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await rig.settle(40);
    expect(find.byType(SpeechSettingsPage), findsOneWidget);
    await tester.tap(find.byKey(SpeechSettingsPage.backKey));
    await rig.settle(40);
    expect(find.byType(SpeechSettingsPage), findsNothing);
    final RecordPhase$Preview(:take) =
        rig.session.phase.value as RecordPhase$Preview;
    expect(take.duration, const Duration(seconds: 3));
    expect(take.transcript?.text, 'See example.com');
    rig.session.cancel();
    await rig.settle(30);
    await rig.leave();
  });

  group('where no voices may be sent', () {
    Future<SoundScreenRig> banned(
      WidgetTester tester, {
      SoundPlatform platform = SoundPlatform.android,
    }) => SoundScreenRig.pump(
      tester,
      platform: platform,
      live: FakeRecordRecogniser(),
      chatId: const ChatId('moderated'),
    );

    Future<TestGesture> dictate(SoundScreenRig rig) async {
      final press = await rig.tester.startGesture(
        rig.tester.getCenter(button.last),
      );
      await rig.settle(8);
      rig.session.hear(_words);
      await rig.settle();
      return press;
    }

    for (final platform in [SoundPlatform.android, SoundPlatform.desktop])
      testWidgets('the button writes into the field and sends nothing, '
          '${platform.name}', (tester) async {
        final rig = await banned(tester, platform: platform);
        final press = await dictate(rig);
        await press.up();
        await rig.settle(30);
        expect(composerOf(tester).text.text, 'See example.com');
        expect(rig.own, isEmpty);
        await rig.leave();
      });

    testWidgets('a chat that is left keeps the words in its draft', (
      tester,
    ) async {
      final rig = await banned(tester);
      final press = await dictate(rig);
      await rig.leave();
      await press.up();
      await rig.settle(30);
      await rig.open();
      await rig.settle(30);
      expect(composerOf(tester).text.text, 'See example.com');
      expect(rig.own, isEmpty);
      await rig.leave();
    });

    testWidgets('a recogniser that gives up says why, in its own words', (
      tester,
    ) async {
      final rig = await banned(tester);
      rig.session.refuseNext = const RecordRefusal.speech(
        SpeechFailure.noModel(language: SpokenLanguage('de')),
      );
      final press = await rig.tester.startGesture(
        rig.tester.getCenter(button.last),
      );
      await rig.settle(8);
      expect(find.text('Download German to see the words'), findsOneWidget);
      await press.up();
      await rig.settle(30);
      await rig.leave();
    });
  });

  group('words for a chat that was left', () {
    Future<SoundScreenRig> leave(
      WidgetTester tester, [
      ChatId chatId = SoundScreenRig.chat,
      ChatDeliveryKind kind = ChatDeliveryKind.standard,
    ]) async {
      final rig = await SoundScreenRig.pump(
        tester,
        live: FakeRecordRecogniser(),
        chatId: chatId,
        kind: kind,
      );
      await rig.leave();
      return rig;
    }

    Future<bool> send(
      SoundScreenRig rig,
      String text, [
      ChatId chatId = SoundScreenRig.chat,
    ]) async {
      final sent = await rig.tester.runAsync(
        () => rig.recordSpeech.sink.send(chatId, text),
      );
      await rig.settle();
      return sent!;
    }

    testWidgets('go as a message where the user may write', (tester) async {
      final rig = await leave(tester);
      expect(await send(rig, 'See you'), isTrue);
    });

    testWidgets('are refused where the user may not write', (tester) async {
      const channel = ChatId('release-train');
      final rig = await leave(tester, channel, ChatDeliveryKind.channel);
      expect(await send(rig, 'See you', channel), isFalse);
    });

    testWidgets('are refused when the text is too long', (tester) async {
      final rig = await leave(tester);
      expect(await send(rig, 'word ' * 2000), isFalse);
    });

    testWidgets('wait their turn in slow mode', (tester) async {
      const slow = ChatId('slow-lane');
      final rig = await leave(tester, slow);
      expect(await send(rig, 'one', slow), isTrue);
      await rig.publish();
      expect(await send(rig, 'two', slow), isFalse);
    });
  });

  group('words that come before the chat has read its draft', () {
    Future<(SoundScreenRig, Completer<void>)> early(WidgetTester tester) async {
      final storage = _HeldStorage();
      await DraftStore$Stored(
        storage,
      ).write(SoundScreenRig.chat, const ComposerDraft(markdown: 'See you'));
      final held = storage.hold(
        DraftStore$Stored.namespace,
        SoundScreenRig.chat.value,
      );
      final rig = await SoundScreenRig.pump(
        tester,
        live: FakeRecordRecogniser(),
        storage: storage,
      );
      rig.recordSpeech.sink.keep(SoundScreenRig.chat, 'at six');
      await rig.settle();
      expect(composerOf(tester).text.text, isEmpty);
      return (rig, held);
    }

    testWidgets('go behind it', (tester) async {
      final (rig, held) = await early(tester);
      held.complete();
      await rig.settle();
      expect(composerOf(tester).text.text, 'See you at six');
      await rig.leave();
    });

    testWidgets('go behind it in a chat that was left and is opened again', (
      tester,
    ) async {
      final storage = _HeldStorage();
      await DraftStore$Stored(
        storage,
      ).write(SoundScreenRig.chat, const ComposerDraft(markdown: 'See you'));
      final rig = await SoundScreenRig.pump(
        tester,
        live: FakeRecordRecogniser(),
        storage: storage,
      );
      await rig.leave();
      final held = storage.hold(
        DraftStore$Stored.namespace,
        SoundScreenRig.chat.value,
      );
      rig.recordSpeech.sink.keep(SoundScreenRig.chat, 'at six');
      await tester.runAsync(pumpEventQueue);
      await rig.open();
      expect(composerOf(tester).text.text, isEmpty);
      held.complete();
      await tester.runAsync(pumpEventQueue);
      await rig.settle();
      expect(composerOf(tester).text.text, 'See you at six');
      await rig.leave();
    });

    testWidgets('are not lost when the chat is closed first', (tester) async {
      final (rig, held) = await early(tester);
      await rig.leave();
      held.complete();
      // What the app made before the test's clock goes on in real time.
      await tester.runAsync(pumpEventQueue);
      await rig.open();
      await rig.settle();
      expect(composerOf(tester).text.text, 'See you at six');
      await rig.leave();
    });
  });
}

/// Storage whose reads a test may hold.
final class _HeldStorage implements KeyValueStore {
  final FakeKeyValueStore _inner = FakeKeyValueStore();
  ((String, String), Completer<void>)? _held;

  /// Reads of [key] in [namespace] wait for the answer.
  Completer<void> hold(String namespace, String key) {
    final release = Completer<void>();
    _held = ((namespace, key), release);
    return release;
  }

  @override
  Future<StoredValue?> read(String namespace, String key) async {
    if (_held case (final held, final release) when held == (namespace, key)) {
      await release.future;
    }
    return _inner.read(namespace, key);
  }

  @override
  Future<void> write(String namespace, String key, StoredValue value) =>
      _inner.write(namespace, key, value);

  @override
  Future<void> remove(String namespace, String key) =>
      _inner.remove(namespace, key);
}
