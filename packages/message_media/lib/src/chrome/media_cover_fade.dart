import 'package:flutter/widgets.dart';

/// The fade of a cover that rides a flying picture, offered to the cover.
///
/// A layer that fades a cover as large as the screen is drawn aside first and
/// then blended, in every frame of the flight. A cover that can draw itself at
/// an [opacity] takes the fade over ([take]) for as long as it is in the tree,
/// and the surface that offers it leaves its layer out ([isTaken]). One that
/// does not know about it is faded by the surface, as anything else.
final class MediaCoverFade {
  /// Offers [opacity].
  MediaCoverFade(this.opacity);

  /// The fade offered to [context], or null.
  static MediaCoverFade? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaCoverFadeScope>()?.fade;

  /// How opaque the cover is.
  final Animation<double> opacity;

  int _takers = 0;

  /// Whether the cover draws itself at [opacity].
  bool get isTaken => _takers > 0;

  /// The caller draws itself at [opacity] from now on; pair with [leave] as it
  /// is deactivated.
  void take() => _takers++;

  /// The counterpart of [take].
  void leave() => _takers--;
}

/// Offers [fade] to the cover in [child].
class MediaCoverFadeScope extends InheritedWidget {
  /// Offers [fade] to [child].
  const MediaCoverFadeScope({
    required this.fade,
    required super.child,
    super.key,
  });

  /// What is offered.
  final MediaCoverFade fade;

  @override
  bool updateShouldNotify(MediaCoverFadeScope oldWidget) =>
      oldWidget.fade != fade;
}
