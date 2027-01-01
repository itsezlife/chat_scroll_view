import 'package:chrome_foundation/src/strings/attach_strings.dart';
import 'package:chrome_foundation/src/strings/bulletin_strings.dart';
import 'package:chrome_foundation/src/strings/chat_list_strings.dart';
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

/// All **chrome strings**: grouped, host-provided text for the panel, the
/// composer, the formatting menu, the pointer menu, the pack sheets, the
/// bulletins, the attach sheet, message media, the connection status, the
/// chat list, presence, message notifications, who reacted and assistive
/// technology.
///
/// Labels are never tokens and no package here owns a language: the host fills
/// this from its own localisation or server language packs and supplies it
/// through a `ChromeStringsScope`. English and Russian presets for tests and
/// demos live in `package:chrome_foundation/testing.dart`.
///
/// The UI locale is independent of the search language set.
final class ChromeStrings {
  /// Strings made of the fourteen groups every host has, [record] where the
  /// host records, [player] where it has a player bar, [playerControls]
  /// where it shows a player's controls, [fullPlayer] where it has a full
  /// player, [viewOnce] where it opens messages that play once,
  /// [soundPicker] where the sound of notices is chosen and [speech] where
  /// the user decides about turning speech into text.
  const ChromeStrings({
    required this.panel,
    required this.composer,
    required this.formatting,
    required this.editMenu,
    required this.packSheet,
    required this.bulletin,
    required this.attach,
    required this.media,
    required this.connection,
    required this.chatList,
    required this.presence,
    required this.notification,
    required this.reaction,
    required this.semantics,
    this.record,
    this.player,
    this.playerControls,
    this.fullPlayer,
    this.viewOnce,
    this.soundPicker,
    this.speech,
  });

  /// Panel copy.
  final PanelStrings panel;

  /// Composer copy.
  final ComposerStrings composer;

  /// Formatting menu and list copy.
  final FormattingStrings formatting;

  /// Pointer menu copy of the composer's field.
  final EditMenuStrings editMenu;

  /// Pack sheet copy, and the feedback after a pack is added or removed.
  final PackSheetStrings packSheet;

  /// Bulletin chrome copy: the Undo action and the spoken dismiss.
  final BulletinStrings bulletin;

  /// Attach sheet chrome copy: the discard questions and stock tab labels.
  final AttachStrings attach;

  /// Message media copy: spoken item and card labels, file row words.
  final MediaStrings media;

  /// The connection status a header shows while the app is not online.
  final ConnectionStrings connection;

  /// The chat list's rows, archive row and paging.
  final ChatListStrings chatList;

  /// Send actions, user status, a group's online count and the "last
  /// seen" privacy setting.
  final PresenceStrings presence;

  /// Message notifications: their words, actions, channels and the in-app
  /// banner.
  final NotificationStrings notification;

  /// Who reacted to a message: the menu's row, its page and its dates.
  final ReactionStrings reaction;

  /// The record control; null in a host that does not record.
  final RecordStrings? record;

  /// The player bar; null in a host without one.
  final PlayerStrings? player;

  /// The controls of a player; null in a host that shows none.
  final PlayerControlStrings? playerControls;

  /// The full player; null in a host without one.
  final FullPlayerStrings? fullPlayer;

  /// Messages that play once; null in a host that opens none.
  final ViewOnceStrings? viewOnce;

  /// Choosing the sound of notices; null in a host that offers no choice.
  final SoundPickerStrings? soundPicker;

  /// The speech settings; null in a host without them.
  final SpeechStrings? speech;

  /// Announcements and labels for assistive technology.
  final SemanticsStrings semantics;
}
