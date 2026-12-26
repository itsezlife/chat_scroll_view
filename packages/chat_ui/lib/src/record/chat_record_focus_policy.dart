import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show RecordInputClass, RecordWidthClass;

/// How long the composer's text field keeps its focus, and the on-screen
/// keyboard with it, when a recording begins.
enum ChatRecordFocusHold {
  /// All the way: a keyboard that is up stays up under the recording, and one
  /// that is down stays down.
  keeps,

  /// Until the recording is shown; a start that is refused takes nothing.
  whileStarting,

  /// Not at all: it lets go as the recording is asked for, before the system
  /// asks for the microphone.
  never,
}

/// How a recording ended, as far as the text field is concerned. A take that
/// waits in its preview has not ended.
enum ChatRecordEnding {
  /// It was handed over.
  sent,

  /// It was thrown away.
  cancelled,

  /// The take in the preview was thrown away.
  previewDeleted,

  /// It was too short to keep.
  tooShort,

  /// It never began.
  refused,
}

/// Where the focus goes once a recording has ended.
enum ChatRecordFocusAfter {
  /// Nowhere: it stays where it is.
  stays,

  /// Back into the text field, if that had it when the recording began.
  returns,

  /// Into the text field, whatever had it before.
  takes,
}

/// What a recording does with the text field's focus and the on-screen
/// keyboard, in one kind of window.
@immutable
final class ChatRecordFocusRules {
  /// Creates rules; by default a recording touches nothing.
  const ChatRecordFocusRules({
    this.hold = ChatRecordFocusHold.keeps,
    this.after = const {},
    this.takesText = false,
    this.raisesKeyboard = false,
    this.movesWithAssistiveTechnology = true,
    this.showsKeyboardAfterAccess = false,
  });

  /// An [after] that takes the focus once a recording that began has ended; a
  /// refused start leaves it.
  static const Map<ChatRecordEnding, ChatRecordFocusAfter> takesAfterRecording =
      {
        ChatRecordEnding.sent: ChatRecordFocusAfter.takes,
        ChatRecordEnding.cancelled: ChatRecordFocusAfter.takes,
        ChatRecordEnding.previewDeleted: ChatRecordFocusAfter.takes,
        ChatRecordEnding.tooShort: ChatRecordFocusAfter.takes,
      };

  /// How long the field keeps the focus.
  final ChatRecordFocusHold hold;

  /// Where the focus goes after each ending; one left out stays.
  final Map<ChatRecordEnding, ChatRecordFocusAfter> after;

  /// Whether what is typed or picked meanwhile goes into the field, out of
  /// sight. Without it, it is dropped.
  final bool takesText;

  /// Whether a field that gets the focus after a recording raises the
  /// keyboard too. Without it there is only the caret, and a keyboard that is
  /// up stays up.
  final bool raisesKeyboard;

  /// Whether [after] counts while assistive technology moves through the
  /// screen by itself.
  final bool movesWithAssistiveTechnology;

  /// Whether a keyboard that was up is asked for again once the system's
  /// question for the microphone or the camera is answered.
  final bool showsKeyboardAfterAccess;

  /// Where the focus goes after [ending].
  ChatRecordFocusAfter afterEnding(ChatRecordEnding ending) =>
      after[ending] ?? ChatRecordFocusAfter.stays;

  /// A copy with the given values replaced.
  ChatRecordFocusRules copyWith({
    ChatRecordFocusHold? hold,
    Map<ChatRecordEnding, ChatRecordFocusAfter>? after,
    bool? takesText,
    bool? raisesKeyboard,
    bool? movesWithAssistiveTechnology,
    bool? showsKeyboardAfterAccess,
  }) => ChatRecordFocusRules(
    hold: hold ?? this.hold,
    after: after ?? this.after,
    takesText: takesText ?? this.takesText,
    raisesKeyboard: raisesKeyboard ?? this.raisesKeyboard,
    movesWithAssistiveTechnology:
        movesWithAssistiveTechnology ?? this.movesWithAssistiveTechnology,
    showsKeyboardAfterAccess:
        showsKeyboardAfterAccess ?? this.showsKeyboardAfterAccess,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatRecordFocusRules &&
      other.hold == hold &&
      mapEquals(other.after, after) &&
      other.takesText == takesText &&
      other.raisesKeyboard == raisesKeyboard &&
      other.movesWithAssistiveTechnology == movesWithAssistiveTechnology &&
      other.showsKeyboardAfterAccess == showsKeyboardAfterAccess;

  @override
  int get hashCode => Object.hash(
    hold,
    Object.hashAllUnordered(after.values),
    takesText,
    raisesKeyboard,
    movesWithAssistiveTechnology,
    showsKeyboardAfterAccess,
  );
}

/// The [ChatRecordFocusRules] of a platform, picked by the press and the width
/// of the window as they are now.
///
/// | | Android | iOS | Desktop | Web, touch | Web, mouse |
/// | --- | --- | --- | --- | --- | --- |
/// | [ChatRecordFocusRules.hold] | keeps | keeps | while starting | never | never |
/// | after a recording | takes | stays | takes | stays | takes |
/// | after a refused start | stays | stays | stays | stays | takes |
/// | [ChatRecordFocusRules.movesWithAssistiveTechnology] | no | yes | yes | yes | yes |
/// | [ChatRecordFocusRules.showsKeyboardAfterAccess] | yes | no | no | no | no |
///
/// None raises a keyboard that is down, and none takes text meanwhile.
@immutable
final class ChatRecordFocusPolicy {
  /// Creates a policy.
  const ChatRecordFocusPolicy({
    required this.touch,
    required this.mouse,
    this.narrowTouch,
    this.narrowMouse,
  });

  /// [rules] for every window.
  const ChatRecordFocusPolicy.all(ChatRecordFocusRules rules)
    : this(touch: rules, mouse: rules);

  /// Android's.
  static const ChatRecordFocusPolicy android = ChatRecordFocusPolicy.all(
    ChatRecordFocusRules(
      after: ChatRecordFocusRules.takesAfterRecording,
      movesWithAssistiveTechnology: false,
      showsKeyboardAfterAccess: true,
    ),
  );

  /// iOS's.
  static const ChatRecordFocusPolicy ios = ChatRecordFocusPolicy.all(
    ChatRecordFocusRules(),
  );

  /// The desktop's.
  static const ChatRecordFocusPolicy desktop = ChatRecordFocusPolicy.all(
    ChatRecordFocusRules(
      hold: ChatRecordFocusHold.whileStarting,
      after: ChatRecordFocusRules.takesAfterRecording,
    ),
  );

  /// The browser's, on any device. A mouse has a keyboard beside it, so typing
  /// goes on after it; a finger's keyboard stays down.
  static const ChatRecordFocusPolicy web = ChatRecordFocusPolicy(
    touch: ChatRecordFocusRules(hold: ChatRecordFocusHold.never),
    mouse: ChatRecordFocusRules(
      hold: ChatRecordFocusHold.never,
      after: {
        ...ChatRecordFocusRules.takesAfterRecording,
        ChatRecordEnding.refused: ChatRecordFocusAfter.takes,
      },
    ),
  );

  /// After a finger's press.
  final ChatRecordFocusRules touch;

  /// After a mouse's press.
  final ChatRecordFocusRules mouse;

  /// After a finger's press in a narrow window; null for [touch].
  final ChatRecordFocusRules? narrowTouch;

  /// After a mouse's press in a narrow window; null for [mouse].
  final ChatRecordFocusRules? narrowMouse;

  /// The rules for [input] in a window of [width].
  ChatRecordFocusRules rulesFor(
    RecordInputClass input,
    RecordWidthClass width,
  ) {
    final isNarrow = width == RecordWidthClass.narrow;
    return switch (input) {
      RecordInputClass.touch when isNarrow => narrowTouch ?? touch,
      RecordInputClass.touch => touch,
      RecordInputClass.mouse when isNarrow => narrowMouse ?? mouse,
      RecordInputClass.mouse => mouse,
    };
  }

  /// A copy with the given values replaced.
  ChatRecordFocusPolicy copyWith({
    ChatRecordFocusRules? touch,
    ChatRecordFocusRules? mouse,
    ChatRecordFocusRules? narrowTouch,
    ChatRecordFocusRules? narrowMouse,
  }) => ChatRecordFocusPolicy(
    touch: touch ?? this.touch,
    mouse: mouse ?? this.mouse,
    narrowTouch: narrowTouch ?? this.narrowTouch,
    narrowMouse: narrowMouse ?? this.narrowMouse,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatRecordFocusPolicy &&
      other.touch == touch &&
      other.mouse == mouse &&
      other.narrowTouch == narrowTouch &&
      other.narrowMouse == narrowMouse;

  @override
  int get hashCode => Object.hash(touch, mouse, narrowTouch, narrowMouse);
}
