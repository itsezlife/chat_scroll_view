import 'dart:ui' show Color, PointerDeviceKind;

import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeTapTiming;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/message_media_hit_part.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:mpx_core/mpx_core.dart'
    show AssetLoadState, AssetTransfer$Sent, MediaStatus, MediaStatusIcon;

/// Where a tap cancels an item that is loading, in normal mode.
enum MediaLoadingTap {
  /// Only on the status control; a tap on the picture opens the viewer.
  statusOnly,

  /// Anywhere on the picture, as on the status control.
  anywhere,
}

/// Where a tap cancels an item whose message is sending, in normal mode.
enum MediaSendingTap {
  /// Only on the status control; a tap on the picture does nothing, and the
  /// viewer does not open.
  statusOnly,

  /// Anywhere on the picture, as on the status control.
  anywhere,
}

/// What a tap on a media part does in normal mode: what message media
/// performs for a `ChatBodyPartActivated` naming one of its items.
enum MediaPartAction {
  /// The host's viewer opens on the item (`MessageMediaView.onOpenViewer`).
  openViewer,

  /// The item's content downloads (the retry of a failed one too).
  download,

  /// The item's download stops, keeping the stages it reached.
  cancel,

  /// The item's hidden spoiler is revealed, and nothing else.
  reveal,

  /// The item starts, pauses or goes on (`MediaItemPlayback.toggle`).
  toggle,

  /// The item's position moves to where the tap is
  /// (`MediaItemPlayback.seek`).
  seek,

  /// The item plays at the next speed, or the host's menu of speeds opens
  /// (`MediaRowSpeed.next`, `MediaItemPlayback.setSpeed`).
  speed,

  /// The item's transcript is asked for, opened or closed
  /// (`MediaTranscripts.tap`).
  transcript,

  /// The item is not played here: the host tells why
  /// (`MessageMediaView.onPlaybackRefused`).
  refuse,

  /// Nothing: the part is the viewport's (the options affordance opens the
  /// message menu, the transcript is text of the message).
  none,
}

/// The cell-local hover highlight over an item under the mouse: a [color]
/// laid over the item, fading in and out over [duration].
@immutable
final class MediaHoverLook {
  /// A highlight of [color] fading over [duration].
  const MediaHoverLook({
    this.color = const Color(0x14000000),
    this.duration = const Duration(milliseconds: 200),
  });

  /// The colour laid over the hovered item.
  final Color color;

  /// How long the highlight takes to come in or go.
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      other is MediaHoverLook &&
      other.color == color &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(MediaHoverLook, color, duration);
}

/// How message media answers taps, the mouse and repeated activations in
/// normal mode, per platform family; message selection is the viewport's,
/// where every part toggles the message.
///
/// | | Android | iOS | Desktop | Web |
/// | --- | --- | --- | --- | --- |
/// | Tap on a loading item ([loadingTap]) | cancels through the status control only | cancels anywhere on the picture | cancels anywhere on the picture | cancels anywhere on the picture |
/// | Tap on a sending item ([sendingTap]) | the picture does nothing, the status control cancels | the same | cancels anywhere on the picture | a mouse as the desktop, a finger or pen as Android ([touchSendingTap]) |
/// | Tap on a single item whose upload finished while its message waits for the server (`AssetTransfer.sent`, the cross over a full ring) | as a sending item | the same | the same | the same |
/// | Tap on an item whose own upload finished while its album sends (`AssetTransfer.sent`, the sent check) | nothing, on the picture or the check | the same | the same | the same |
/// | Tap on a file row whose control offers download ([actionOf]'s `fileRow`) | downloads | the same | the same | the same |
/// | Tap on a file row that loads | nothing (its control cancels) | cancels | cancels | cancels |
/// | Tap on a row that plays ([actionOf]'s `control`) | as on its play control | the same | the same | the same |
/// | Tap on its seek line | moves the position | the same | the same | the same |
/// | Tap on its speed button | the next speed, or the menu (`MediaRowSpeed.tap`) | the same | the same | the same |
/// | Tap that would play an item seen or heard once ([actionOf]'s `once`) | opens its own surface, as the viewer | the same | the same | refused: it plays elsewhere |
/// | Tap on a photo or video that goes after it is opened, not here yet | downloads; while it loads, as [loadingTap] | the same | the same | refused: it opens elsewhere |
/// | Click cursor over a part ([clickCursor]) | no | no | yes, plain in selection | with a mouse ([hoverNeedsMouse]) |
/// | Hover ([hover]) | none | none | cell-local highlight, 200 ms | the same, with a mouse |
/// | Repeated activation ([activationGuard]) | dropped for 400 ms | the same | the same | the same |
///
/// A double tap acts as over any bubble on the platform and a long press,
/// a secondary click or the options affordance open the message menu: both
/// are the viewport's, not this policy's.
@immutable
final class MediaGesturePolicy {
  /// A policy with the given values; each defaults to Android's.
  const MediaGesturePolicy({
    this.loadingTap = MediaLoadingTap.statusOnly,
    this.sendingTap = MediaSendingTap.statusOnly,
    this.touchSendingTap,
    this.clickCursor = false,
    this.hover,
    this.activationGuard = ChromeTapTiming.repeatGuard,
    this.hoverNeedsMouse = false,
  });

  /// Android: a loading picture opens the viewer, the status control
  /// cancels; a sending picture does nothing; no cursor, no hover.
  const MediaGesturePolicy.android() : this();

  /// iOS: a tap anywhere on a loading picture cancels it; on a sending one
  /// only the status control acts.
  const MediaGesturePolicy.ios() : this(loadingTap: MediaLoadingTap.anywhere);

  /// Desktop: a click anywhere on a loading or sending picture cancels it,
  /// the click cursor over every part, and the hover highlight.
  const MediaGesturePolicy.desktop()
    : this(
        loadingTap: MediaLoadingTap.anywhere,
        sendingTap: MediaSendingTap.anywhere,
        clickCursor: true,
        hover: const MediaHoverLook(),
      );

  /// The web: the desktop's cursor and highlight, but only for a pointer of
  /// the mouse's input class; a tap is the same with any pointer.
  ///
  /// A browser runs on touch screens and with a mouse alike, and one device
  /// may have both, so the class comes from each hover event's pointer kind
  /// (`ChromeInputClass.fromPointerKind`), not from the platform: a hovering
  /// stylus or a touch screen shows no highlight and no click cursor. A
  /// sending picture follows the same class: a mouse cancels from anywhere on
  /// it, a finger or pen only from the status control.
  const MediaGesturePolicy.web()
    : this(
        loadingTap: MediaLoadingTap.anywhere,
        sendingTap: MediaSendingTap.anywhere,
        touchSendingTap: MediaSendingTap.statusOnly,
        clickCursor: true,
        hover: const MediaHoverLook(),
        hoverNeedsMouse: true,
      );

  /// Where a tap cancels a loading item.
  final MediaLoadingTap loadingTap;

  /// Where a tap cancels an item whose message sends.
  final MediaSendingTap sendingTap;

  /// [sendingTap] for a pointer of the touch input class, or null for the
  /// same as [sendingTap].
  final MediaSendingTap? touchSendingTap;

  /// Whether the mouse cursor turns into the click cursor over a part
  /// outside message selection.
  final bool clickCursor;

  /// The highlight over the item under the mouse, or null for none.
  final MediaHoverLook? hover;

  /// How long after an accepted activation of a message's media a further
  /// one is dropped (reported as `media` / `activationDropped`): a burst of
  /// taps opens the viewer once, and a double tap on the status control
  /// does not download and cancel at once.
  final Duration activationGuard;

  /// Whether [hover] and [clickCursor] answer only a pointer of the mouse's
  /// input class ([hoversWith]); otherwise any hovering pointer does.
  final bool hoverNeedsMouse;

  /// Whether a hovering pointer of [kind] gets [hover] and [clickCursor].
  ///
  /// A kind of no input class (`PointerDeviceKind.unknown`) counts as a
  /// mouse: hover events come from hovering devices.
  bool hoversWith(PointerDeviceKind kind) =>
      !hoverNeedsMouse ||
      (ChromeInputClass.fromPointerKind(kind) ?? ChromeInputClass.mouse) ==
          ChromeInputClass.mouse;

  /// What a normal-mode tap on [part] of an item in [state] does, by a
  /// pointer of [pointer]'s kind.
  ///
  /// The status control downloads content that waits for the user or failed
  /// and cancels one that loads; content of a sending item cancels where
  /// [sendingTap] says so and does nothing otherwise; content cancels a
  /// load where [loadingTap] says so and opens the viewer otherwise.
  ///
  /// An item whose own upload finished while the rest of its album sends
  /// (`AssetTransfer.sent` with [sentCheck], under the sent check) has
  /// nothing of its own left to cancel and is not yet the chat's to open: a
  /// tap on its picture or its check does nothing until the album is
  /// published. A single item that is sent shows the upload's cross until
  /// the server answers, and a tap on it acts as on a sending item's.
  ///
  /// A [fileRow] (a file stack's row, not a picture box) answers a tap on
  /// the row as its control would while the control offers download: a
  /// file not here is fetched, not opened, on every platform. While it
  /// loads, a row cancels where [loadingTap] says the content cancels and
  /// does nothing otherwise; there is no viewer to open on bytes that are
  /// not here.
  ///
  /// A row that plays gives its [control] (`MediaRowPolicy.controlOf`): its
  /// play control, and a tap elsewhere on the row, does what the control
  /// shows. A load or an upload the control would stop is stopped from the
  /// rest of the row only where [loadingTap] and [sendingTap] say so.
  ///
  /// An item seen or heard [once] never plays in its row: what would start
  /// it opens the host's surface, or is refused, as the policy says
  /// (`MediaRowPolicy.viewOnce`).
  MediaPartAction actionOf(
    MediaPart part,
    AssetLoadState state, {
    PointerDeviceKind pointer = PointerDeviceKind.mouse,
    bool sentCheck = false,
    bool fileRow = false,
    MediaStatus? control,
    MediaViewOncePlay? once,
  }) => switch (part) {
    MediaPart.spoiler => MediaPartAction.reveal,
    MediaPart.seek => MediaPartAction.seek,
    MediaPart.speed => MediaPartAction.speed,
    MediaPart.transcriptButton => MediaPartAction.transcript,
    MediaPart.options || MediaPart.transcriptText => MediaPartAction.none,
    MediaPart.status || MediaPart.content || MediaPart.control
        when sentCheck && state.transfer is AssetTransfer$Sent =>
      MediaPartAction.none,
    MediaPart.control => _controlActionOf(control, once),
    MediaPart.content
        when control != null && control.icon != MediaStatusIcon.cancel =>
      _controlActionOf(control, once),
    MediaPart.status || MediaPart.content
        when once == MediaViewOncePlay.elsewhere && !state.status().upload =>
      MediaPartAction.refuse,
    MediaPart.status => switch (state.status().icon) {
      MediaStatusIcon.download => MediaPartAction.download,
      MediaStatusIcon.cancel => MediaPartAction.cancel,
      // The sent check has no action.
      MediaStatusIcon.check => MediaPartAction.none,
      MediaStatusIcon.play ||
      MediaStatusIcon.pause ||
      MediaStatusIcon.none => MediaPartAction.openViewer,
    },
    MediaPart.content when state.status().upload =>
      _sendingTapOf(pointer) == MediaSendingTap.anywhere
          ? MediaPartAction.cancel
          : MediaPartAction.none,
    MediaPart.content
        when (fileRow || once != null) &&
            state.status().icon == MediaStatusIcon.download =>
      MediaPartAction.download,
    MediaPart.content
        when loadingTap == MediaLoadingTap.anywhere &&
            state.transfer.isActive =>
      MediaPartAction.cancel,
    MediaPart.content
        when (fileRow || once != null) && state.transfer.isActive =>
      MediaPartAction.none,
    MediaPart.content => MediaPartAction.openViewer,
  };

  static MediaPartAction _controlActionOf(
    MediaStatus? control,
    MediaViewOncePlay? once,
  ) => switch (control?.icon) {
    MediaStatusIcon.play || MediaStatusIcon.pause => switch (once) {
      null => MediaPartAction.toggle,
      MediaViewOncePlay.ownSurface => MediaPartAction.openViewer,
      MediaViewOncePlay.elsewhere => MediaPartAction.refuse,
    },
    MediaStatusIcon.download => MediaPartAction.download,
    MediaStatusIcon.cancel => MediaPartAction.cancel,
    MediaStatusIcon.check ||
    MediaStatusIcon.none ||
    null => MediaPartAction.none,
  };

  MediaSendingTap _sendingTapOf(PointerDeviceKind pointer) =>
      ChromeInputClass.fromPointerKind(pointer) == ChromeInputClass.touch
      ? touchSendingTap ?? sendingTap
      : sendingTap;

  /// A copy with the given values replaced; [hover] is replaced only when
  /// [replaceHover] is set, so it can be cleared.
  MediaGesturePolicy copyWith({
    MediaLoadingTap? loadingTap,
    MediaSendingTap? sendingTap,
    MediaSendingTap? touchSendingTap,
    bool? clickCursor,
    MediaHoverLook? hover,
    bool replaceHover = false,
    Duration? activationGuard,
    bool? hoverNeedsMouse,
  }) => MediaGesturePolicy(
    loadingTap: loadingTap ?? this.loadingTap,
    sendingTap: sendingTap ?? this.sendingTap,
    touchSendingTap: touchSendingTap ?? this.touchSendingTap,
    clickCursor: clickCursor ?? this.clickCursor,
    hover: replaceHover || hover != null ? hover : this.hover,
    activationGuard: activationGuard ?? this.activationGuard,
    hoverNeedsMouse: hoverNeedsMouse ?? this.hoverNeedsMouse,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaGesturePolicy &&
      other.loadingTap == loadingTap &&
      other.sendingTap == sendingTap &&
      other.touchSendingTap == touchSendingTap &&
      other.clickCursor == clickCursor &&
      other.hover == hover &&
      other.activationGuard == activationGuard &&
      other.hoverNeedsMouse == hoverNeedsMouse;

  @override
  int get hashCode => Object.hash(
    MediaGesturePolicy,
    loadingTap,
    sendingTap,
    touchSendingTap,
    clickCursor,
    hover,
    activationGuard,
    hoverNeedsMouse,
  );
}
