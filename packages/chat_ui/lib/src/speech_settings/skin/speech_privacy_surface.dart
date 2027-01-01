import 'package:chat_ui/src/route/own_route.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_privacy_picture.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_style.dart';
import 'package:chat_ui/src/speech_settings/speech_privacy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// One thing the privacy text says.
@immutable
final class SpeechPrivacyPoint extends Equatable {
  /// [title], and [text] under it, beside [icon].
  const SpeechPrivacyPoint({
    required this.icon,
    required this.title,
    required this.text,
  });

  /// The stock words about [topic].
  factory SpeechPrivacyPoint.about(
    SpeechPrivacyTopic topic, {
    required SpeechStrings strings,
    required SpeechSettingsStyle style,
  }) {
    final (title, text) = switch (topic) {
      SpeechPrivacyTopic.onDevice => (
        strings.pointDeviceTitle,
        strings.pointDeviceText,
      ),
      SpeechPrivacyTopic.server => (
        strings.pointServerTitle,
        strings.pointServerText,
      ),
      SpeechPrivacyTopic.publicModels => (
        strings.pointPublicModelsTitle,
        strings.pointPublicModelsText,
      ),
      SpeechPrivacyTopic.hostModels => (
        strings.pointHostModelsTitle,
        strings.pointHostModelsText,
      ),
      SpeechPrivacyTopic.ownChoice => (
        strings.pointChoiceTitle,
        strings.pointChoiceText,
      ),
    };
    return SpeechPrivacyPoint(
      icon: style.topicIcons[topic] ?? ChromeIconId.confirm,
      title: title,
      text: text,
    );
  }

  /// What there is to say where recordings [mayLeaveDevice] and the models are
  /// from [origin].
  static List<SpeechPrivacyPoint> of(
    BuildContext context, {
    required SpeechSettingsStyle style,
    required bool mayLeaveDevice,
    SpeechModelOrigin origin = SpeechModelOrigin.publicRepository,
  }) => [
    for (final topic in SpeechPrivacyTopic.of(
      mayLeaveDevice: mayLeaveDevice,
      origin: origin,
    ))
      SpeechPrivacyPoint.about(
        topic,
        strings: ChromeStringsScope.speechOf(context),
        style: style,
      ),
  ];

  /// Its glyph.
  final ChromeIconId icon;

  /// What it says in a few words.
  final String title;

  /// The same in full.
  final String text;

  @override
  List<Object?> get props => [icon, title, text];
}

/// The text about what becomes of speech and where the models come from: a
/// sheet in a compact window, a box in a wider one.
///
/// It informs and asks for nothing: no answer is taken or kept.
class SpeechPrivacySurface extends StatelessWidget {
  /// The text of [points].
  const SpeechPrivacySurface({
    required this.points,
    required this.onDone,
    this.mayLeaveDevice = false,
    this.style = const SpeechSettingsStyle(),
    this.physics,
    super.key,
  });

  /// What it says.
  final List<SpeechPrivacyPoint> points;

  /// Closes it.
  final VoidCallback onDone;

  /// Whether a server may hear recordings, which the title tells.
  final bool mayLeaveDevice;

  /// How it looks.
  final SpeechSettingsStyle style;

  /// How the words scroll in a low window; the button stays under them.
  final ScrollPhysics? physics;

  /// The key of its button.
  static const ValueKey<String> doneKey = ValueKey('speech-privacy-done');

  /// Opens it over [context]; completes once it has gone.
  static Future<void> open(
    BuildContext context, {
    required List<SpeechPrivacyPoint> points,
    bool mayLeaveDevice = false,
    SpeechSettingsStyle style = const SpeechSettingsStyle(),
  }) {
    final barrier = style.colors(ChromeThemeScope.paletteOf(context)).barrier;
    final look = style.privacy;
    Widget text(BuildContext context, [ScrollPhysics? physics]) =>
        SpeechPrivacySurface(
          physics: physics,
          points: points,
          mayLeaveDevice: mayLeaveDevice,
          style: style,
          onDone: () => OwnRoute.leave(context),
        );
    if (ChromeWidthClass.of(context).isCompact) {
      return ChromeSheetRoute.show<void>(
        context,
        opening: look.opening,
        barrierColor: barrier,
        builder: (context) => ChromeSheet.builder(
          grabHandle: true,
          radius: look.radius,
          maxWidth: look.sheetMaxWidth,
          builder: text,
        ),
      );
    }
    return ChromeBoxLayer.open<void>(
      context,
      barrierColor: barrier,
      barrierLabel: ChromeStringsScope.speechOf(context).privacyDone,
      transitionDuration: ChromeMotionScope.of(
        context,
      ).speed.scale(look.boxOpening),
      builder: (context) => ChromeTextRoot(
        child: Builder(
          builder: (context) => ChromeBox(
            maxWidth: look.maxWidth,
            maxHeight: MediaQuery.sizeOf(context).height - look.boxMargin,
            child: text(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    final base = ChromeTypography.of(context);
    final colors = style.colors(ChromeThemeScope.paletteOf(context));
    final look = style.privacy;
    final words = SingleChildScrollView(
      physics: physics,
      padding: look.padding.copyWith(bottom: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SpeechPrivacyPicture(style: style),
          SizedBox(height: look.pictureGap),
          Semantics(
            header: true,
            child: Text(
              mayLeaveDevice
                  ? strings.privacyServerTitle
                  : strings.privacyTitle,
              textAlign: TextAlign.center,
              style: base.copyWith(
                fontSize: look.titleSize,
                fontWeight: look.titleWeight,
                color: colors.text,
              ),
            ),
          ),
          SizedBox(height: look.titleGap),
          for (final point in points)
            Padding(
              padding: EdgeInsets.only(bottom: look.pointGap),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChromeIcon(
                      point.icon,
                      size: look.pointGlyph,
                      color: colors.accent,
                    ),
                    SizedBox(width: look.pointGlyphGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            point.title,
                            style: base.copyWith(
                              fontSize: look.pointTitleSize,
                              fontWeight: look.pointTitleWeight,
                              color: colors.text,
                            ),
                          ),
                          SizedBox(height: look.pointTextGap),
                          Text(
                            point.text,
                            style: base.copyWith(
                              fontSize: look.pointTextSize,
                              height: look.pointTextHeight,
                              color: colors.second,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: words),
        Padding(
          padding: EdgeInsets.fromLTRB(
            look.padding.left,
            look.buttonGap,
            look.padding.right,
            look.padding.bottom + MediaQuery.paddingOf(context).bottom,
          ),
          child: ChromePillButton(
            key: doneKey,
            onPressed: onDone,
            padding: look.buttonPadding,
            height: look.buttonHeight,
            fill: colors.accent,
            child: Text(
              strings.privacyDone,
              style: base.copyWith(
                fontSize: look.buttonTextSize,
                fontWeight: look.buttonWeight,
                color: colors.onAccent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
