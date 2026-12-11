import 'package:flutter/widgets.dart';

/// The soft shadow under an opaque header bar, [extent] tall, darkest at
/// its top: what a header casts on the content scrolled under it.
///
/// [opacity] fades it (0 paints nothing); the host drives it from whether
/// its content has left its top. The shadow takes no hits.
class ChromeHeaderShadow extends StatelessWidget {
  /// A shadow at [opacity].
  const ChromeHeaderShadow({this.opacity = 1, super.key});

  /// The shadow's height.
  static const double extent = 3;

  /// The shadow's alpha down its three rows at full opacity: the header
  /// shadow's image (32, 18 and 4 out of 255 a third of the way each)
  /// drawn at half its alpha.
  static const List<int> alphas = [16, 9, 2];

  /// How strongly the shadow shows, 0 to 1.
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      height: extent,
      width: double.infinity,
      child: opacity <= 0
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  // Three bands of the image, each held a third of the way.
                  stops: const [0, 1 / 3, 1 / 3, 2 / 3, 2 / 3, 1],
                  colors: [
                    for (final alpha in alphas) ...[
                      Color.fromARGB((alpha * opacity).round(), 0, 0, 0),
                      Color.fromARGB((alpha * opacity).round(), 0, 0, 0),
                    ],
                  ],
                ),
              ),
            ),
    ),
  );
}
