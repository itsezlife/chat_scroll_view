import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatMute;
import 'package:flutter/material.dart';

/// The notifications' choices for one chat: an hour, eight hours, two days,
/// or for good. [show] answers the mute, or null when dismissed.
class ChatMuteChoices extends StatelessWidget {
  /// The choices.
  const ChatMuteChoices({super.key});

  /// The durations offered, before "for good".
  static const List<Duration> durations = [
    Duration(hours: 1),
    Duration(hours: 8),
    Duration(days: 2),
  ];

  /// Key of the choice [index] ([durations], then for good).
  static ValueKey<String> choiceKey(int index) =>
      ValueKey('chat-mute-choice-$index');

  /// Asks how long to mute; answers the mute from [now], or null.
  static Future<ChatMute?> show(BuildContext context, {DateTime? now}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => const ChromeTextRoot(child: ChatMuteChoices()),
    );
    final at = now ?? DateTime.now();
    return switch (picked) {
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
    return SimpleDialog(
      backgroundColor: palette.surfaceRaised,
      title: Text(
        strings.notifications,
        style: base.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: palette.onSurface,
        ),
      ),
      children: [
        for (final (index, label) in labels.indexed)
          SimpleDialogOption(
            key: choiceKey(index),
            onPressed: () => Navigator.of(context).pop(index),
            child: Text(label, style: style),
          ),
      ],
    );
  }
}
