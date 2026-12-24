import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageTapBarrier;
import 'package:chat_ui/src/reactions/reaction_chip_place.dart';
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// A long press on the chip of [reaction], [chip] its rectangle on the
/// screen.
typedef ReactionChipLongPress = void Function(Reaction reaction, Rect chip);

/// A message's reactions under it: a chip per reaction, its picture and its
/// count, the user's own in the chosen colours, wrapping at the width given.
///
/// It draws the effective reactions it is given (the server's picture with
/// the user's pending choice over it) and changes nothing itself: a press is
/// reported, and what it does is the host's (`ReactionTap`). A press is not
/// guarded: each one of a burst is reported, and the host sends the last set
/// once.
///
/// The chips are in `ReactionChipOrder`'s order. The row keeps the order it
/// last drew, so give each message's row a state of its own.
///
/// A mouse press on a chip is not a press on the message
/// ([ChatMessageTapBarrier]).
class ReactionChips extends StatefulWidget {
  /// The chips of [reactions].
  const ReactionChips({
    required this.reactions,
    required this.set,
    required this.kind,
    required this.place,
    this.onPressed,
    this.onLongPress,
    super.key,
  });

  /// The message's effective reactions.
  final MessageReactions reactions;

  /// What a reaction is drawn with: its still content, or the emoji's own
  /// glyph without one.
  final ReactionSet set;

  /// The kind of the message's chat, which orders the chips.
  final ChatKind kind;

  /// Where the row is.
  final ReactionChipPlace place;

  /// Called for each press on a chip. Null leaves the press to the message
  /// (while messages are being selected).
  final ValueChanged<Reaction>? onPressed;

  /// Called for a long press on a chip; null leaves it to the message.
  final ReactionChipLongPress? onLongPress;

  /// The key of the chip of [reaction].
  static ValueKey<Reaction> chipKey(Reaction reaction) => ValueKey(reaction);

  @override
  State<ReactionChips> createState() => _ReactionChipsState();
}

class _ReactionChipsState extends State<ReactionChips> {
  late List<ReactionCount> _counts = _ordered(const []);

  List<ReactionCount> _ordered(List<ReactionCount> drawn) =>
      ReactionChipOrder.of(
        widget.reactions,
        kind: widget.kind,
        lastDrawn: [for (final count in drawn) count.reaction],
      );

  @override
  void didUpdateWidget(ReactionChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reactions != widget.reactions ||
        oldWidget.kind != widget.kind) {
      _counts = _ordered(_counts);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_counts.isEmpty) return const SizedBox.shrink();
    final colors = widget.place.colorsOf(
      ReactionChipTokens.fromPalette(ChromeThemeScope.paletteOf(context)),
    );
    return ChatMessageTapBarrier(
      enabled: widget.onPressed != null,
      child: Wrap(
        spacing: ReactionChipsGeometry.gap,
        runSpacing: ReactionChipsGeometry.gap,
        children: [
          for (final count in _counts)
            _Chip(
              key: ReactionChips.chipKey(count.reaction),
              count: count,
              still: widget.set.contentOf(count.reaction, ReactionRole.still),
              colors: colors,
              onPressed: widget.onPressed,
              onLongPress: widget.onLongPress,
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.count,
    required this.still,
    required this.colors,
    required this.onPressed,
    required this.onLongPress,
    super.key,
  });

  final ReactionCount count;
  final ContentKey? still;
  final ReactionChipColors colors;
  final ValueChanged<Reaction>? onPressed;
  final ReactionChipLongPress? onLongPress;

  static const BorderRadius _corners = BorderRadius.all(
    Radius.circular(ReactionChipsGeometry.height / 2),
  );

  @override
  Widget build(BuildContext context) {
    final ReactionCount(:reaction, :isMine) = count;
    final text = isMine ? colors.chosenText : colors.text;
    final number = ReactionChipsGeometry.textOf(count);
    final press = switch (onPressed) {
      final onPressed? => () => onPressed(reaction),
      null => null,
    };
    final hold = switch (onLongPress) {
      final onLongPress? => () {
        final box = context.findRenderObject()! as RenderBox;
        onLongPress(
          reaction,
          MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          ),
        );
      },
      null => null,
    };
    return Semantics(
      container: true,
      button: true,
      toggled: isMine,
      label: switch (reaction) {
        Reaction$Emoji(:final emoji) => '$emoji, $number',
        Reaction$Custom() => number,
      },
      onTap: press,
      onLongPress: hold,
      excludeSemantics: true,
      child: GestureDetector(
        onLongPress: hold,
        child: ChromeInk(
          color: text.withValues(alpha: 0.16),
          borderRadius: _corners,
          onTap: press,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isMine ? colors.chosenFill : colors.fill,
              borderRadius: _corners,
            ),
            child: SizedBox(
              width: ReactionChipsGeometry.widthOf(context, count),
              height: ReactionChipsGeometry.height,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ReactionChipsGeometry.padding,
                ),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: ReactionChipsGeometry.picture,
                      child: _Picture(reaction: reaction, still: still),
                    ),
                    const SizedBox(width: ReactionChipsGeometry.pictureGap),
                    Expanded(
                      child: Text(
                        number,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        textScaler: TextScaler.noScaling,
                        style: ReactionChipsGeometry.countStyleOf(
                          context,
                        ).copyWith(color: text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A reaction's still picture from the app's content; without a content
/// scope an emoji is drawn as text, and a custom one leaves its room.
class _Picture extends StatelessWidget {
  const _Picture({required this.reaction, required this.still});

  final Reaction reaction;
  final ContentKey? still;

  @override
  Widget build(BuildContext context) => switch ((
    ContentAssetProvider.maybeOf(context),
    reaction,
  )) {
    (final scope?, _) => ContentAssetView(
      content: still ?? reaction.key,
      scope: scope,
      preset: ContentAssetPresets.keyboardCell(
        extent: ReactionChipsGeometry.picture,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        animate: false,
      ),
    ),
    (null, Reaction$Emoji(:final emoji)) => Center(
      child: Text(
        emoji,
        textScaler: TextScaler.noScaling,
        style: ChromeTypography.of(context).copyWith(fontSize: 16, height: 1),
      ),
    ),
    (null, Reaction$Custom()) => const SizedBox.shrink(),
  };
}
