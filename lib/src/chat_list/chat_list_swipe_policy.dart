import 'package:chat_scroll_view/src/chat_list/chat_swipe_action.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, immutable;

/// How a chat list's rows swipe on one platform: whether they do, the
/// commit rule, which pointers swipe, and the default action. The gesture
/// rules only; the motion is the skin's.
///
/// | Preset | Rows swipe | Default action | Trackpad |
/// | --- | --- | --- | --- |
/// | [$Android] | yes, one action from the end edge | change folder with folders, else archive | no |
/// | [$IOS] | as [$Android] (one gesture core, one look) | as [$Android] | no |
/// | [$Desktop] | yes, one quick action | none (off until the user picks one) | yes |
/// | [none] | no | none | — |
/// | [$Web] | [$Android] for touch at compact width, else [none] | | |
///
/// The swipe comes from the row's end edge: the finger moves toward the
/// start (left in left-to-right text), and in right-to-left text the swipe
/// is mirrored when [mirrorInRtl].
@immutable
final class ChatListSwipePolicy {
  /// A policy with every rule given or defaulted to Android's.
  const ChatListSwipePolicy({
    this.swipes = true,
    this.threshold = defaultThreshold,
    this.flingVelocity = defaultFlingVelocity,
    this.trackpad = false,
    this.mirrorInRtl = true,
    this.feelsThreshold = true,
    this.offByDefault = false,
  });

  /// The share of the row's width past which a release commits: 0.45.
  static const double defaultThreshold = 0.45;

  /// The release speed along the swipe that commits short of the
  /// threshold, in physical pixels per second: 3500.
  static const double defaultFlingVelocity = 3500;

  /// Android's: one action from the end edge, by touch.
  static const ChatListSwipePolicy $Android = ChatListSwipePolicy();

  /// iOS takes Android's one action and look.
  static const ChatListSwipePolicy $IOS = ChatListSwipePolicy();

  /// Desktop's quick action: off until the user picks one, by touch and
  /// trackpad pans.
  static const ChatListSwipePolicy $Desktop = ChatListSwipePolicy(
    trackpad: true,
    offByDefault: true,
  );

  /// No swipe at all.
  static const ChatListSwipePolicy none = ChatListSwipePolicy(swipes: false);

  /// The web's: rows swipe as on Android only for a touch pointer in a
  /// compact window, never by the desktop preset.
  static ChatListSwipePolicy $Web({
    required bool compact,
    required bool touch,
  }) => compact && touch ? $Android : none;

  /// The preset of [platform]; on the [web], by the window's width class
  /// ([compact]) and the input class ([touch]).
  static ChatListSwipePolicy forPlatform(
    TargetPlatform platform, {
    bool web = false,
    bool compact = true,
    bool touch = true,
  }) {
    if (web) return $Web(compact: compact, touch: touch);
    return switch (platform) {
      TargetPlatform.android || TargetPlatform.fuchsia => $Android,
      TargetPlatform.iOS => $IOS,
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => $Desktop,
    };
  }

  /// Whether rows swipe at all.
  final bool swipes;

  /// The share of the row's width past which a release commits.
  final double threshold;

  /// The release speed along the swipe, faster along it than across, that
  /// commits short of [threshold]: physical pixels per second.
  final double flingVelocity;

  /// Whether a trackpad's two-finger pan swipes a row.
  final bool trackpad;

  /// Whether the swipe mirrors in right-to-left text (from the left edge).
  final bool mirrorInRtl;

  /// Whether crossing the threshold, either way, is felt.
  final bool feelsThreshold;

  /// Whether the action is none until the user picks one.
  final bool offByDefault;

  /// The action of a list whose user picked none yet: change folder when
  /// the account has [filters], else archive; none when rows do not swipe
  /// or the platform starts with the action off.
  ChatSwipeAction defaultAction({required bool filters}) {
    if (!swipes || offByDefault) return ChatSwipeAction.none;
    return filters ? ChatSwipeAction.changeFolder : ChatSwipeAction.archive;
  }

  @override
  bool operator ==(Object other) =>
      other is ChatListSwipePolicy &&
      other.swipes == swipes &&
      other.threshold == threshold &&
      other.flingVelocity == flingVelocity &&
      other.trackpad == trackpad &&
      other.mirrorInRtl == mirrorInRtl &&
      other.feelsThreshold == feelsThreshold &&
      other.offByDefault == offByDefault;

  @override
  int get hashCode => Object.hash(
    swipes,
    threshold,
    flingVelocity,
    trackpad,
    mirrorInRtl,
    feelsThreshold,
    offByDefault,
  );
}
