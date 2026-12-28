import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKind;

/// The questions a record control asks, in the chrome's own alert.
///
/// ```dart
/// late final record = ChatRecordController(
///   confirm: (question) => ChatRecordAlert.ask(
///     context,
///     question,
///     kind: record.value.kind,
///     isWaiting: record.value.phase is RecordPhase$Preview,
///   ),
///   …
/// );
/// ```
abstract final class ChatRecordAlert {
  /// Asks [question] about a recording of [kind], or with [isWaiting] about a
  /// take that waits to be sent, and completes with whether the user agreed. One that is put away is a no, and so is one with no
  /// page left to ask it on.
  static Future<bool> ask(
    BuildContext context,
    ChatRecordQuestion question, {
    RecordKind kind = RecordKind.voice,
    bool isWaiting = false,
  }) async {
    if (!context.mounted) return false;
    final strings = ChromeStringsScope.recordOf(context);
    final isVoice = kind == RecordKind.voice;
    final (title, message, confirm, cancel) = switch (question) {
      ChatRecordQuestion.discard => (
        isVoice ? strings.discardVoiceTitle : strings.discardRoundTitle,
        switch ((isVoice, isWaiting)) {
          (true, false) => strings.discardVoiceText,
          (true, true) => strings.discardVoiceTakeText,
          (false, false) => strings.discardRoundText,
          (false, true) => strings.discardRoundTakeText,
        },
        strings.discard,
        strings.goOn,
      ),
      ChatRecordQuestion.pause => (
        strings.stopTitle,
        strings.stopText,
        strings.stop,
        strings.goOn,
      ),
      ChatRecordQuestion.trim => (
        strings.trimTitle,
        strings.trimText,
        strings.trimConfirm,
        strings.cancel,
      ),
    };
    final answer = await ChromeAlert.show(
      context,
      title: title,
      message: message,
      confirm: confirm,
      cancel: cancel,
      destructive: question == ChatRecordQuestion.discard,
    );
    return answer ?? false;
  }
}
