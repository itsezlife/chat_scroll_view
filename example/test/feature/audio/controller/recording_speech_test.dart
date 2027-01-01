/// Where spoken words go: to the chat that is open, or after it was closed
/// into its draft and the outbox.
///
/// **Seam:** the `RecordSpeech` that `RecordingSpeech` gives the recorder.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/recording_speech.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/left_chat_texts.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/closed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart';

void main() {
  late DraftStore$Stored drafts;
  late Map<Object, _Chat> open;
  late List<(Object, String)> sent;
  late bool takes;
  late ValueNotifier<RecordRecogniser?> recogniser;
  late ValueNotifier<bool> wantsText;
  late ChangeNotifier rights;

  setUp(() {
    drafts = DraftStore$Stored(FakeKeyValueStore());
    open = {};
    sent = [];
    takes = true;
    recogniser = ValueNotifier(FakeRecordRecogniser());
    wantsText = ValueNotifier(true);
    rights = ChangeNotifier();
  });

  RecordSpeech bind() => RecordingSpeech(
    recogniser: recogniser,
    wantsText: wantsText,
    languages: () => const [SpokenLanguage('de')],
    left: LeftChatTexts(
      drafts: drafts,
      send: (chat, body) {
        if (takes) sent.add((chat.value, body));
        return takes;
      },
      isOpen: open.containsKey,
      onReopened: (chat, text) => open[chat]!.keepText(text),
    ),
  ).bind(chatOf: (owner) => open[owner], rights: rights);

  group('closed chats', () {
    RecordTextSinkContract.run(() {
      final sink = bind().sink;
      return RecordTextSinkHarness(
        sink: _ByName(sink),
        kept: () async {
          await pumpEventQueue();
          return [
            for (final name in ['first', 'second'])
              if (await drafts.read(ChatId(name)) case final draft?)
                (name, draft.markdown),
          ];
        },
        sent: () => sent,
        refuse: () => takes = false,
      );
    });

    test('words go behind what was written, one after the other, and an edit '
        'stays one', () async {
      const chat = ChatId('chat');
      await drafts.write(
        chat,
        const ComposerDraft(
          markdown: 'See **this**',
          editing: 7,
          beneath: ComposerDraft(markdown: 'new'),
        ),
      );
      bind().sink
        ..keep(chat, 'one')
        ..keep(chat, 'two');
      await pumpEventQueue();
      expect(
        await drafts.read(chat),
        const ComposerDraft(
          markdown: 'See **this** one two',
          editing: 7,
          beneath: ComposerDraft(markdown: 'new'),
        ),
      );
    });

    test('opened again meanwhile, the chat has them in its field', () async {
      const chat = ChatId('chat');
      bind().sink.keep(chat, 'one');
      final reopened = open[chat] = _Chat();
      await pumpEventQueue();
      expect(reopened.kept, ['one']);
      expect(await drafts.read(chat), isNull);
    });
  });

  test('an open chat has them itself', () async {
    final chat = open['chat'] = _Chat();
    final sink = bind().sink..keep('chat', 'one');
    expect(await sink.send('chat', 'two'), isTrue);
    expect(chat.kept, ['one']);
    expect(chat.sent, ['two']);
    expect(sent, isEmpty);
  });

  group('who may be written down', () {
    ChatCapabilities denying({bool text = false, bool voice = false}) =>
        ChatCapabilities(
          sending: SendingCapabilities(
            text: text
                ? const Capability.denied(DenialReason.restricted())
                : const Capability.allowed(),
            media: SendableMedia(
              allowed: voice
                  ? MediaKindSet.all.without(MediaKindSet.of([MediaKind.voice]))
                  : MediaKindSet.all,
            ),
          ),
        );

    for (final (what, capabilities, access) in [
      ('all', const ChatCapabilities(), RecordSpeechAccess.besideVoice),
      ('no voices', denying(voice: true), RecordSpeechAccess.insteadOfVoice),
      ('no text', denying(text: true), RecordSpeechAccess.none),
      ('neither', denying(text: true, voice: true), RecordSpeechAccess.none),
    ]) {
      test('$what: ${access.name}', () {
        open['chat'] = _Chat(capabilities);
        expect(bind().accessFor('chat'), access);
      });
    }

    test('nobody in a closed chat, or without an engine', () {
      final speech = bind();
      expect(speech.accessFor('chat'), RecordSpeechAccess.none);
      open['chat'] = _Chat();
      recogniser.value = null;
      expect(speech.accessFor('chat'), RecordSpeechAccess.none);
    });

    test('it is told when the engine comes, the switch is turned or the '
        'rights change', () {
      final speech = bind();
      var told = 0;
      speech.changes!.addListener(() => told++);
      recogniser.value = null;
      wantsText.value = false;
      expect(speech.wantsTranscript(), isFalse);
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      rights.notifyListeners();
      expect(told, 3);
    });
  });

  test('the recogniser is the one there is now, with the languages', () {
    final speech = bind();
    final fake = FakeRecordRecogniser();
    recogniser.value = fake;
    speech.recogniser.listen('chat', languages: speech.languagesFor('chat'));
    expect(fake.last.languages, const [SpokenLanguage('de')]);
  });
}

/// Owners by name, as the contract has them.
final class _ByName implements RecordTextSink {
  const _ByName(this._sink);

  final RecordTextSink _sink;

  @override
  void keep(Object ownerKey, String text) =>
      _sink.keep(ChatId(ownerKey as String), text);

  @override
  Future<bool> send(Object ownerKey, String text) =>
      _sink.send(ChatId(ownerKey as String), text);
}

final class _Chat implements RecordingChat {
  _Chat([ChatCapabilities capabilities = const ChatCapabilities()])
    : capabilities = FakeChatCapabilitiesSource(capabilities);

  final List<String> kept = [];
  final List<String> sent = [];

  @override
  final ChatCapabilitiesSource capabilities;

  @override
  ClosedChatRights closedRights() => ClosedChatRights(
    last: capabilities.value,
    resolve: () => capabilities.value,
  );

  @override
  bool offersOnce(RecordKind kind) => false;

  @override
  Future<bool> send(RecordedTake take) async => false;

  @override
  void keepText(String text) => kept.add(text);

  @override
  Future<bool> sendText(String text) async {
    sent.add(text);
    return true;
  }
}
