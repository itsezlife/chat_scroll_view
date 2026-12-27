import 'package:chat_ui/src/open/held_open_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/foundation.dart';

/// Where the open of a chat stands, for its page.
enum ChatOpeningPhase {
  /// The chat's history is being read.
  opening,

  /// It could not be read.
  failed,

  /// The chat is there.
  opened,
}

/// What stands where the messages go while there are none to show.
enum ChatOpeningForm {
  /// The wallpaper alone.
  none,

  /// A spinner in the middle.
  spinner,

  /// The shapes of messages.
  skeleton,

  /// What went wrong, with a way to try again.
  failure,
}

/// A control of the chat's page that is there before the chat is.
enum ChatOpeningPress {
  /// The header's back.
  back,

  /// The header's more options.
  menu,

  /// The header's search.
  search,

  /// The message field.
  field,

  /// The panel's toggle.
  panel,

  /// Attach.
  attach,
}

/// What a press on a [ChatOpeningPress] comes to.
enum ChatOpeningAnswer {
  /// It does what it always does.
  run,

  /// It needs the chat: it is kept, and done as the chat lands.
  remember,

  /// The control is not on the page.
  absent,
}

/// What a chat's page shows and takes before the chat is there.
///
/// The page's chrome never waits for the messages: the header is whole, its
/// back and its menu work, and only the message area has a form of its own.
///
/// | Phase | Message area | Back, menu | Search, field, panel, attach |
/// | --- | --- | --- | --- |
/// | opening | [direct] or [many], once [delay] has passed | run | remembered |
/// | failed | what went wrong | run | absent |
/// | opened | the messages | run | run |
///
/// | Preset | A chat of two | A group or channel |
/// | --- | --- | --- |
/// | Android | spinner | skeleton; a spinner in a wide window |
/// | iOS | spinner | skeleton |
/// | desktop | wallpaper | wallpaper |
/// | web | spinner | spinner |
@immutable
class ChatOpeningPolicy {
  /// A policy of [direct] in a chat of two and [many] in the others,
  /// [manyWide] where the window is not a phone's ([many] when null).
  const ChatOpeningPolicy({
    required this.direct,
    required this.many,
    this.manyWide,
    this.delay = HeldOpenPolicy.timeout,
  });

  /// An Android phone or tablet.
  static const ChatOpeningPolicy android = ChatOpeningPolicy(
    direct: ChatOpeningForm.spinner,
    many: ChatOpeningForm.skeleton,
    manyWide: ChatOpeningForm.spinner,
  );

  /// An iPhone or iPad.
  static const ChatOpeningPolicy iOS = ChatOpeningPolicy(
    direct: ChatOpeningForm.spinner,
    many: ChatOpeningForm.skeleton,
  );

  /// A desktop app.
  static const ChatOpeningPolicy desktop = ChatOpeningPolicy(
    direct: ChatOpeningForm.none,
    many: ChatOpeningForm.none,
  );

  /// A browser, on any device.
  static const ChatOpeningPolicy web = ChatOpeningPolicy(
    direct: ChatOpeningForm.spinner,
    many: ChatOpeningForm.spinner,
  );

  /// The preset of [platform]; [isWeb] wins over it.
  static ChatOpeningPolicy forPlatform(
    TargetPlatform platform, {
    required bool isWeb,
  }) {
    if (isWeb) return web;
    return switch (platform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => iOS,
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => desktop,
    };
  }

  /// What stands for the messages in a chat of two.
  final ChatOpeningForm direct;

  /// What stands for them in a group or a channel.
  final ChatOpeningForm many;

  /// [many] in a window wider than a phone's; null for the same.
  final ChatOpeningForm? manyWide;

  /// How long an open runs before its form shows. The presets take the
  /// longest a page is held ([HeldOpenPolicy.timeout]): a chat read within it
  /// shows no form, and one that slides in without its rows has it at once. A
  /// host whose own read of the device may take longer gives that time more,
  /// so no form flashes for it.
  final Duration delay;

  /// A copy with the named values replaced.
  ChatOpeningPolicy copyWith({
    ChatOpeningForm? direct,
    ChatOpeningForm? many,
    ChatOpeningForm? manyWide,
    Duration? delay,
  }) => ChatOpeningPolicy(
    direct: direct ?? this.direct,
    many: many ?? this.many,
    manyWide: manyWide ?? this.manyWide,
    delay: delay ?? this.delay,
  );

  /// What stands where the messages go in [phase], in a chat of [kind] and a
  /// window of [width]; [hasWaited] once [delay] has passed.
  ChatOpeningForm formOf(
    ChatOpeningPhase phase, {
    required ChatKind kind,
    required bool hasWaited,
    ChromeWidthClass width = ChromeWidthClass.compact,
  }) => switch ((phase, kind)) {
    (ChatOpeningPhase.opened, _) => ChatOpeningForm.none,
    (ChatOpeningPhase.failed, _) => ChatOpeningForm.failure,
    (ChatOpeningPhase.opening, _) when !hasWaited => ChatOpeningForm.none,
    (ChatOpeningPhase.opening, ChatKind.direct) => direct,
    (ChatOpeningPhase.opening, ChatKind.group || ChatKind.channel) =>
      width == ChromeWidthClass.compact ? many : manyWide ?? many,
  };

  /// What [press] comes to in [phase].
  ChatOpeningAnswer answerTo(ChatOpeningPress press, ChatOpeningPhase phase) =>
      switch ((phase, press)) {
        (ChatOpeningPhase.opened, _) ||
        (
          _,
          ChatOpeningPress.back || ChatOpeningPress.menu,
        ) => ChatOpeningAnswer.run,
        (ChatOpeningPhase.opening, _) => ChatOpeningAnswer.remember,
        (ChatOpeningPhase.failed, _) => ChatOpeningAnswer.absent,
      };
}
