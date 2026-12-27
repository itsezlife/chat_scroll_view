import 'dart:ui' show Offset;

import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:flutter/foundation.dart';

/// Why a view-once item did not open, or could not go on. The host words it on
/// its denial feedback.
enum ViewOnceRefusal {
  /// It plays on another device only.
  elsewhereOnly,

  /// The device's sound is off: it would be spent unheard.
  soundOff,

  /// The screen is being recorded.
  screenRecorded,

  /// A call is on.
  callActive,

  /// A recording holds the microphone.
  microphoneTaken,

  /// The system did not hand over the sound.
  activationFailed,

  /// Its content cannot be read or is of a format nothing here plays.
  unplayable,
}

/// What came of the wish to open a view-once item.
@immutable
sealed class ViewOnceOpening {
  const ViewOnceOpening();

  /// It is open.
  const factory ViewOnceOpening.opened() = ViewOnceOpening$Opened;

  /// It did not open, for [ViewOnceOpening$Refused.reason].
  const factory ViewOnceOpening.refused(ViewOnceRefusal reason) =
      ViewOnceOpening$Refused;

  /// Nothing was done: one is open already or on its way.
  const factory ViewOnceOpening.ignored() = ViewOnceOpening$Ignored;
}

/// See [ViewOnceOpening.opened].
final class ViewOnceOpening$Opened extends ViewOnceOpening {
  /// It is open.
  const ViewOnceOpening$Opened();
}

/// See [ViewOnceOpening.refused].
final class ViewOnceOpening$Refused extends ViewOnceOpening {
  /// It did not open for [reason].
  const ViewOnceOpening$Refused(this.reason);

  /// Why.
  final ViewOnceRefusal reason;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceOpening$Refused && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'ViewOnceOpening.refused(${reason.name})';
}

/// See [ViewOnceOpening.ignored].
final class ViewOnceOpening$Ignored extends ViewOnceOpening {
  /// Nothing was done.
  const ViewOnceOpening$Ignored();
}

/// How a view-once item on its surface goes.
enum ViewOncePhase {
  /// It loads.
  loading,

  /// It sounds.
  playing,

  /// The system holds it: a call came. The user can go on with it once the
  /// sound is free.
  held,
}

/// What closed the surface.
enum ViewOnceEnd {
  /// The item was played to its end.
  finished,

  /// The user closed it.
  closed,

  /// The seconds it had once it was opened are over.
  expired,

  /// The user took a screenshot.
  screenshot,

  /// Another sound took its place.
  stopped,

  /// The message is not there any more.
  gone,

  /// It could not play.
  failed,
}

/// What a view-once surface shows, whatever draws it.
///
/// | State | Means |
/// | --- | --- |
/// | [ViewOnceState.closed] | there is no surface |
/// | [ViewOnceState.shown] | the item plays on it |
/// | [ViewOnceState.leaving] | it is silent and goes away; the skin says when it has left |
@immutable
sealed class ViewOnceState {
  const ViewOnceState();

  /// There is no surface.
  const factory ViewOnceState.closed() = ViewOnceState$Closed;

  /// The item of [request] is on the surface.
  const factory ViewOnceState.shown(
    ViewOnceRequest request, {
    ViewOncePhase phase,
    bool isAsking,
    bool isHintShown,
  }) = ViewOnceState$Shown;

  /// The surface goes away.
  const factory ViewOnceState.leaving(
    ViewOnceRequest request, {
    required ViewOnceEnd end,
    bool isSpent,
    ViewOnceRefusal? refusal,
  }) = ViewOnceState$Leaving;

  /// What is on the surface, or null without one.
  ViewOnceRequest? get request => null;
}

/// See [ViewOnceState.closed].
final class ViewOnceState$Closed extends ViewOnceState {
  /// There is no surface.
  const ViewOnceState$Closed();

  @override
  String toString() => 'ViewOnceState.closed';
}

/// See [ViewOnceState.shown].
final class ViewOnceState$Shown extends ViewOnceState {
  /// The item of [request] is on the surface.
  const ViewOnceState$Shown(
    this.request, {
    this.phase = ViewOncePhase.loading,
    this.isAsking = false,
    this.isHintShown = false,
  });

  @override
  final ViewOnceRequest request;

  /// How it goes.
  final ViewOncePhase phase;

  /// Whether the user is asked if they want to close it; it plays on
  /// meanwhile.
  final bool isAsking;

  /// Whether it is told that the item plays once.
  final bool isHintShown;

  /// This state with some parts replaced.
  ViewOnceState$Shown copyWith({
    ViewOncePhase? phase,
    bool? isAsking,
    bool? isHintShown,
  }) => ViewOnceState$Shown(
    request,
    phase: phase ?? this.phase,
    isAsking: isAsking ?? this.isAsking,
    isHintShown: isHintShown ?? this.isHintShown,
  );

  @override
  bool operator ==(Object other) =>
      other is ViewOnceState$Shown &&
      other.request == request &&
      other.phase == phase &&
      other.isAsking == isAsking &&
      other.isHintShown == isHintShown;

  @override
  int get hashCode => Object.hash(request, phase, isAsking, isHintShown);

  @override
  String toString() =>
      'ViewOnceState.shown(${phase.name}'
      '${isAsking ? ', asking' : ''}${isHintShown ? ', hint' : ''})';
}

/// See [ViewOnceState.leaving].
final class ViewOnceState$Leaving extends ViewOnceState {
  /// The surface goes away, closed by [end].
  const ViewOnceState$Leaving(
    this.request, {
    required this.end,
    this.isSpent = false,
    this.refusal,
  });

  @override
  final ViewOnceRequest request;

  /// What closed it.
  final ViewOnceEnd end;

  /// Whether the message's content is gone with it, so that it does not go
  /// back to its row.
  final bool isSpent;

  /// Why it could not go on, when [end] is [ViewOnceEnd.failed].
  final ViewOnceRefusal? refusal;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceState$Leaving &&
      other.request == request &&
      other.end == end &&
      other.isSpent == isSpent &&
      other.refusal == refusal;

  @override
  int get hashCode => Object.hash(request, end, isSpent, refusal);

  @override
  String toString() =>
      'ViewOnceState.leaving(${end.name}${isSpent ? ', spent' : ''}'
      '${refusal == null ? '' : ', ${refusal!.name}'})';
}

/// How far an open item is from its row.
@immutable
final class ViewOnceAway {
  /// The item [share] of the way, [shift] from where its row has it.
  const ViewOnceAway(this.share, this.shift)
    : assert(share >= 0 && share <= 1, 'A share is in [0, 1].');

  /// In its row.
  static const ViewOnceAway home = ViewOnceAway(0, Offset.zero);

  /// On its surface, or on no way between the two: it does not come from its
  /// row, or does not go back.
  static const ViewOnceAway gone = ViewOnceAway(1, Offset.zero);

  /// 0 in the row, 1 on the surface.
  final double share;

  /// The way it has come, in the window's coordinates.
  final Offset shift;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceAway && other.share == share && other.shift == shift;

  @override
  int get hashCode => Object.hash(share, shift);

  @override
  String toString() => 'ViewOnceAway($share, $shift)';
}
