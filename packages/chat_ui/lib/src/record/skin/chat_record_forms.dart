import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart'
    show RecordInputClass, RecordWidthClass, SoundPlatform;

/// The looks of the record control in the windows of one platform: by what
/// the user points with and by how wide the window is.
///
/// `ChatRecordSkin` picks one, again and again as the window changes, by the
/// chrome's live classes. The gesture is picked the same way, by
/// `RecordGesturePolicy.rulesFor`.
///
/// | Window | Android, iOS, desktop | Web |
/// | --- | --- | --- |
/// | wide or narrow, touch or mouse | the platform's | the web's |
///
/// The web's looks are its own in every window: a wide one with a mouse is
/// not a desktop. All four are one preset today; a host that wants them to
/// differ names one.
@immutable
final class ChatRecordForms extends Equatable {
  /// A look for each kind of window; a narrow one has the wide one's unless
  /// it is given.
  const ChatRecordForms({
    required this.touch,
    required this.mouse,
    this.narrowTouch,
    this.narrowMouse,
  });

  /// [style] in every window.
  const ChatRecordForms.all(ChatRecordStyle style)
    : this(touch: style, mouse: style);

  /// The presets of [platform].
  factory ChatRecordForms.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.web => web,
    _ => ChatRecordForms.all(ChatRecordStyle.of(platform)),
  };

  /// The web's.
  static const ChatRecordForms web = ChatRecordForms.all(ChatRecordStyle.web);

  /// The look for a finger or a pen.
  final ChatRecordStyle touch;

  /// The look for a mouse or a trackpad.
  final ChatRecordStyle mouse;

  /// The look for a finger in a narrow window; null for [touch].
  final ChatRecordStyle? narrowTouch;

  /// The look for a mouse in a narrow window; null for [mouse].
  final ChatRecordStyle? narrowMouse;

  /// The look for [input] in a window of [width].
  ChatRecordStyle styleFor({
    required RecordInputClass input,
    required RecordWidthClass width,
  }) => switch ((input, width)) {
    (RecordInputClass.touch, RecordWidthClass.narrow) => narrowTouch ?? touch,
    (RecordInputClass.touch, _) => touch,
    (RecordInputClass.mouse, RecordWidthClass.narrow) => narrowMouse ?? mouse,
    (RecordInputClass.mouse, _) => mouse,
  };

  /// A copy with the given looks replaced.
  ChatRecordForms copyWith({
    ChatRecordStyle? touch,
    ChatRecordStyle? mouse,
    ChatRecordStyle? narrowTouch,
    ChatRecordStyle? narrowMouse,
  }) => ChatRecordForms(
    touch: touch ?? this.touch,
    mouse: mouse ?? this.mouse,
    narrowTouch: narrowTouch ?? this.narrowTouch,
    narrowMouse: narrowMouse ?? this.narrowMouse,
  );

  @override
  List<Object?> get props => [touch, mouse, narrowTouch, narrowMouse];
}
