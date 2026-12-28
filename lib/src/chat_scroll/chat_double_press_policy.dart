import 'package:chat_scroll_view/src/chat_scroll/chat_selection_policy.dart';

/// When two presses on a message are a **double press**, per platform
/// family.
///
/// The viewport asks it at each press; what a double press does is the
/// host's.
sealed class ChatDoublePressPolicy {
  /// Base constructor for policy variants.
  const ChatDoublePressPolicy();

  /// Touch: a single press waits to see whether it is the first of two.
  const factory ChatDoublePressPolicy.mobile() = ChatDoublePressPolicy$Mobile;

  /// Pointer: a double click beside the text, which has its own.
  const factory ChatDoublePressPolicy.desktop() = ChatDoublePressPolicy$Desktop;

  /// The policy that goes with [selection].
  factory ChatDoublePressPolicy.of(ChatSelectionPolicy selection) =>
      switch (selection) {
        ChatSelectionPolicy$Mobile() ||
        ChatSelectionPolicy$TextOnly() => const ChatDoublePressPolicy.mobile(),
        ChatSelectionPolicy$Desktop() => const ChatDoublePressPolicy.desktop(),
      };

  /// How long after the first press went down the second may go down. A first
  /// press held longer is a single one as it lifts.
  Duration get window;

  /// How far from the first press the second may be.
  double get slop;

  /// Whether a single press does nothing until [window] is over. Only on a
  /// message where a double press is possible.
  bool get delaysSinglePress;

  /// Whether a press may be one of two.
  ///
  /// [possible] is the host's answer for the message. A press is out while
  /// messages or text are being selected ([selecting]), and where the
  /// message takes it itself ([consumed]: a link, a spoiler, a chip,
  /// media). [onText] is a press on the message's text.
  bool takes({
    required bool possible,
    required bool selecting,
    required bool consumed,
    required bool onText,
  });
}

/// A phone's.
final class ChatDoublePressPolicy$Mobile extends ChatDoublePressPolicy {
  /// The touch rule.
  const ChatDoublePressPolicy$Mobile();

  @override
  Duration get window => const Duration(milliseconds: 220);

  @override
  double get slop => 100;

  @override
  bool get delaysSinglePress => true;

  @override
  bool takes({
    required bool possible,
    required bool selecting,
    required bool consumed,
    required bool onText,
  }) => possible && !selecting && !consumed;
}

/// A desktop's.
final class ChatDoublePressPolicy$Desktop extends ChatDoublePressPolicy {
  /// The pointer rule.
  const ChatDoublePressPolicy$Desktop();

  @override
  Duration get window => const Duration(milliseconds: 400);

  @override
  double get slop => 5;

  @override
  bool get delaysSinglePress => false;

  /// A double click on text selects the word.
  @override
  bool takes({
    required bool possible,
    required bool selecting,
    required bool consumed,
    required bool onText,
  }) => possible && !selecting && !consumed && !onText;
}
