import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityAction, ChatCapabilities;
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the app's recorder writes speech down with, and where the words go.
final class RecordingSpeech {
  /// Writes down with [recogniser], null while this device has none, where the
  /// user [wantsText]. [languages] are those the user likely speaks, likeliest
  /// first. [left] takes the words of a chat that is closed.
  const RecordingSpeech({
    required this.recogniser,
    required this.wantsText,
    required this.languages,
    required this.left,
  });

  /// Who writes down.
  final ValueListenable<RecordRecogniser?> recogniser;

  /// Whether a voice is written down while it is recorded.
  final ValueListenable<bool> wantsText;

  /// The languages the user likely speaks.
  final ValueGetter<List<SpokenLanguage>> languages;

  /// Takes the words of a closed chat.
  final RecordTextSink left;

  /// The session's part: each owner answered by [chatOf], null for a closed
  /// one; [rights] tells when one answers something else.
  RecordSpeech bind({
    required RecordingChat? Function(Object owner) chatOf,
    required Listenable rights,
  }) => RecordSpeech(
    recogniser: _Current(recogniser),
    sink: _ChatTexts(chatOf, left),
    accessFor: (owner) => switch (chatOf(owner)) {
      final chat? when recogniser.value != null => accessOf(
        chat.capabilities.value,
      ),
      _ => RecordSpeechAccess.none,
    },
    wantsTranscript: () => wantsText.value,
    languagesFor: (_) => languages(),
    changes: Listenable.merge([recogniser, wantsText, rights]),
  );

  /// What of speech [capabilities] let: its words go as a text, so nothing
  /// where no text may be sent.
  static RecordSpeechAccess accessOf(ChatCapabilities capabilities) {
    final sending = capabilities.sending;
    if (sending.reasonFor(CapabilityAction.sendText) != null) {
      return RecordSpeechAccess.none;
    }
    return sending.reasonFor(CapabilityAction.sendVoice) == null
        ? RecordSpeechAccess.besideVoice
        : RecordSpeechAccess.insteadOfVoice;
  }
}

/// The recogniser there is now.
final class _Current implements RecordRecogniser {
  const _Current(this._recogniser);

  final ValueListenable<RecordRecogniser?> _recogniser;

  @override
  RecordListening listen(
    Object ownerKey, {
    List<SpokenLanguage> languages = const [],
  }) => switch (_recogniser.value) {
    final recogniser? => recogniser.listen(ownerKey, languages: languages),
    // It went between the question and the start: the session tells of it.
    null => throw StateError('Nothing writes speech down on this device.'),
  };
}

/// The open chats take their words themselves.
final class _ChatTexts implements RecordTextSink {
  const _ChatTexts(this._chatOf, this._left);

  final RecordingChat? Function(Object owner) _chatOf;
  final RecordTextSink _left;

  @override
  void keep(Object ownerKey, String text) => switch (_chatOf(ownerKey)) {
    final chat? => chat.keepText(text),
    null => _left.keep(ownerKey, text),
  };

  @override
  Future<bool> send(Object ownerKey, String text) =>
      switch (_chatOf(ownerKey)) {
        final chat? => chat.sendText(text),
        null => _left.send(ownerKey, text),
      };
}
