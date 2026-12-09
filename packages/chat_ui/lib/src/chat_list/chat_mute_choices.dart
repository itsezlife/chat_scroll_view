import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatMute;
import 'package:flutter/widgets.dart';

/// The notifications' choices for one chat, as a sheet from the bottom
/// ([ChromeSheetRoute]): a title, then an hour, eight hours, two days, and
/// for good. [show] answers the mute, or null when dismissed.
class ChatMuteChoices extends StatelessWidget {
  /// The choices; [onPick] gets the index of the one tapped ([durations],
  /// then for good).
  const ChatMuteChoices({required this.onPick, super.key});

  /// The durations offered, before "for good".
  static const List<Duration> durations = [
    Duration(hours: 1),
    Duration(hours: 8),
    Duration(days: 2),
  ];

  /// How long the sheet takes to open and to close.
  static const ChromeSheetOpening opening = ChromeSheetOpening.slide(
    open: Duration(milliseconds: 300),
    close: Duration(milliseconds: 200),
  );

  /// The dim behind it.
  static const Color barrier = Color(0x66000000);

  /// Key of the choice [index] ([durations], then for good).
  static ValueKey<String> choiceKey(int index) =>
      ValueKey('chat-mute-choice-$index');

  /// Called with the index of the choice tapped.
  final ValueChanged<int> onPick;

  /// Asks how long to mute; answers the mute from [now], or null.
  static Future<ChatMute?> show(BuildContext context, {DateTime? now}) async {
    var picked = false;
    final index = await ChromeSheetRoute.show<int>(
      context,
      opening: opening,
      barrierColor: barrier,
      builder: (context) => ChatMuteChoices(
        onPick: (index) {
          // A burst of taps picks once.
          if (picked) return;
          picked = true;
          Navigator.of(context).pop(index);
        },
      ),
    );
    final at = now ?? DateTime.now();
    return switch (index) {
      null => null,
      final index when index < durations.length => ChatMute.forDuration(
        durations[index],
        now: at,
      ),
      _ => ChatMute.forever,
    };
  }

  /// [duration] in words, as a mute's choice ("Mute for 8 hours") or alone
  /// ([asDuration]: "8 hours").
  static String wordsOf(
    ChatListActionStrings strings,
    Duration duration, {
    bool asDuration = false,
  }) => duration.inHours % 24 == 0
      ? strings.muteForDays(duration.inDays, asDuration: asDuration)
      : strings.muteForHours(duration.inHours, asDuration: asDuration);

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context).actions;
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final style = base.copyWith(fontSize: 16, color: palette.onSurface);
    final labels = [
      for (final duration in durations) wordsOf(strings, duration),
      strings.muteForever,
    ];
    return Align(
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            top: 8,
            bottom: MediaQuery.paddingOf(context).bottom + 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(21, 12, 21, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    strings.notifications,
                    style: base.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.onSurface,
                    ),
                  ),
                ),
              ),
              for (final (index, label) in labels.indexed)
                Semantics(
                  button: true,
                  child: ChromeInk(
                    key: choiceKey(index),
                    color: palette.onSurface.withAlpha(0x14),
                    onTap: () => onPick(index),
                    child: Container(
                      height: 48,
                      alignment: AlignmentDirectional.centerStart,
                      padding: const EdgeInsets.symmetric(horizontal: 21),
                      child: Text(label, style: style),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
