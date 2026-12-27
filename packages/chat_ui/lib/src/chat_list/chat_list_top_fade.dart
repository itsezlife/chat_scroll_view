import 'package:flutter/widgets.dart';

/// The list's colour behind the cards at the top of a chat list (the folder
/// tabs, what plays), over the rows: all but whole from the top down
/// [solid], then falling to nothing over [height], so no row is read above
/// or beside a card, and a card's glass still sees the rows through its
/// lower half.
///
/// The folder tabs draw their own; a host with more cards under them lays
/// one down to the last card.
class ChatListTopFade extends StatelessWidget {
  /// A fade of [color].
  const ChatListTopFade({
    required this.color,
    this.solid = 7,
    this.height = 36,
    super.key,
  });

  /// The list's colour.
  final Color color;

  /// How far down the fade holds.
  final double solid;

  /// How far under [solid] it falls to nothing.
  final double height;

  /// The fade's alpha where it holds (about 91 %); it falls through 0xC0 and
  /// 0x90 to none, evenly.
  static const int solidAlpha = 0xE8;

  Color _at(int alpha) => color.withValues(alpha: color.a * alpha / 0xFF);

  @override
  Widget build(BuildContext context) {
    final all = solid + height;
    if (all <= 0) return const SizedBox.shrink();
    final step = height / 3;
    return IgnorePointer(
      child: SizedBox(
        height: all,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _at(solidAlpha),
                _at(solidAlpha),
                _at(0xC0),
                _at(0x90),
                _at(0),
              ],
              stops: [
                0,
                solid / all,
                (solid + step) / all,
                (solid + step * 2) / all,
                1,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
