import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:chat_ui/src/reactions/reactors_people.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// The message menu's row of who reacted: how many reactions the message
/// has and the pictures of its latest reactors, up to three. A press opens
/// `ReactorsMenuPage`.
///
/// The host shows it where [MessageReactors.hasMenuRow], measured by the
/// menu's own [style]. With one kind of reaction on the message its picture
/// takes the icon's place.
class ReactorsMenuRow extends StatelessWidget {
  /// The row of [reactors].
  const ReactorsMenuRow({
    required this.reactors,
    required this.people,
    required this.onTap,
    this.style = ChromeMenuStyle.standard,
    this.colors,
    super.key,
  });

  /// Whose row.
  final MessageReactors reactors;

  /// Names and pictures.
  final ReactorPeople people;

  /// The row was pressed.
  final VoidCallback onTap;

  /// The measures of the menu's rows.
  final ChromeMenuStyle style;

  /// The colours of the menu's rows; the glass menu's when null.
  final ChromeMenuColors? colors;

  static const double _personSize = 24;
  static const double _personStep = 12;
  static const double _ring = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors =
        this.colors ??
        ChromeMenuColors.glass(ChromeThemeScope.paletteOf(context));
    final label = ChromeStringsScope.reactionOf(
      context,
    ).reactions(reactors.reactions.total);
    // The newest first, each person once.
    final latest = {
      for (final reactor in reactors.reactions.recent.reversed)
        reactors.personOf(reactor),
    }.toList();
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: ChromeInk(
        color: colors.press,
        onTap: onTap,
        child: SizedBox(
          height: style.rowHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: style.rowInset),
            child: Row(
              children: [
                SizedBox(
                  width: style.labelInset,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: switch (reactors.reactions.counts) {
                      [ReactionCount(:final reaction)] => ReactionPicture(
                        reaction: reaction,
                        set: people.set,
                        extent: style.iconSize,
                      ),
                      _ => ChromeIcon(
                        ChromeIconId.reaction,
                        size: style.iconSize,
                        color: colors.icon,
                      ),
                    },
                  ),
                ),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: ChromeTypography.of(
                      context,
                    ).copyWith(fontSize: style.fontSize, color: colors.text),
                  ),
                ),
                if (latest.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: _personSize + _personStep * (latest.length - 1),
                    height: _personSize,
                    child: Stack(
                      children: [
                        for (var i = latest.length - 1; i >= 0; i--)
                          PositionedDirectional(
                            start: _personStep * i,
                            child: ClipPath(
                              clipper: i == 0
                                  ? const _PersonClipper()
                                  : _PersonClipper(
                                      over: switch (Directionality.of(
                                        context,
                                      )) {
                                        TextDirection.ltr => -_personStep,
                                        TextDirection.rtl => _personStep,
                                      },
                                    ),
                              child: people.personBuilder(
                                context,
                                latest[i],
                                _personSize,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round picture, the one [over] pixels aside cut out of it with a ring.
class _PersonClipper extends CustomClipper<Path> {
  const _PersonClipper({this.over});

  final double? over;

  @override
  Path getClip(Size size) {
    final round = Path()..addOval(Offset.zero & size);
    return switch (over) {
      final over? => Path.combine(
        PathOperation.difference,
        round,
        Path()
          ..addOval((Offset(over, 0) & size).inflate(ReactorsMenuRow._ring)),
      ),
      null => round,
    };
  }

  @override
  bool shouldReclip(_PersonClipper oldClipper) => oldClipper.over != over;
}
