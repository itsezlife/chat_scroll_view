import 'package:chat_capabilities/src/capability/capability.dart';
import 'package:meta/meta.dart';

/// The editing group of the chat capabilities: whose sent messages the user
/// may edit in this chat, what in them, and for how long.
///
/// The one group whose default is not "everything": a chat that sets nothing
/// lets the user edit their own messages for [defaultWindow]. A host whose
/// backend allows more (a chat with oneself, an editor of a channel) says so;
/// [unrestricted] is every message at any time.
///
/// What one message allows also depends on the message: `MessageEditPolicy`
/// answers that from this group and the message's facts.
@immutable
final class EditingCapabilities {
  /// Editing rights; each omitted one takes the default.
  const EditingCapabilities({
    this.text = const Capability.allowed(),
    this.media = const Capability.allowed(),
    this.everyMessage = false,
    this.window = defaultWindow,
  });

  /// [window] when the host sets none.
  static const defaultWindow = Duration(hours: 48);

  /// Every message of the chat, whoever sent it and however old.
  static const unrestricted = EditingCapabilities(
    everyMessage: true,
    window: null,
  );

  /// Editing a message's text, or the caption of its media.
  final Capability text;

  /// Changing a message's media: another file in its place, or its own
  /// picture edited. The kind put in also needs its sending right.
  final Capability media;

  /// Whether the user may edit every message here, whoever sent it, also
  /// where they may not write; false for their own messages only.
  final bool everyMessage;

  /// How long after it was sent a message may be edited; null for no limit.
  final Duration? window;

  /// A copy with the given rights replaced; [clearWindow] lifts the limit in
  /// time.
  EditingCapabilities copyWith({
    Capability? text,
    Capability? media,
    bool? everyMessage,
    Duration? window,
    bool clearWindow = false,
  }) => EditingCapabilities(
    text: text ?? this.text,
    media: media ?? this.media,
    everyMessage: everyMessage ?? this.everyMessage,
    window: clearWindow ? null : window ?? this.window,
  );

  @override
  bool operator ==(Object other) =>
      other is EditingCapabilities &&
      other.text == text &&
      other.media == media &&
      other.everyMessage == everyMessage &&
      other.window == window;

  @override
  int get hashCode => Object.hash(text, media, everyMessage, window);

  @override
  String toString() =>
      'EditingCapabilities(text: $text, media: $media, '
      'everyMessage: $everyMessage, window: $window)';
}
