import 'package:content_model/content_model.dart' show ToneRules;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// When what is chosen in a sound picker is saved.
enum SoundPickerSaves {
  /// With each choice.
  atOnce,

  /// When the user confirms; leaving in another way changes nothing.
  onConfirm,

  /// As the picker is left, in any way.
  onLeave,
}

/// What a platform decides about choosing the sound of a notice.
///
/// | | Android | iOS | Desktop | Web |
/// | --- | --- | --- | --- | --- |
/// | [saves] | on leaving | on confirm | on confirm | at once |
/// | [offersTones] | yes | yes | yes | no: the default or none |
/// | [offersVolume] | no | no | yes | no |
/// | [defaultFollowsKind] | no | yes | no | no |
/// | [choosesAdded] | no | no | yes | no |
///
/// What a file must be to be added is the tone catalogue's to say
/// (`ToneCatalog.rules`).
@immutable
final class SoundPickerPolicy {
  /// Creates a policy.
  const SoundPickerPolicy({
    this.saves = SoundPickerSaves.onConfirm,
    this.offersTones = true,
    this.offersVolume = false,
    this.leastVolume = 0.01,
    this.defaultFollowsKind = false,
    this.choosesAdded = false,
    this.tapWindow = const Duration(milliseconds: 400),
  }) : assert(leastVolume >= 0 && leastVolume <= 1, 'a volume is 0 to 1');

  /// The preset of [platform].
  static SoundPickerPolicy of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// What a file must be on [platform] to be added as a tone, unless the host
  /// has rules of its own.
  static ToneRules toneRulesOf(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => ToneRules.android,
    SoundPlatform.ios => ToneRules.ios,
    SoundPlatform.desktop => ToneRules.desktop,
    SoundPlatform.web => ToneRules.web,
  };

  /// Android's.
  static const SoundPickerPolicy android = SoundPickerPolicy(
    saves: SoundPickerSaves.onLeave,
  );

  /// iOS's.
  static const SoundPickerPolicy ios = SoundPickerPolicy(
    defaultFollowsKind: true,
  );

  /// The desktop's.
  static const SoundPickerPolicy desktop = SoundPickerPolicy(
    offersVolume: true,
    choosesAdded: true,
  );

  /// The browser's, on any device.
  static const SoundPickerPolicy web = SoundPickerPolicy(
    saves: SoundPickerSaves.atOnce,
    offersTones: false,
  );

  /// When a choice is saved.
  final SoundPickerSaves saves;

  /// Whether the tones of the catalogue are listed beside the default and
  /// none.
  final bool offersTones;

  /// Whether the volume can be set.
  final bool offersVolume;

  /// The quietest a sound can be set to: no sound is a choice of its own.
  final double leastVolume;

  /// Whether choosing the default for a chat makes it follow its kind again.
  /// Otherwise the app's own sound is a choice for the chat, whatever its
  /// kind has.
  final bool defaultFollowsKind;

  /// Whether a tone the user adds is chosen by it.
  final bool choosesAdded;

  /// A tap on a row this soon after the last tap on it does nothing, so that
  /// a burst is heard once.
  final Duration tapWindow;

  /// This policy with the given values replaced.
  SoundPickerPolicy copyWith({
    SoundPickerSaves? saves,
    bool? offersTones,
    bool? offersVolume,
    double? leastVolume,
    bool? defaultFollowsKind,
    bool? choosesAdded,
    Duration? tapWindow,
  }) => SoundPickerPolicy(
    saves: saves ?? this.saves,
    offersTones: offersTones ?? this.offersTones,
    offersVolume: offersVolume ?? this.offersVolume,
    leastVolume: leastVolume ?? this.leastVolume,
    defaultFollowsKind: defaultFollowsKind ?? this.defaultFollowsKind,
    choosesAdded: choosesAdded ?? this.choosesAdded,
    tapWindow: tapWindow ?? this.tapWindow,
  );

  @override
  bool operator ==(Object other) =>
      other is SoundPickerPolicy &&
      other.saves == saves &&
      other.offersTones == offersTones &&
      other.offersVolume == offersVolume &&
      other.leastVolume == leastVolume &&
      other.defaultFollowsKind == defaultFollowsKind &&
      other.choosesAdded == choosesAdded &&
      other.tapWindow == tapWindow;

  @override
  int get hashCode => Object.hash(
    saves,
    offersTones,
    offersVolume,
    leastVolume,
    defaultFollowsKind,
    choosesAdded,
    tapWindow,
  );
}
