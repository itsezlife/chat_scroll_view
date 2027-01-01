import 'package:chrome_foundation/src/strings/attach_strings.dart';
import 'package:chrome_foundation/src/strings/bulletin_strings.dart';
import 'package:chrome_foundation/src/strings/chat_list_strings.dart';
import 'package:chrome_foundation/src/strings/chrome_strings.dart';
import 'package:chrome_foundation/src/strings/composer_strings.dart';
import 'package:chrome_foundation/src/strings/connection_strings.dart';
import 'package:chrome_foundation/src/strings/edit_menu_strings.dart';
import 'package:chrome_foundation/src/strings/formatting_strings.dart';
import 'package:chrome_foundation/src/strings/full_player_strings.dart';
import 'package:chrome_foundation/src/strings/media_strings.dart';
import 'package:chrome_foundation/src/strings/notification_strings.dart';
import 'package:chrome_foundation/src/strings/pack_sheet_strings.dart';
import 'package:chrome_foundation/src/strings/panel_strings.dart';
import 'package:chrome_foundation/src/strings/player_control_strings.dart';
import 'package:chrome_foundation/src/strings/player_strings.dart';
import 'package:chrome_foundation/src/strings/presence_strings.dart';
import 'package:chrome_foundation/src/strings/reaction_strings.dart';
import 'package:chrome_foundation/src/strings/record_strings.dart';
import 'package:chrome_foundation/src/strings/semantics_strings.dart';
import 'package:chrome_foundation/src/strings/sound_picker_strings.dart';
import 'package:chrome_foundation/src/strings/speech_strings.dart';
import 'package:chrome_foundation/src/strings/view_once_strings.dart';
import 'package:flutter/widgets.dart';

/// The **chrome strings scope**: supplies [ChromeStrings] to the subtree.
///
/// Required. A lookup with no scope above it throws in debug builds; there is
/// no default language to fall back to. The host places one above every
/// chrome widget and rebuilds it with new strings when its locale changes.
///
/// A nested scope replaces the strings for its subtree wholesale.
class ChromeStringsScope extends InheritedWidget {
  /// A scope supplying [strings] to [child].
  const ChromeStringsScope({
    required this.strings,
    required super.child,
    super.key,
  });

  /// The strings below this scope.
  final ChromeStrings strings;

  /// The strings at [context].
  ///
  /// Throws a [FlutterError] in debug builds when no scope exists.
  static ChromeStrings of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ChromeStringsScope>();
    assert(() {
      if (scope == null) {
        throw FlutterError.fromParts([
          ErrorSummary('No ChromeStringsScope above this context.'),
          ErrorDescription(
            'Chrome widgets require a ChromeStringsScope; the package ships '
            'no default language.',
          ),
          ErrorHint(
            'Wrap the chrome in a ChromeStringsScope whose ChromeStrings '
            'come from the host localisation.',
          ),
          context.describeElement('The context used was'),
        ]);
      }
      return true;
    }(), 'No ChromeStringsScope above this context.');
    return scope!.strings;
  }

  /// The panel strings at [context]; see [of].
  static PanelStrings panelOf(BuildContext context) => of(context).panel;

  /// The composer strings at [context]; see [of].
  static ComposerStrings composerOf(BuildContext context) =>
      of(context).composer;

  /// The formatting strings at [context]; see [of].
  static FormattingStrings formattingOf(BuildContext context) =>
      of(context).formatting;

  /// The pointer menu strings at [context]; see [of].
  static EditMenuStrings editMenuOf(BuildContext context) =>
      of(context).editMenu;

  /// The pack sheet strings at [context]; see [of].
  static PackSheetStrings packSheetOf(BuildContext context) =>
      of(context).packSheet;

  /// The bulletin strings at [context]; see [of].
  static BulletinStrings bulletinOf(BuildContext context) =>
      of(context).bulletin;

  /// The attach sheet strings at [context]; see [of].
  static AttachStrings attachOf(BuildContext context) => of(context).attach;

  /// The message media strings at [context]; see [of].
  static MediaStrings mediaOf(BuildContext context) => of(context).media;

  /// The connection strings at [context]; see [of].
  static ConnectionStrings connectionOf(BuildContext context) =>
      of(context).connection;

  /// The chat list strings at [context]; see [of].
  static ChatListStrings chatListOf(BuildContext context) =>
      of(context).chatList;

  /// The presence strings at [context]; see [of].
  static PresenceStrings presenceOf(BuildContext context) =>
      of(context).presence;

  /// The notification strings at [context]; see [of].
  static NotificationStrings notificationOf(BuildContext context) =>
      of(context).notification;

  /// The strings of who reacted at [context]; see [of].
  static ReactionStrings reactionOf(BuildContext context) =>
      of(context).reaction;

  /// The record control's strings at [context]; see [of]. A host that records
  /// supplies `ChromeStrings.record`.
  static RecordStrings recordOf(BuildContext context) {
    final record = of(context).record;
    assert(
      record != null,
      'The record control needs its words: supply ChromeStrings.record.',
    );
    return record!;
  }

  /// The player bar's strings at [context]; see [of]. A host with the bar
  /// supplies `ChromeStrings.player`.
  static PlayerStrings playerOf(BuildContext context) {
    final player = of(context).player;
    assert(
      player != null,
      'The player bar needs its words: supply ChromeStrings.player.',
    );
    return player!;
  }

  /// The strings of a player's controls at [context]; see [of]. A host that
  /// shows them supplies `ChromeStrings.playerControls`.
  static PlayerControlStrings playerControlsOf(BuildContext context) {
    final controls = of(context).playerControls;
    assert(
      controls != null,
      "A player's controls need their words: supply "
      'ChromeStrings.playerControls.',
    );
    return controls!;
  }

  /// The full player's strings at [context]; see [of]. A host with one supplies
  /// `ChromeStrings.fullPlayer`.
  static FullPlayerStrings fullPlayerOf(BuildContext context) {
    final fullPlayer = of(context).fullPlayer;
    assert(
      fullPlayer != null,
      'The full player needs its words: supply ChromeStrings.fullPlayer.',
    );
    return fullPlayer!;
  }

  /// The strings of a message that plays once at [context]; see [of]. A host
  /// that opens them supplies `ChromeStrings.viewOnce`.
  static ViewOnceStrings viewOnceOf(BuildContext context) {
    final viewOnce = of(context).viewOnce;
    assert(
      viewOnce != null,
      'A message that plays once needs its words: supply '
      'ChromeStrings.viewOnce.',
    );
    return viewOnce!;
  }

  /// The strings of choosing the sound of notices at [context]; see [of]. A
  /// host that offers it supplies `ChromeStrings.soundPicker`.
  static SoundPickerStrings soundPickerOf(BuildContext context) {
    final soundPicker = of(context).soundPicker;
    assert(
      soundPicker != null,
      'Choosing a sound needs its words: supply ChromeStrings.soundPicker.',
    );
    return soundPicker!;
  }

  /// The strings of the speech settings at [context]; see [of]. A host that
  /// shows them supplies `ChromeStrings.speech`.
  static SpeechStrings speechOf(BuildContext context) {
    final speech = of(context).speech;
    assert(
      speech != null,
      'The speech settings need their words: supply ChromeStrings.speech.',
    );
    return speech!;
  }

  /// The semantics strings at [context]; see [of].
  static SemanticsStrings semanticsOf(BuildContext context) =>
      of(context).semantics;

  @override
  bool updateShouldNotify(ChromeStringsScope oldWidget) =>
      !identical(strings, oldWidget.strings);
}
