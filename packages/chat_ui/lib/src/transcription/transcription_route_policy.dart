import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SpeechFailure, SpeechPlace;

/// Why a recogniser would not take a recording; null when it would.
typedef SpeechRefusalOf = SpeechFailure? Function();

/// Where a recording is heard.
///
/// | The recording | [device] (the default) | [deviceThenServer] | [serverThenDevice] |
/// | --- | --- | --- | --- |
/// | The device takes it | device | device | server; device where the server refuses it |
/// | The device refuses it | nowhere | server | server |
/// | Only a server is wired | server | server | server |
/// | Of a secret chat | device, or nowhere | device, or nowhere | device, or nowhere |
///
/// The answer is read before a recording is heard. Nothing moves to another
/// place once a recogniser has begun and failed.
///
/// A host that wires a server alone has said with that that recordings may go
/// there. One that has a recogniser on the device gives it on every platform,
/// also where its library is missing: there it refuses each recording, and the
/// policy decides.
@immutable
final class TranscriptionRoutePolicy {
  /// Tries [places] in order.
  const TranscriptionRoutePolicy(this.places);

  /// The device alone.
  static const TranscriptionRoutePolicy device = TranscriptionRoutePolicy([
    SpeechPlace.device,
  ]);

  /// The device; a server for what the device cannot hear at all.
  static const TranscriptionRoutePolicy deviceThenServer =
      TranscriptionRoutePolicy([SpeechPlace.device, SpeechPlace.server]);

  /// A server; the device for what may not go there or is not taken.
  static const TranscriptionRoutePolicy serverThenDevice =
      TranscriptionRoutePolicy([SpeechPlace.server, SpeechPlace.device]);

  /// Where a recording may be heard, the first choice first. A place that is
  /// not here is not asked.
  final List<SpeechPlace> places;

  /// Where a recording is heard, by the recognisers that are [wired]. A server
  /// that may not have it is not even asked whether it would.
  TranscriptionRoute routeOf(
    Map<SpeechPlace, SpeechRefusalOf> wired, {
    required bool isSecret,
  }) {
    var reason = const SpeechFailure.unavailable();
    final isServerAlone =
        wired.length == 1 && wired.containsKey(SpeechPlace.server);
    for (final place in isServerAlone ? const [SpeechPlace.server] : places) {
      if (isSecret && place == SpeechPlace.server) continue;
      final refusalOf = wired[place];
      if (refusalOf == null) continue;
      final refusal = refusalOf();
      if (refusal == null) return TranscriptionRoute.to(place);
      if (reason == const SpeechFailure.unavailable()) reason = refusal;
    }
    return TranscriptionRoute.nowhere(reason);
  }

  @override
  bool operator ==(Object other) =>
      other is TranscriptionRoutePolicy && listEquals(other.places, places);

  @override
  int get hashCode => Object.hashAll(places);

  @override
  String toString() =>
      'TranscriptionRoutePolicy(${places.map((place) => place.name).join(', ')})';
}

/// What a [TranscriptionRoutePolicy] answers.
@immutable
sealed class TranscriptionRoute {
  const TranscriptionRoute();

  /// It is heard at [place].
  const factory TranscriptionRoute.to(SpeechPlace place) =
      TranscriptionRoute$To;

  /// It is not heard, for [reason].
  const factory TranscriptionRoute.nowhere(SpeechFailure reason) =
      TranscriptionRoute$Nowhere;
}

/// See [TranscriptionRoute.to].
final class TranscriptionRoute$To extends TranscriptionRoute {
  /// See [TranscriptionRoute.to].
  const TranscriptionRoute$To(this.place);

  /// Where.
  final SpeechPlace place;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionRoute$To && other.place == place;

  @override
  int get hashCode => Object.hash(TranscriptionRoute$To, place);

  @override
  String toString() => 'TranscriptionRoute.to(${place.name})';
}

/// See [TranscriptionRoute.nowhere].
final class TranscriptionRoute$Nowhere extends TranscriptionRoute {
  /// See [TranscriptionRoute.nowhere].
  const TranscriptionRoute$Nowhere(this.reason);

  /// Why: the first recogniser's words that say more than that it is not there.
  final SpeechFailure reason;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionRoute$Nowhere && other.reason == reason;

  @override
  int get hashCode => Object.hash(TranscriptionRoute$Nowhere, reason);

  @override
  String toString() => 'TranscriptionRoute.nowhere($reason)';
}
