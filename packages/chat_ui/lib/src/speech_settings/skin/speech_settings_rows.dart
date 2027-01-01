import 'package:chat_ui/src/speech_settings/skin/speech_settings_slots.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// A row of the speech settings: words, a second line, something at either
/// end, and the press.
class SpeechSettingsTile extends StatelessWidget {
  /// A row of [view] with [words].
  const SpeechSettingsTile({
    required this.view,
    required this.words,
    this.second,
    this.leading,
    this.trailing,
    this.onTap,
    this.color,
    this.isLeadingKept = false,
    super.key,
  });

  /// What it is of.
  final SpeechSettingsView view;

  /// Its words.
  final String words;

  /// The line under them.
  final Widget? second;

  /// Before them.
  final Widget? leading;

  /// At the row's end.
  final Widget? trailing;

  /// Called on a tap; null takes none.
  final VoidCallback? onTap;

  /// The colour of the words; null for a row's.
  final Color? color;

  /// Whether the words stand as in a row with [leading] when it has none.
  final bool isLeadingKept;

  /// The style of a second line in [view], under [context].
  static TextStyle secondStyleOf(
    BuildContext context,
    SpeechSettingsView view,
  ) => ChromeTypography.of(
    context,
  ).copyWith(fontSize: view.style.secondSize, color: view.colors.second);

  @override
  Widget build(BuildContext context) {
    final SpeechSettingsView(:style, :colors) = view;
    final hasLeading = leading != null || isLeadingKept;
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: style.rowHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: style.inset,
          end: style.inset,
          top: style.verticalPadding,
          bottom: style.verticalPadding,
        ),
        child: Row(
          children: [
            if (hasLeading)
              SizedBox(
                width: style.textInset - style.inset,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: leading,
                ),
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    words,
                    style: ChromeTypography.of(context).copyWith(
                      fontSize: style.textSize,
                      color: color ?? colors.text,
                    ),
                  ),
                  if (second case final second?)
                    Padding(
                      padding: EdgeInsets.only(top: style.secondGap),
                      child: DefaultTextStyle(
                        style: secondStyleOf(context, view),
                        child: second,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing case final trailing?) ...[
              SizedBox(width: style.trailingGap),
              trailing,
            ],
          ],
        ),
      ),
    );
    return switch (onTap) {
      final onTap? => ChromeInk(
        color: colors.press,
        hoverColor: colors.hover,
        onTap: onTap,
        child: row,
      ),
      null => row,
    };
  }
}

/// The stock section: words over the rows, the rows on a card, quiet words
/// under them.
class SpeechSettingsSection extends StatelessWidget {
  /// A section of [rows].
  const SpeechSettingsSection({
    required this.view,
    required this.rows,
    this.title,
    this.footer,
    super.key,
  });

  /// What it is of.
  final SpeechSettingsView view;

  /// The rows, from the top.
  final List<Widget> rows;

  /// Over them.
  final String? title;

  /// Under them.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final SpeechSettingsView(:style, :colors) = view;
    return Padding(
      padding: EdgeInsets.only(bottom: style.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title case final title?)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      style.inset,
                      style.headingTop,
                      style.inset,
                      style.headingBottom,
                    ),
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: ChromeTypography.of(context).copyWith(
                          fontSize: style.headingSize,
                          fontWeight: style.headingWeight,
                          color: colors.heading,
                        ),
                      ),
                    ),
                  ),
                ...rows,
              ],
            ),
          ),
          if (footer case final footer?)
            Padding(
              padding: EdgeInsets.fromLTRB(
                style.inset,
                style.footerTop,
                style.inset,
                0,
              ),
              child: Text(
                footer,
                style: SpeechSettingsTile.secondStyleOf(context, view),
              ),
            ),
        ],
      ),
    );
  }
}

/// The row of what becomes of speech, which opens the privacy text.
class SpeechPrivacyRow extends StatelessWidget {
  /// The row of [view].
  const SpeechPrivacyRow({required this.view, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    final mayLeave = view.state.mayLeaveDevice;
    return Semantics(
      button: true,
      child: SpeechSettingsTile(
        view: view,
        words: mayLeave ? strings.serverTitle : strings.privateTitle,
        leading: ChromeIcon(
          mayLeave ? ChromeIconId.openExternal : ChromeIconId.lock,
          size: view.style.markSize,
          color: view.colors.accent,
        ),
        second: Text.rich(
          TextSpan(
            text: mayLeave ? strings.serverText : strings.privateText,
            children: [
              const TextSpan(text: ' '),
              TextSpan(
                // Kept whole at the end of a line.
                text: strings.learnMore.replaceAll(' ', '\u00A0'),
                style: TextStyle(color: view.colors.accent),
              ),
            ],
          ),
        ),
        onTap: view.openPrivacy,
      ),
    );
  }
}

/// The switch of writing a recording down while it is made.
class SpeechLiveTextRow extends StatelessWidget {
  /// The row of [view].
  const SpeechLiveTextRow({required this.view, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    final isOn = view.state.liveText ?? false;
    return MergeSemantics(
      child: Semantics(
        toggled: isOn,
        child: SpeechSettingsTile(
          view: view,
          words: strings.liveText,
          second: Text(strings.liveTextHint),
          trailing: SpeechSwitch(view: view, isOn: isOn),
          onTap: () => view.settings.writeLiveText(on: !isOn),
        ),
      ),
    );
  }
}

/// The choice of no language: it is told from the sound.
class SpeechDetectionRow extends StatelessWidget {
  /// The row of [view].
  const SpeechDetectionRow({required this.view, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        checked: view.state.detectsLanguage,
        child: SpeechSettingsTile(
          view: view,
          words: strings.detectLanguage,
          second: Text(strings.detectLanguageHint),
          leading: SpeechMark(view: view, isChosen: view.state.detectsLanguage),
          onTap: view.settings.detectLanguage,
        ),
      ),
    );
  }
}

/// Deletes every language, once the user has said yes.
class SpeechDeleteAllRow extends StatelessWidget {
  /// The row of [view].
  const SpeechDeleteAllRow({required this.view, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: SpeechSettingsTile(
      view: view,
      words: ChromeStringsScope.speechOf(context).deleteAll,
      color: view.colors.danger,
      onTap: view.askToDeleteAll,
    ),
  );
}

/// Has recordings heard at [place].
class SpeechPlaceRow extends StatelessWidget {
  /// The row of [place] in [view].
  const SpeechPlaceRow({required this.view, required this.place, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  /// Where.
  final SpeechPlace place;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    final isChosen = view.state.place == place;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: isChosen,
        child: SpeechSettingsTile(
          view: view,
          words: switch (place) {
            SpeechPlace.device => strings.onDevice,
            SpeechPlace.server => strings.onServer,
          },
          leading: SpeechMark(view: view, isChosen: isChosen),
          onTap: () => view.settings.hearAt(place),
        ),
      ),
    );
  }
}

/// What tells that a row is chosen: a check, and nothing where it is not.
class SpeechMark extends StatelessWidget {
  /// The mark of a row of [view].
  const SpeechMark({required this.view, required this.isChosen, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  /// Whether the row is chosen.
  final bool isChosen;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: isChosen ? 1 : 0,
    duration: ChromeMotionScope.of(context).speed.scale(view.style.change),
    child: ChromeIcon(
      ChromeIconId.confirm,
      size: view.style.markSize,
      color: view.colors.accent,
    ),
  );
}

/// The state of a switch; the row around it takes the press.
class SpeechSwitch extends StatelessWidget {
  /// A switch that is [isOn].
  const SpeechSwitch({required this.view, required this.isOn, super.key});

  /// What it is of.
  final SpeechSettingsView view;

  /// Whether it is on.
  final bool isOn;

  @override
  Widget build(BuildContext context) {
    final SpeechSettingsView(:colors, style: SpeechSettingsStyle(:toggle)) =
        view;
    final change = ChromeMotionScope.of(context).speed.scale(view.style.change);
    return AnimatedContainer(
      duration: change,
      width: toggle.width,
      height: toggle.height,
      padding: EdgeInsets.all(toggle.gap),
      decoration: BoxDecoration(
        color: isOn
            ? colors.accent
            : colors.idle.withValues(alpha: toggle.offAlpha),
        borderRadius: BorderRadius.circular(toggle.height / 2),
      ),
      child: AnimatedAlign(
        duration: change,
        curve: toggle.curve,
        alignment: isOn
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isOn ? colors.onAccent : colors.card,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(dimension: toggle.knob),
        ),
      ),
    );
  }
}
