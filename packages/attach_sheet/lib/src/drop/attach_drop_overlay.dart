import 'package:attach_sheet/src/drop/drop_zone.dart';
import 'package:attach_sheet/src/drop/drop_zone_card.dart';
import 'package:attach_sheet/src/drop/drop_zone_layout.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:attach_sheet/src/policy/drop_zone_policy.dart';
import 'package:attach_sheet/src/policy/drop_zone_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';

/// Called with a drop's files and the zone they were let go on.
typedef AttachDropped = void Function(List<IntakeFile> files, DropZone zone);

/// Builds a whole **drop card** for [zone]. [isTarget] is whether the pointer
/// is over it; a drop there is taken. [textScale] is how much words in the
/// style's own sizes shrink to fit, one for all cards. The card is laid out in
/// the place the style gives it.
typedef DropZoneCardBuilder =
    Widget Function(
      BuildContext context,
      DropZone zone, {
      required bool isTarget,
      required double textScale,
    });

/// The **drop zones** over the host's chat region: while files are dragged
/// over it, the cards that fit what is dragged.
///
/// Which cards there are is [zones]' to say, how they look [style]'s, and a
/// whole card may be [cardBuilder]'s; the family's [policy] has the presets.
/// The card under the pointer decides the drop. The space between and around
/// the cards takes nothing: the pointer shows it, and a release there is no
/// drop.
///
/// A host that takes no files now (no right to send, a recording) gives
/// [DropZonePolicy.none] as [zones].
class AttachDropOverlay extends StatefulWidget {
  /// Cards over [child], fed by [source].
  const AttachDropOverlay({
    required this.source,
    required this.policy,
    required this.onDrop,
    required this.child,
    this.zones,
    this.style,
    this.cardBuilder,
    this.maxFileBytes,
    this.onRefused,
    super.key,
  });

  /// The platform's drop events.
  final DropSource source;

  /// The family's values: its cards and their style, unless given here.
  final AttachSheetPolicy policy;

  /// Called on a drop.
  final AttachDropped onDrop;

  /// The chat region.
  final Widget child;

  /// Which cards a drag gets; null for [AttachSheetPolicy.dropZones].
  final DropZonePolicy? zones;

  /// How the cards look, lie and move; null for
  /// [AttachSheetPolicy.dropZoneStyle].
  final DropZoneStyle? style;

  /// Builds a card in place of [DropZoneCard].
  final DropZoneCardBuilder? cardBuilder;

  /// The largest file a drop takes; a drag of a larger one gets no cards
  /// where its size is told, else it is refused at the drop.
  final int? maxFileBytes;

  /// Called for each refused file.
  final void Function(DropRefusal reason, IntakeFile? file)? onRefused;

  @override
  State<AttachDropOverlay> createState() => _AttachDropOverlayState();
}

class _AttachDropOverlayState extends State<AttachDropOverlay> {
  Size _size = Size.zero;
  // The drag let go last: its files come once they are read, when what is
  // dragged or the cards may be others.
  ({DropZoneLayout layout, Offset? position})? _released;
  // Whether the last drag ended in a drop, until the next one: the files may
  // be here before the frame that takes the cards away.
  bool _endedInDrop = false;

  DropZoneStyle get _style => widget.style ?? widget.policy.dropZoneStyle;

  DropZoneLayout _layoutOf(DropOffer offer) => DropZoneLayout.of(
    offer,
    size: _size,
    policy: widget.zones ?? widget.policy.dropZones,
    style: _style,
    strings: ChromeStringsScope.attachOf(context).drop,
    maxFileBytes: widget.maxFileBytes,
  );

  void _dropped(IntakeDrop drop) {
    final released =
        _released ??
        (
          layout: _layoutOf(
            DropOffer(
              items: [
                for (final file in drop.files)
                  DropOfferItem(
                    mimeType: file.mimeType,
                    name: file.name,
                    size: file.size,
                  ),
              ],
            ),
          ),
          position: drop.position,
        );
    _released = null;
    final zone = released.layout.zoneOf(released.position, drop.files);
    if (zone != null) widget.onDrop(drop.files, zone);
  }

  @override
  Widget build(BuildContext context) => IntakeDropRegion(
    source: widget.source,
    accepts: (hover) => _layoutOf(hover.offer).takesAt(hover.position),
    onRelease: (hover) {
      _endedInDrop = true;
      _released = (layout: _layoutOf(hover.offer), position: hover.position);
    },
    onDrop: _dropped,
    maxFileBytes: widget.maxFileBytes,
    onRefused: widget.onRefused,
    builder: (context, hover) => LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        if (hover != null) {
          _released = null;
          _endedInDrop = false;
        }
        final layout = hover == null ? null : _layoutOf(hover.offer);
        return Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: _DropCards(
                  zones: layout?.zones ?? const [],
                  target: layout?.zoneAt(hover?.position)?.id,
                  isReleased: _endedInDrop,
                  size: _size,
                  style: _style,
                  cardBuilder: widget.cardBuilder,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// The cards on their way in and out. They leave with the words they had.
class _DropCards extends StatefulWidget {
  const _DropCards({
    required this.zones,
    required this.target,
    required this.isReleased,
    required this.size,
    required this.style,
    required this.cardBuilder,
  });

  final List<DropZone> zones;
  final DropZoneId? target;
  final bool isReleased;
  final Size size;
  final DropZoneStyle style;
  final DropZoneCardBuilder? cardBuilder;

  @override
  State<_DropCards> createState() => _DropCardsState();
}

class _DropCardsState extends State<_DropCards>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  List<DropZone> _shown = const [];

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isDismissed && widget.zones.isEmpty) {
          setState(() => _shown = const []);
        }
      });
  }

  @override
  void didUpdateWidget(_DropCards old) {
    super.didUpdateWidget(old);
    final spec = widget.style.fade.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    _fade.duration = spec.duration;
    if (widget.zones.isNotEmpty) {
      _shown = widget.zones;
      if (!_fade.isForwardOrCompleted) _fade.forward();
    } else if (_shown.isNotEmpty) {
      if (widget.isReleased && widget.style.hidesAtOnceOnDrop) {
        _shown = const [];
        _fade.value = 0;
      } else if (_fade.isForwardOrCompleted) {
        _fade.reverse();
      }
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_shown.isEmpty) return const SizedBox.expand();
    final cards = widget.style.cardsIn(widget.size, _shown.length);
    final textScale = DropZoneLayout(_shown, cards).textScale(
      widget.style,
      text: DefaultTextStyle.of(
        context,
      ).style.merge(ChromeTypography.of(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    return FadeTransition(
      opacity: _fade.drive(CurveTween(curve: widget.style.fade.curve)),
      child: Stack(
        children: [
          for (final (index, zone) in _shown.indexed)
            Positioned.fromRect(
              key: ValueKey(zone.id),
              rect: cards[index],
              child: _card(
                context,
                zone,
                isTarget: zone.id == widget.target,
                textScale: textScale,
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context,
    DropZone zone, {
    required bool isTarget,
    required double textScale,
  }) => switch (widget.cardBuilder) {
    final builder? => builder(
      context,
      zone,
      isTarget: isTarget,
      textScale: textScale,
    ),
    null => DropZoneCard(
      zone: zone,
      isTarget: isTarget,
      style: widget.style,
      textScale: textScale,
    ),
  };
}
