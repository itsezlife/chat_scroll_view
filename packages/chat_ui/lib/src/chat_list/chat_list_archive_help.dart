import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// What the archive is, as a sheet from the bottom ([ChromeSheetRoute] over
/// a [ChromeSheet]) a host shows the first time the archive opens: the
/// archive glyph in an [iconSize] circle of the accent, the title, a line
/// on what happens to an archived chat that receives a message, two
/// sections (how chats move in and out, how the archive row hides), and
/// "Got it". A pull down or a tap on the dim closes it, as "Got it" does.
///
/// The host decides when: once per device, and not for an empty archive.
class ChatListArchiveHelp extends StatelessWidget {
  /// The sheet's body; [onDone] closes it.
  const ChatListArchiveHelp({required this.onDone, super.key});

  /// Called by "Got it".
  final VoidCallback onDone;

  /// How long the sheet takes to open and to close.
  static const ChromeSheetOpening opening = ChromeSheetOpening.slide(
    open: Duration(milliseconds: 300),
    close: Duration(milliseconds: 200),
  );

  /// The dim behind it.
  static const Color barrier = Color(0x66000000);

  /// The circle's diameter.
  static const double iconSize = 80;

  /// The widest the content grows.
  static const double maxWidth = 400;

  /// Key of "Got it".
  static const ValueKey<String> doneKey = ValueKey('chat-archive-help-done');

  /// Shows the sheet over [context]'s navigator; completes once it has
  /// gone.
  static Future<void> show(BuildContext context) {
    var done = false;
    return ChromeSheetRoute.show<void>(
      context,
      opening: opening,
      barrierColor: barrier,
      builder: (context) => ChatListArchiveHelp(
        onDone: () {
          // A burst of taps closes once.
          if (done) return;
          done = true;
          Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context).archive.help;
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return ChromeSheet(
      maxWidth: maxWidth,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconSize,
            height: iconSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
            child: ChromeIcon(
              ChromeIconId.archive,
              size: 40,
              color: palette.onAccent,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              strings.title,
              textAlign: TextAlign.center,
              style: base.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: palette.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.subtitle,
            textAlign: TextAlign.center,
            style: base.copyWith(fontSize: 14, color: palette.onSurfaceMuted),
          ),
          const SizedBox(height: 20),
          _Section(
            icon: ChromeIconId.archive,
            title: strings.archivedTitle,
            text: strings.archivedText,
          ),
          const SizedBox(height: 16),
          _Section(
            icon: ChromeIconId.moveUp,
            title: strings.hidingTitle,
            text: strings.hidingText,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ChromePillButton(
              key: doneKey,
              onPressed: onDone,
              padding: 16,
              height: 48,
              fill: palette.accent,
              child: Text(
                strings.done,
                textAlign: TextAlign.center,
                style: base.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.onAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// One section: a glyph at the start, its title and its line.
class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.text});

  final ChromeIconId icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChromeIcon(icon, size: 24, color: palette.onSurface),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: base.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: base.copyWith(
                  fontSize: 14,
                  color: palette.onSurfaceMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
