import 'dart:async';

import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reactors_popup_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// What stands behind the popup of who chose a chip's reaction on a phone:
/// the chat's blurred still with the chip cut out of it, so that the chip
/// itself stays sharp, and the reaction's picture, which grows out of the
/// chip's to its place and plays over and over there.
///
/// It takes no press: the popup over it does. [close] plays it back,
/// [cancel] takes it away at once.
final class ReactorsPopupBackdrop {
  ReactorsPopupBackdrop._(this._scrim);

  /// Puts the backdrop over [context]'s overlay; call it before the popup
  /// is, whose picture must not be in the still. [picture] is the chip's
  /// own, [place] where the large one goes; null shows none.
  factory ReactorsPopupBackdrop.show(
    BuildContext context, {
    required ReactorsPopupStyle style,
    required Reaction reaction,
    required ReactionSet set,
    required Rect chip,
    required Rect picture,
    required Rect? place,
  }) {
    final scrim = ChromeScrimController(context, preset: style.scrim);
    final scopes = ChromeOverlayScopes.capture(context);
    final content = ContentAssetProvider.maybeOf(context);
    final view = _Backdrop(
      scrim: scrim,
      reaction: reaction,
      set: set,
      chip: chip,
      picture: picture,
      place: place,
    );
    final entry = OverlayEntry(
      builder: (_) => scopes.wrap(
        ChromeTextRoot(
          child: switch (content) {
            final content? => ContentAssetProvider(scope: content, child: view),
            null => view,
          },
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    unawaited(
      scrim.done.then((_) {
        entry
          ..remove()
          ..dispose();
      }),
    );
    return ReactorsPopupBackdrop._(scrim);
  }

  final ChromeScrimController _scrim;

  /// Whether the chat is blurred; else the popup dims it itself.
  bool get isBlurred => _scrim.still != null;

  /// Fades it out, the picture back into the chip's.
  void close() => _scrim.close();

  /// Takes it away at once: the chat is covered.
  void cancel() => _scrim.cancel();
}

class _Backdrop extends StatefulWidget {
  const _Backdrop({
    required this.scrim,
    required this.reaction,
    required this.set,
    required this.chip,
    required this.picture,
    required this.place,
  });

  final ChromeScrimController scrim;
  final Reaction reaction;
  final ReactionSet set;
  final Rect chip;
  final Rect picture;
  final Rect? place;

  @override
  State<_Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<_Backdrop>
    with SingleTickerProviderStateMixin {
  // On the scrim's own times, so the two come and go as one.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.scrim.preset.dimFade.duration,
    reverseDuration: widget.scrim.preset.dimFadeOut.duration,
  );
  late final CurvedAnimation _shown = CurvedAnimation(
    parent: _controller,
    curve: widget.scrim.preset.dimFade.curve,
    reverseCurve: widget.scrim.preset.dimFadeOut.curve,
  );

  @override
  void initState() {
    super.initState();
    widget.scrim.addListener(_onScrim);
    unawaited(_controller.forward());
  }

  @override
  void dispose() {
    widget.scrim.removeListener(_onScrim);
    _shown.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScrim() {
    if (widget.scrim.isClosing) unawaited(_controller.reverse());
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipPath(
            clipper: _ChipCut(widget.chip),
            child: ChromeScrim(
              controller: widget.scrim,
              child: const SizedBox.shrink(),
            ),
          ),
          if (widget.place case final place?)
            Positioned.fromRect(
              rect: place,
              child: AnimatedBuilder(
                animation: _shown,
                builder: (context, child) {
                  final shown = _shown.value;
                  final now = Rect.lerp(widget.picture, place, shown)!;
                  final offset = now.topLeft - place.topLeft;
                  return Transform(
                    transform:
                        Matrix4.translationValues(offset.dx, offset.dy, 0)
                          ..scaleByDouble(
                            now.width / place.width,
                            now.height / place.height,
                            1,
                            1,
                          ),
                    child: Opacity(
                      opacity: shown.clamp(0.0, 1.0),
                      child: child,
                    ),
                  );
                },
                child: _picture(context, place.width),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _picture(BuildContext context, double extent) => switch ((
    ContentAssetProvider.maybeOf(context),
    widget.set.contentOf(widget.reaction, ReactionRole.activate),
  )) {
    (final scope?, final content?) => ContentAssetView(
      content: content,
      scope: scope,
      preset: ContentAssetPresets.keyboardCell(
        extent: extent,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        animate: !MediaQuery.disableAnimationsOf(context),
      ),
    ),
    _ => ReactionPicture(
      reaction: widget.reaction,
      set: widget.set,
      extent: extent,
      animate: true,
    ),
  };
}

/// All but [chip], a pill.
class _ChipCut extends CustomClipper<Path> {
  const _ChipCut(this.chip);

  final Rect chip;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRRect(RRect.fromRectAndRadius(chip, Radius.circular(chip.height / 2)));

  @override
  bool shouldReclip(_ChipCut oldClipper) => oldClipper.chip != chip;
}
