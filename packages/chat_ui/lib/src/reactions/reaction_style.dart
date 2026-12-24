import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuPresentation,
        ChatMessageMenuStripLayout,
        ReactionChipPolicy,
        ReactionChipPolicy$Desktop,
        ReactionChipPolicy$Mobile;
import 'package:chat_ui/src/reactions/reaction_activation_motion.dart';
import 'package:chat_ui/src/reactions/reaction_flight_policy.dart';
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reactors_popup_style.dart';
import 'package:flutter/widgets.dart';

/// The measures and times of a chat's reactions, for each family of
/// platforms: one value a host copies and gives to a [ReactionStyleScope].
/// The colours are the theme's (`ReactionChipTokens`).
///
/// Which family a window takes stays the platform's rule
/// (`ReactionChipsGeometry.policyOf`); the style says what each family is.
@immutable
final class ReactionStyle {
  /// A style; the defaults are the package's.
  const ReactionStyle({
    this.mobile = const ReactionChipPolicy$Mobile(),
    this.desktop = const ReactionChipPolicy$Desktop(),
    this.mobileFlight = const ReactionFlightPolicy$Mobile(),
    this.desktopFlight = const ReactionFlightPolicy$Desktop(),
    this.mobilePicker = const ReactionPickerLayout$Mobile(),
    this.desktopPicker = const ReactionPickerLayout$Desktop(),
    this.mobileActivation = const ReactionActivationMotion.framed(),
    this.desktopActivation = const ReactionActivationMotion.swell(),
    this.reactorsPopup = const ReactorsPopupStyle(),
  });

  /// A phone's chips.
  final ReactionChipPolicy$Mobile mobile;

  /// A desktop's chips.
  final ReactionChipPolicy$Desktop desktop;

  /// A phone's flight.
  final ReactionFlightPolicy$Mobile mobileFlight;

  /// A desktop's flight.
  final ReactionFlightPolicy$Desktop desktopFlight;

  /// A phone's full picker, and the menu's strip it grows from.
  final ReactionPickerLayout$Mobile mobilePicker;

  /// A desktop's full picker, and the menu's strip it grows from.
  final ReactionPickerLayout$Desktop desktopPicker;

  /// How a phone's chip plays its picture as its reaction is chosen.
  final ReactionActivationMotion mobileActivation;

  /// How a desktop's does.
  final ReactionActivationMotion desktopActivation;

  /// The popup of who chose a chip's reaction.
  final ReactorsPopupStyle reactorsPopup;

  /// The chips of [family]'s family in this style.
  ReactionChipPolicy chipsOf(ReactionChipPolicy family) => switch (family) {
    ReactionChipPolicy$Mobile() => mobile,
    ReactionChipPolicy$Desktop() => desktop,
  };

  /// The flight that goes with [chips].
  ReactionFlightPolicy flightOf(ReactionChipPolicy chips) => switch (chips) {
    ReactionChipPolicy$Mobile() => mobileFlight,
    ReactionChipPolicy$Desktop() => desktopFlight,
  };

  /// How a chip of [chips] plays its picture as its reaction is chosen.
  ReactionActivationMotion activationOf(ReactionChipPolicy chips) =>
      switch (chips) {
        ReactionChipPolicy$Mobile() => mobileActivation,
        ReactionChipPolicy$Desktop() => desktopActivation,
      };

  /// The full picker over a menu shown as [presentation].
  ReactionPickerLayout pickerOf(ChatMessageMenuPresentation presentation) =>
      switch (presentation) {
        ChatMessageMenuPresentation.sheet => mobilePicker,
        ChatMessageMenuPresentation.popup => desktopPicker,
      };

  /// The strip of a menu shown as [presentation], for its `stripLayout`.
  ChatMessageMenuStripLayout stripOf(
    ChatMessageMenuPresentation presentation,
  ) => pickerOf(presentation).strip;

  /// This style with the given parts replaced.
  ReactionStyle copyWith({
    ReactionChipPolicy$Mobile? mobile,
    ReactionChipPolicy$Desktop? desktop,
    ReactionFlightPolicy$Mobile? mobileFlight,
    ReactionFlightPolicy$Desktop? desktopFlight,
    ReactionPickerLayout$Mobile? mobilePicker,
    ReactionPickerLayout$Desktop? desktopPicker,
    ReactionActivationMotion? mobileActivation,
    ReactionActivationMotion? desktopActivation,
    ReactorsPopupStyle? reactorsPopup,
  }) => ReactionStyle(
    mobile: mobile ?? this.mobile,
    desktop: desktop ?? this.desktop,
    mobileFlight: mobileFlight ?? this.mobileFlight,
    desktopFlight: desktopFlight ?? this.desktopFlight,
    mobilePicker: mobilePicker ?? this.mobilePicker,
    desktopPicker: desktopPicker ?? this.desktopPicker,
    mobileActivation: mobileActivation ?? this.mobileActivation,
    desktopActivation: desktopActivation ?? this.desktopActivation,
    reactorsPopup: reactorsPopup ?? this.reactorsPopup,
  );
}

/// Gives the reactions below it their [style]; without one they take the
/// default [ReactionStyle]. Put it above the chat, its flight's overlay
/// included.
class ReactionStyleScope extends InheritedWidget {
  /// [style] for [child].
  const ReactionStyleScope({
    required this.style,
    required super.child,
    super.key,
  });

  /// The style.
  final ReactionStyle style;

  /// The style under [context].
  static ReactionStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReactionStyleScope>()?.style ??
      const ReactionStyle();

  @override
  bool updateShouldNotify(ReactionStyleScope oldWidget) =>
      !identical(oldWidget.style, style);
}
