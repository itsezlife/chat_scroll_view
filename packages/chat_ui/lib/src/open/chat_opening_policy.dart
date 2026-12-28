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

  /// The messages sent meanwhile, alone.
  sent,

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

/// Where a message sent before the chat is there shows meanwhile.
enum ChatOpeningSent {
  /// Nowhere: its row comes with the chat's others.
  withChat,

  /// Over the composer at once, alone: the form gives way to it.
  alone,

  /// Over the composer at once. A spinner gives way to it; the shapes of
  /// messages stay, above it.
  underSkeleton,
}

/// What a chat's page shows and takes before the chat is there.
///
/// The page's chrome never waits for the messages: the header and the composer
/// are whole and do at once what they always do, and only the message area
/// has a form of its own.
///
/// | Phase | Message area | Back, menu | Search, field, panel, attach |
/// | --- | --- | --- | --- |
/// | opening | [direct] or [many], once [delay] has passed | there | there |
/// | failed | what went wrong | there | absent |
/// | opened | the messages | there | there |
///
/// | Preset | A chat of two | A group or channel | A message sent meanwhile |
/// | --- | --- | --- | --- |
/// | Android | spinner | skeleton; a spinner in a wide window | at once, under the skeleton or in the spinner's place |
/// | iOS | spinner | skeleton | at once, in the form's place |
/// | desktop | wallpaper | wallpaper | with the chat |
/// | web | spinner | spinner | with the chat |
@immutable
class ChatOpeningPolicy {
  /// A policy of [direct] in a chat of two and [many] in the others,
  /// [manyWide] where the window is not a phone's ([many] when null). A
  /// message sent meanwhile shows as [sent] says.
  const ChatOpeningPolicy({
    required this.direct,
    required this.many,
    this.manyWide,
    this.sent = ChatOpeningSent.withChat,
    this.delay = HeldOpenPolicy.timeout,
  });

  /// An Android phone or tablet.
  static const ChatOpeningPolicy android = ChatOpeningPolicy(
    direct: ChatOpeningForm.spinner,
    many: ChatOpeningForm.skeleton,
    manyWide: ChatOpeningForm.spinner,
    sent: ChatOpeningSent.underSkeleton,
  );

  /// An iPhone or iPad.
  static const ChatOpeningPolicy iOS = ChatOpeningPolicy(
    direct: ChatOpeningForm.spinner,
    many: ChatOpeningForm.skeleton,
    sent: ChatOpeningSent.alone,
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

  /// Where a message sent meanwhile shows.
  final ChatOpeningSent sent;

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
    ChatOpeningSent? sent,
    Duration? delay,
  }) => ChatOpeningPolicy(
    direct: direct ?? this.direct,
    many: many ?? this.many,
    manyWide: manyWide ?? this.manyWide,
    sent: sent ?? this.sent,
    delay: delay ?? this.delay,
  );

  /// What stands where the messages go in [phase], in a chat of [kind] and a
  /// window of [width]; [hasWaited] once [delay] has passed, [hasSent] once
  /// a message was sent.
  ChatOpeningForm formOf(
    ChatOpeningPhase phase, {
    required ChatKind kind,
    required bool hasWaited,
    bool hasSent = false,
    ChromeWidthClass width = ChromeWidthClass.compact,
  }) {
    final waiting = switch (kind) {
      _ when !hasWaited => ChatOpeningForm.none,
      ChatKind.direct => direct,
      ChatKind.group || ChatKind.channel =>
        width == ChromeWidthClass.compact ? many : manyWide ?? many,
    };
    return switch (phase) {
      ChatOpeningPhase.opened => ChatOpeningForm.none,
      ChatOpeningPhase.failed => ChatOpeningForm.failure,
      ChatOpeningPhase.opening when !hasSent => waiting,
      ChatOpeningPhase.opening => switch (sent) {
        ChatOpeningSent.withChat => waiting,
        ChatOpeningSent.underSkeleton
            when waiting == ChatOpeningForm.skeleton =>
          waiting,
        ChatOpeningSent.alone ||
        ChatOpeningSent.underSkeleton => ChatOpeningForm.sent,
      },
    };
  }

  /// Whether the page has the control of [press] in [phase].
  bool has(ChatOpeningPress press, ChatOpeningPhase phase) =>
      phase != ChatOpeningPhase.failed ||
      switch (press) {
        ChatOpeningPress.back || ChatOpeningPress.menu => true,
        ChatOpeningPress.search ||
        ChatOpeningPress.field ||
        ChatOpeningPress.panel ||
        ChatOpeningPress.attach => false,
      };
}
