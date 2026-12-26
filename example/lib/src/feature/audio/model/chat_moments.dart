import 'package:chrome_foundation/chrome_foundation.dart';

/// The moments of the app's own that are felt, beside the chrome's.
abstract final class ChatMoments {
  /// Something of the panel was picked: an emoji, a sticker.
  static const ChromeMoment contentPicked = ChromeMoment('contentPicked');

  /// The panel's delete key took a character away.
  static const ChromeMoment textDeleted = ChromeMoment('textDeleted');

  /// The panel's recents were cleared.
  static const ChromeMoment recentsCleared = ChromeMoment('recentsCleared');

  /// A reaction's effect starts at its chip.
  static const ChromeMoment reactionLanded = ChromeMoment('reactionLanded');

  /// A link in a message was held.
  static const ChromeMoment linkHeld = ChromeMoment('linkHeld');

  /// Code in a message was held, which copies it.
  static const ChromeMoment codeHeld = ChromeMoment('codeHeld');

  /// A selection was asked to grow past what it holds.
  static const ChromeMoment selectionFull = ChromeMoment('selectionFull');

  /// All of them.
  static const List<ChromeMoment> values = [
    contentPicked,
    textDeleted,
    recentsCleared,
    reactionLanded,
    linkHeld,
    codeHeld,
    selectionFull,
  ];

  /// [table] with their rows. A desktop, where the chrome's held menu is not
  /// felt either, feels none.
  static ChromeCueTable over(ChromeCueTable table) {
    const light = ChromeCue(haptic: ChromeHapticKind.light);
    const medium = ChromeCue(haptic: ChromeHapticKind.medium);
    const full = ChromeCue(
      haptic: ChromeHapticKind.error,
      pattern: ChromeHapticPattern([
        Duration.zero,
        Duration(milliseconds: 200),
      ]),
    );
    const selection = ChromeCue(haptic: ChromeHapticKind.selection);
    return table.withRows(
      table[ChromeMoment.menuHeld].haptic == null
          ? {for (final moment in values) moment: ChromeCue.none}
          : const {
              contentPicked: selection,
              textDeleted: selection,
              recentsCleared: medium,
              reactionLanded: medium,
              linkHeld: light,
              codeHeld: light,
              selectionFull: full,
            },
    );
  }
}
