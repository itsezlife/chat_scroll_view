import 'package:chat_ui/src/connection/connection_status_line.dart';
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chat_ui/src/presence/status_line_switcher.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// What a chat header's subtitle says, as plain words: a user's status, a
/// group's member count, or a send action with its mark.
@immutable
final class ChatSubtitle {
  /// [text] in the subtitle's quiet colour, or in the activity colour when
  /// [active] ("online").
  const ChatSubtitle(this.text, {this.active = false}) : indicator = null;

  /// A send action: [label]'s words after its mark, in the activity
  /// colour.
  ChatSubtitle.activity(ChatActivityLabel label)
    : text = label.text,
      active = true,
      indicator = label;

  /// The words.
  final String text;

  /// Whether the words take the activity colour: online, or acting.
  final bool active;

  /// The send action shown, with its mark; null for words alone.
  final ChatActivityLabel? indicator;

  @override
  bool operator ==(Object other) =>
      other is ChatSubtitle &&
      other.text == text &&
      other.active == active &&
      other.indicator == indicator;

  @override
  int get hashCode => Object.hash(text, active, indicator);

  @override
  String toString() => 'ChatSubtitle($text, active: $active)';
}

/// A chat header's subtitle: the connection status while the app is not
/// online, else [subtitle] (a send action before a status: the host picks
/// which), changing by [motion].
///
/// The words are one line cut with an ellipsis. A send action shows its
/// looping mark 4 before the words, centred on the line; it and an active
/// status ("online") take [activeColor], other words [color]. Every change
/// (status to send action, to the connection status and back) goes through
/// one [StatusLineSwitcher]: by default the words change at once and the
/// line's width eases, so a header that hugs its title follows.
///
/// Only the connection status is a live region: a send action changes too
/// often to be read out as it does.
class ChatStatusSubtitle extends StatelessWidget {
  /// The subtitle showing [subtitle], or nothing when it is null.
  const ChatStatusSubtitle({
    required this.subtitle,
    this.connection,
    this.motion = StatusLineMotion.android,
    this.style,
    this.color,
    this.activeColor,
    this.group = false,
    super.key,
  });

  /// What the subtitle says while online; null for nothing (a status not
  /// known yet).
  final ChatSubtitle? subtitle;

  /// The shown connection status, which takes the subtitle's place while
  /// not online; null for a header that never shows it.
  final ValueListenable<ConnectionStatus>? connection;

  /// How the line changes.
  final StatusLineMotion motion;

  /// The words' style over the chrome's base style.
  final TextStyle? style;

  /// The quiet words' colour; the palette's muted text by default.
  final Color? color;

  /// An active subtitle's colour; the chat list's activity colour by
  /// default.
  final Color? activeColor;

  /// Whether the chat is a group: the marks sit as in a group's header.
  final bool group;

  @override
  Widget build(BuildContext context) {
    final status = connection;
    if (status == null) return _line(context, ConnectionStatus.online);
    return ValueListenableBuilder<ConnectionStatus>(
      valueListenable: status,
      builder: (context, status, _) => _line(context, status),
    );
  }

  // One switcher for every change, so the connection status, a send action
  // and a status all come and go by the same motion, and nothing eases
  // twice.
  Widget _line(BuildContext context, ConnectionStatus status) {
    final quiet = color ?? ChromeThemeScope.paletteOf(context).onSurfaceMuted;
    final active = activeColor ?? ChromeThemeScope.chatListOf(context).activity;
    final base = ChromeTypography.of(context).merge(style);
    final strings = ChromeStringsScope.connectionOf(context);
    return StatusLineSwitcher(
      motion: motion,
      child: switch ((
        ConnectionStatusLine.labelOf(strings, status),
        subtitle,
      )) {
        (final label?, _) => Semantics(
          key: ValueKey(status),
          container: true,
          liveRegion: true,
          child: _text(label, base.copyWith(color: quiet)),
        ),
        (null, null) => const SizedBox.shrink(key: ValueKey(ChatSubtitle)),
        (null, final shown?) => KeyedSubtree(
          key: ValueKey(shown),
          child: switch (shown.indicator) {
            final label? => ChatActivityText(
              label: label,
              color: active,
              style: base,
              group: group,
            ),
            null => _text(
              shown.text,
              base.copyWith(color: shown.active ? active : quiet),
            ),
          },
        ),
      },
    );
  }

  static Widget _text(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}
