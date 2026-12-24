import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_dialogs.dart';
import 'package:attach_sheet/src/box/confirm_box_group.dart';
import 'package:attach_sheet/src/box/confirm_box_lift.dart';
import 'package:attach_sheet/src/box/confirm_box_marks.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/confirm_box_group_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/scheduler.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedMark;

/// The previews of a confirm box: the send plan's groups, as they will go.
class ConfirmBoxPreviews extends StatelessWidget {
  /// The previews of the box in scope, [width] wide.
  const ConfirmBoxPreviews({
    required this.width,
    required this.slots,
    super.key,
  });

  /// How wide they are.
  final double width;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final style = box.style;
    final plan = planSend(
      SendRequest(
        items: box.selection.items,
        caption: RichText.empty,
        options: box.panel.options.value,
      ),
      box.selection.policy,
      box.selection.limits,
    );
    final sends = switch (plan) {
      SendPlan$Ready(:final sends) => sends,
      SendPlan$Rejected() => const <PlannedSend>[],
    };
    final children = [
      for (final send in sends)
        ...switch (send) {
          PlannedSend$Group(:final items, form: SendForm.media) => [
            _Group(items: items, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item, form: SendForm.media) => [
            _Single(
              key: ValueKey(item.id),
              item: item,
              width: width,
              slots: slots,
            ),
          ],
          PlannedSend$Group(:final items) => [
            for (final item in items)
              _FileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item) => [
            _FileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Text() => const <Widget>[],
        },
    ];
    return Column(
      key: const ValueKey('confirm-box-blocks'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) SizedBox(height: style.blockSpacing),
          child,
        ],
      ],
    );
  }
}

/// The picture of one item: the edit's when it has one, else the host's, else
/// the picked file's, drawn as every picture of the app is.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.item, required this.size, required this.slots});

  final AttachItem item;

  /// How large it is once at rest: it is decoded for this, not for each size on
  /// its way there.
  final Size size;
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    if (ConfirmBoxPictures.editedOf(item) case final picture?) {
      return _Picture(
        picture: picture,
        kind: item.kind,
        size: size,
        isEdited: true,
      );
    }
    if (slots.thumbnail case final builder?) return builder(context, item);
    if (box.pictures.of(item) case final picture?) {
      return _Picture(picture: picture, kind: item.kind, size: size);
    }
    final palette = ChromeThemeScope.paletteOf(context);
    return ColoredBox(
      color: palette.surfaceDim,
      child: Center(
        child: Icon(
          ConfirmBoxKindIcon.iconOf(item.kind),
          size: box.style.row.iconSize,
          color: palette.iconIdle,
        ),
      ),
    );
  }
}

/// A picture of the pipeline; the icon of its [kind] until it is there, and
/// where it cannot be read.
class _Picture extends StatefulWidget {
  const _Picture({
    required this.picture,
    required this.kind,
    required this.size,
    this.isEdited = false,
  });

  final MediaDescriptor picture;
  final AttachKind kind;
  final Size size;
  final bool isEdited;

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  void _tell() => AssetCacheProvider.of(context).know(widget.picture);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(_Picture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture != widget.picture) _tell();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final box = ConfirmBoxScope.of(context).box;
    final preset = AssetPresets.media(
      size: widget.size,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      profile: const AssetProfile(fit: AssetFit.cover),
    );
    return Semantics(
      label: widget.isEdited
          ? ChromeStringsScope.attachOf(context).libraryEdited
          : null,
      child: ColoredBox(
        color: palette.surfaceDim,
        child: SizedBox.expand(
          child: _SizeReader(
            content: widget.picture.key,
            preset: preset,
            onSize: box.pictures.learn,
            child: AssetView(
              content: widget.picture.key,
              preset: preset,
              placeholder: ConfirmBoxKindIcon(
                widget.kind,
                size: box.style.row.iconSize,
              ),
              placeholderTint: palette.iconIdle,
            ),
          ),
        ),
      ),
    );
  }
}

/// The mark of an edit.
class _EditMark extends StatelessWidget {
  const _EditMark();

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.mark;
    return DecoratedBox(
      key: const ValueKey('confirm-box-edited'),
      // Seen on a light photo too.
      decoration: BoxDecoration(
        color: colors.mark,
        borderRadius: BorderRadius.circular(style.radius),
      ),
      child: Padding(
        padding: EdgeInsets.all(style.padding),
        child: EditedMark(color: colors.onMark, size: style.iconSize),
      ),
    );
  }
}

/// A picture that goes as media, [size] large at rest: under its cover when it
/// is a spoiler, with its marks. What tells of the send, not of the picture,
/// and the cover fade as [album] lifts it.
class _Media extends StatelessWidget {
  const _Media({
    required this.item,
    required this.size,
    required this.slots,
    this.album,
  });

  final AttachItem item;
  final Size size;
  final ConfirmBoxSlots slots;
  final ConfirmBoxAlbum? album;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final thumb = _Thumb(item: item, size: size, slots: slots);
    final spoiler = item.spoiler ? box.style.spoiler : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        thumb,
        if (spoiler != null)
          _LiftFade(
            album: album,
            child: ExcludeSemantics(
              child: ClipRect(
                key: ValueKey('confirm-box-cover-${item.id}'),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(
                        sigmaX: spoiler.blur,
                        sigmaY: spoiler.blur,
                        tileMode: TileMode.clamp,
                      ),
                      child: thumb,
                    ),
                    ColoredBox(color: spoiler.dim),
                    ?slots.spoiler?.call(context, item),
                  ],
                ),
              ),
            ),
          ),
        ..._marks(context),
      ],
    );
  }

  List<Widget> _marks(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final marks = ConfirmBoxMarks.of(box, item);
    final strings = ChromeStringsScope.attachOf(context);
    final edited = marks.isEdited
        ? PositionedDirectional(
            start: box.style.mark.inset,
            bottom: box.style.mark.inset,
            child: const _EditMark(),
          )
        : null;
    final style = box.style.badges;
    if (style == null) return [?edited];

    final face = ChromeTypography.of(context).copyWith(color: colors.onMark);
    final scaler = MediaQuery.textScalerOf(context);
    // Beside the mark of an edit, which stands in the same corner.
    final start = marks.isEdited
        ? box.style.mark.inset +
              2 * box.style.mark.padding +
              box.style.mark.iconSize
        : 0.0;

    Widget plate(ConfirmBoxPlateStyle style, String text, {IconData? icon}) {
      final word = face.merge(style.text);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.mark,
          borderRadius: BorderRadius.circular(style.radius),
        ),
        child: Padding(
          padding: style.padding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Icon(icon, size: word.fontSize, color: colors.onMark),
              Text(text, maxLines: 1, style: word),
            ],
          ),
        ),
      );
    }

    // One that tells of the send only on a picture with the room for it.
    Widget? info(String? text, {IconData? icon}) {
      if (text == null) return null;
      final word = face.merge(style.info.text);
      final painter = TextPainter(
        text: TextSpan(text: text, style: word),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final needed = style.info.padding.inflateSize(
        Size(
          painter.width + (icon == null ? 0 : word.fontSize!),
          painter.height,
        ),
      );
      painter.dispose();
      final hasRoom =
          size.width >= needed.width * style.room &&
          size.height >= needed.height * style.room;
      return hasRoom ? plate(style.info, text, icon: icon) : null;
    }

    final length = info(switch (marks.length) {
      final length? => ChromeStringsScope.mediaOf(context).duration(length),
      null => null,
    });
    final quality = info(marks.quality);
    final timer = info(marks.timer, icon: Icons.timer_outlined);
    return [
      ?edited,
      if (marks.hasPlay && size.shortestSide >= style.play)
        Center(
          child: Container(
            key: ValueKey('confirm-box-play-${item.id}'),
            width: style.play,
            height: style.play,
            decoration: BoxDecoration(
              color: colors.mark,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: ChromeIcon(
                ChromeIconId.play,
                size: style.playIcon,
                color: colors.onMark,
              ),
            ),
          ),
        ),
      if (marks.isHd)
        PositionedDirectional(
          key: ValueKey('confirm-box-hd-${item.id}'),
          start: start + style.kind.inset,
          bottom: style.kind.inset,
          child: plate(style.kind, strings.libraryHighQuality),
        ),
      if (marks.isGif)
        PositionedDirectional(
          key: ValueKey('confirm-box-gif-${item.id}'),
          end: style.kind.inset,
          bottom: style.kind.inset,
          child: plate(style.kind, strings.libraryGif),
        ),
      if (length != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-length-${item.id}'),
          end: style.info.inset,
          bottom: style.info.inset,
          child: length,
        ),
      if (quality != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-quality-${item.id}'),
          start: start + style.info.inset,
          bottom: style.info.inset,
          child: _LiftFade(album: album, child: quality),
        ),
      if (timer != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-timer-${item.id}'),
          start: style.info.inset,
          top: style.info.inset,
          child: _LiftFade(
            album: album,
            child: Semantics(label: strings.setTimer, child: timer),
          ),
        ),
    ];
  }
}

/// [child], gone while the pictures of [album] are lifted.
class _LiftFade extends StatelessWidget {
  const _LiftFade({required this.album, required this.child});

  final ConfirmBoxAlbum? album;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (album) {
    null => child,
    final album => ListenableBuilder(
      listenable: album,
      child: child,
      builder: (context, child) => IgnorePointer(
        ignoring: album.held != null,
        child: Opacity(opacity: 1 - album.lift, child: child),
      ),
    ),
  };
}

/// Tells the size of a picture once the pipeline has it: the intake reads
/// none, and the box lays a picture out by it.
class _SizeReader extends StatefulWidget {
  const _SizeReader({
    required this.content,
    required this.preset,
    required this.onSize,
    required this.child,
  });

  final MediaKey content;
  final AssetPreset preset;
  final void Function(MediaKey content, Size size) onSize;
  final Widget child;

  @override
  State<_SizeReader> createState() => _SizeReaderState();
}

class _SizeReaderState extends State<_SizeReader> {
  AssetBinding? _binding;
  AssetCacheScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AssetCacheProvider.of(context);
    if (identical(scope, _scope)) return;
    _scope = scope;
    _attach();
  }

  @override
  void didUpdateWidget(_SizeReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.preset != widget.preset) {
      _attach();
    }
  }

  void _attach() {
    _detach();
    _binding = _scope!.attach(
      widget.content,
      widget.preset.spec,
      widget.preset.profile,
    )..addListener(_read);
    _read();
  }

  void _detach() {
    _binding
      ?..removeListener(_read)
      ..detach();
    _binding = null;
  }

  void _read() {
    final size = _scope?.pictureSizeOf(widget.content);
    if (size == null || size.isEmpty) return;
    final content = widget.content;
    // The answer changes the layout this may be part of.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) widget.onSize(content, size);
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The icon of an item's kind, in the middle of the place of its picture.
@immutable
final class ConfirmBoxKindIcon extends AssetPaintable {
  /// The icon of [kind], [size] large.
  const ConfirmBoxKindIcon(this.kind, {required this.size});

  /// The kind.
  final AttachKind kind;

  /// The size of its glyph.
  final double size;

  /// The glyph of [kind].
  static IconData iconOf(AttachKind kind) => switch (kind) {
    AttachKind.photo => Icons.image_outlined,
    AttachKind.video || AttachKind.animation => Icons.movie_outlined,
    AttachKind.audio => Icons.music_note_outlined,
    AttachKind.file => Icons.insert_drive_file_outlined,
  };

  @override
  AtlasSprite? get sprite => null;

  @override
  bool get isAnimated => false;

  @override
  bool get isHolding => false;

  @override
  bool restart() => false;

  @override
  void paint(Canvas canvas, Rect rect, AssetPaintContext context) {
    final tint = context.tint;
    if (rect.isEmpty || tint == null) return;
    final icon = iconOf(kind);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          color: tint.withValues(alpha: tint.a * context.opacity),
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
        ),
      ),
    )..layout();
    painter
      ..paint(canvas, rect.center - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  void dispose() {}

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxKindIcon && other.kind == kind && other.size == size;

  @override
  int get hashCode => Object.hash(kind, size);
}

/// A photo or a video on its own: in its size at once as that is read, and
/// settling to another one.
class _Single extends StatefulWidget {
  const _Single({
    required this.item,
    required this.width,
    required this.slots,
    super.key,
  });

  final AttachItem item;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  State<_Single> createState() => _SingleState();
}

class _SingleState extends State<_Single> {
  final _Reading _reading = _Reading();

  @override
  Widget build(BuildContext context) {
    final _Single(:item, :width, :slots) = widget;
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.single;
    final settle = box.style.group.settle.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) {
        final pixels = box.pictures.sizeOf(item);
        final isRead = _reading.reads({item.id: pixels});
        final size = style.fit(
          pixels,
          width,
          fills: item.kind != AttachKind.photo,
        );
        return TweenAnimationBuilder<Size?>(
          tween: SizeTween(end: size),
          duration: isRead ? Duration.zero : settle.duration,
          curve: settle.curve,
          child: _Media(item: item, size: size, slots: slots),
          builder: (context, picture, child) {
            final place = Size(
              width,
              math.max(picture!.height, style.minHeight),
            );
            return ConfirmBoxItemFrame(
              item: item,
              size: place,
              slots: slots,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(style.radius),
                child: ColoredBox(
                  color: colors.strip,
                  child: SizedBox.fromSize(
                    key: ValueKey('confirm-box-single-${item.id}'),
                    size: place,
                    child: Center(
                      child: SizedBox.fromSize(
                        key: ValueKey('confirm-box-picture-${item.id}'),
                        size: picture,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Tells a picture whose size is read for the first time, which takes its place
/// at once, from one that got another size and settles.
final class _Reading {
  Set<AttachItemId> _unread = const {};

  /// Whether one of [sizes] was not known the last time and is now.
  bool reads(Map<AttachItemId, Size?> sizes) {
    final isRead = _unread.any((id) => sizes[id] != null);
    _unread = {
      for (final MapEntry(key: id, value: size) in sizes.entries)
        if (size == null) id,
    };
    return isRead;
  }
}

/// A media group in the places its layout gives, moved by its
/// [ConfirmBoxAlbum] where the family reorders.
class _Group extends StatefulWidget {
  const _Group({required this.items, required this.width, required this.slots});

  final List<AttachItem> items;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> with SingleTickerProviderStateMixin {
  final ConfirmBoxAlbum _album = ConfirmBoxAlbum(ConfirmBoxGroupStyle.$Desktop);
  late final Ticker _ticker = createTicker(_tick);
  final _Reading _reading = _Reading();
  Duration _started = Duration.zero;

  // The list around the group while a picture of it is held.
  ScrollPosition? _list;
  EdgeDraggingAutoScroller? _edge;
  Offset _pointer = Offset.zero;

  @override
  void dispose() {
    _letListGo();
    _ticker.dispose();
    _album.dispose();
    super.dispose();
  }

  void _takeList() {
    final style = _album.style;
    final list = Scrollable.maybeOf(context);
    if (list == null) return;
    _list = list.position..addListener(_follow);
    if (style.scrollSpeed <= 0) return;
    _edge = EdgeDraggingAutoScroller(
      list,
      // It goes 20 a step at the most.
      velocityScalar: style.scrollSpeed / 20,
      onScrollViewScrolled: _pushEdge,
    );
  }

  void _letListGo() {
    _list?.removeListener(_follow);
    _edge?.stopAutoScroll();
    _list = null;
    _edge = null;
  }

  // The list scrolled under the pointer, by the edge or by the wheel.
  void _follow() {
    _album.move(_inGroup(_pointer));
    _run();
  }

  void _pushEdge() {
    final edge = _edge;
    if (edge == null) return;
    // Taken out of the box while it was held.
    if (_album.held == null) return _letListGo();
    // No more than the list itself, or it would scroll both ways.
    final reach = math.min(
      _album.style.scrollEdge,
      (_list?.viewportDimension ?? 0) / 3,
    );
    edge.startAutoScrollIfNecessary(
      Rect.fromCenter(center: _pointer, width: 0, height: 2 * reach),
    );
  }

  void _tick(Duration elapsed) {
    _album.advance(_started + elapsed);
    if (!_album.isMoving) _ticker.stop();
  }

  // The album has something to move.
  void _run() {
    if (_ticker.isActive || !_album.isMoving) return;
    _started = _album.now;
    unawaited(_ticker.start());
  }

  Offset _inGroup(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  void _lift(AttachItemId id, Offset pressed) {
    // Drawn anew: it goes over the others.
    setState(() => _album.grab(id, _inGroup(pressed)));
    _pointer = pressed;
    _takeList();
    _run();
  }

  void _carry(Offset position) {
    _pointer = position;
    _follow();
    _pushEdge();
  }

  void _drop() {
    // The group is a part of the selection: move by the items' places in it.
    final ids = [for (final item in widget.items) item.id];
    _letListGo();
    final moved = _album.drop();
    setState(() {});
    _run();
    if (moved == null) return;
    final selection = ConfirmBoxScope.of(context).box.selection;
    final all = [for (final item in selection.items) item.id];
    selection.reorder(all.indexOf(ids[moved.from]), all.indexOf(ids[moved.to]));
  }

  void _cancel() {
    _letListGo();
    setState(_album.release);
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final style = box.style.group;
    _album.style = style.withSpeed(ChromeMotionScope.of(context).speed);
    final layout = widget.slots.groupLayout ?? ConfirmBoxGroup.squares;
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) {
        final sizes = {
          for (final item in widget.items) item.id: box.pictures.sizeOf(item),
        };
        final group = layout([...sizes.values], widget.width);
        _album.show([...sizes.keys], group, settles: !_reading.reads(sizes));
        _run();
        final cells = [
          for (final (index, item) in widget.items.indexed)
            LayoutId(
              key: ValueKey(item.id),
              id: item.id,
              child: _cell(box, item, group, index),
            ),
        ];
        final top = widget.items.indexWhere((item) => item.id == _album.top);
        if (top >= 0) cells.add(cells.removeAt(top));
        return CustomMultiChildLayout(
          key: const ValueKey('confirm-box-strip'),
          delegate: _AlbumDelegate(_album, width: widget.width),
          children: cells,
        );
      },
    );
  }

  Widget _cell(
    ConfirmBoxController box,
    AttachItem item,
    ConfirmBoxGroup group,
    int index,
  ) {
    final style = box.style.group;
    final place = group.places[index];
    final isHeld = _album.held == item.id;
    Widget picture = ClipRRect(
      borderRadius: _cornersOf(place, group, Radius.circular(style.radius)),
      child: ListenableBuilder(
        listenable: _album,
        child: SizedBox.expand(
          key: ValueKey('confirm-box-thumb-${item.id}'),
          child: _Media(
            item: item,
            size: place.size,
            slots: widget.slots,
            album: _album,
          ),
        ),
        builder: (context, child) => Padding(
          padding: EdgeInsets.all(_album.style.shrink * _album.lift),
          child: child,
        ),
      ),
    );
    if (style.reorders) {
      picture = RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          ConfirmBoxLiftRecognizer:
              GestureRecognizerFactoryWithHandlers<ConfirmBoxLiftRecognizer>(
                () => ConfirmBoxLiftRecognizer(debugOwner: this),
                (recognizer) => recognizer
                  ..slop = style.slop
                  ..hold = style.hold
                  ..hasClick = box.canEdit(item)
                  ..onLift = ((pressed) => _lift(item.id, pressed))
                  ..onCarry = _carry
                  ..onDrop = _drop
                  ..onCancel = _cancel,
              ),
        },
        child: picture,
      );
    }
    return ConfirmBoxItemFrame(
      item: item,
      size: place.size,
      slots: widget.slots,
      album: _album,
      isHeld: isHeld,
      child: picture,
    );
  }

  // Round where [place] is in a corner of the group.
  BorderRadius _cornersOf(Rect place, ConfirmBoxGroup group, Radius radius) {
    const near = 0.5;
    final bounds = group.places.reduce((a, b) => a.expandToInclude(b));
    final isLeft = place.left < bounds.left + near;
    final isTop = place.top < bounds.top + near;
    final isRight = place.right > bounds.right - near;
    final isBottom = place.bottom > bounds.bottom - near;
    return BorderRadius.only(
      topLeft: isTop && isLeft ? radius : Radius.zero,
      topRight: isTop && isRight ? radius : Radius.zero,
      bottomLeft: isBottom && isLeft ? radius : Radius.zero,
      bottomRight: isBottom && isRight ? radius : Radius.zero,
    );
  }
}

/// Puts the pictures where [album] has them.
class _AlbumDelegate extends MultiChildLayoutDelegate {
  _AlbumDelegate(this.album, {required this.width}) : super(relayout: album);

  final ConfirmBoxAlbum album;
  final double width;

  @override
  Size getSize(BoxConstraints constraints) =>
      constraints.constrain(Size(width, album.height));

  @override
  void performLayout(Size size) {
    for (final id in album.ids) {
      final rect = album.rectOf(id);
      layoutChild(id, BoxConstraints.tight(rect.size));
      positionChild(id, rect.topLeft);
    }
  }

  @override
  bool shouldRelayout(_AlbumDelegate oldDelegate) => true;
}

/// One item with its actions: the family's buttons over [child], a click that
/// edits a picture and, on the desktop, the menu under a right click.
class ConfirmBoxItemFrame extends StatefulWidget {
  /// The frame of [item], [size] large.
  const ConfirmBoxItemFrame({
    required this.item,
    required this.size,
    required this.slots,
    required this.child,
    this.rowButtons,
    this.album,
    this.isHeld = false,
    super.key,
  });

  /// The item.
  final AttachItem item;

  /// The size of [child].
  final Size size;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  /// The buttons of a file row, in place of the pill.
  final ConfirmBoxRowButtonsStyle? rowButtons;

  /// The group it is a picture of, whose lift the buttons fade by; null for one
  /// on its own.
  final ConfirmBoxAlbum? album;

  /// Whether it is in the hand.
  final bool isHeld;

  /// What the item is drawn as.
  final Widget child;

  @override
  State<ConfirmBoxItemFrame> createState() => _ConfirmBoxItemFrameState();
}

class _ConfirmBoxItemFrameState extends State<ConfirmBoxItemFrame> {
  bool _hover = false;

  AttachItem get _item => widget.item;

  // The keys open the menu of the one item of an edit.
  ConfirmBoxController? _box;

  final GlobalKey _$dots = GlobalKey();

  void _openItemMenu() => _menu((_$dots.currentContext ?? context).globalRect);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final box = ConfirmBoxScope.of(context).box;
    if (box.editStyle != null) (_box = box).itemMenu = _openItemMenu;
  }

  @override
  void dispose() {
    if (_box?.itemMenu == _openItemMenu) _box?.itemMenu = null;
    super.dispose();
  }

  void _delete() => ConfirmBoxScope.of(context).box.remove(_item.id);

  void _edit() {
    final box = ConfirmBoxScope.of(context).box;
    unawaited(ConfirmBoxScope.over(context, () => box.edit(context, _item)));
  }

  void _toggleSpoiler() => ConfirmBoxScope.of(
    context,
  ).box.selection.update(_item.id, (i) => i.copyWith(spoiler: !i.spoiler));

  void _menu(Rect anchor) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final limits = box.selection.limits;
    final item = _item;
    final isMedia = item.kind.isMedia;
    unawaited(
      ConfirmBoxScope.menu(
        context,
        anchor: anchor,
        entries: [
          AttachMenuEntry(
            id: 'item-replace',
            label: strings.replaceItem,
            onSelected: (_) => box.replace(item.id),
          ),
          if (box.canEdit(item))
            AttachMenuEntry(
              id: 'item-edit',
              label: strings.editItem,
              onSelected: (_) async => _edit(),
            ),
          if (box.isFile(item))
            AttachMenuEntry(
              id: 'item-rename',
              label: strings.box.renameFile,
              onSelected: (context) => ConfirmBoxScope.over(
                context,
                () => ConfirmBoxDialogs.rename(context, box, item),
              ),
            ),
          if (box.canCaption(item))
            AttachMenuEntry(
              id: 'item-caption',
              label: strings.box.editCaption,
              onSelected: (context) => ConfirmBoxScope.over(
                context,
                () => ConfirmBoxDialogs.caption(context, box, item),
              ),
            ),
          if (isMedia && !box.isFile(item) && limits.spoilerAllowed)
            AttachMenuEntry(
              id: 'item-spoiler',
              label: strings.enableSpoiler,
              checked: item.spoiler,
              onSelected: (_) async => _toggleSpoiler(),
            ),
          if (isMedia && !box.isFile(item) && limits.timerAllowed)
            AttachMenuEntry(
              id: 'item-timer',
              label: strings.setTimer,
              onSelected: (context) async {
                final timer = await box.host.pickTimer(context);
                if (timer == null || !box.isOpen) return;
                box.selection.update(item.id, (i) => i.copyWith(timer: timer));
              },
            ),
          // An edit has no send menu to choose it in.
          if (box.editStyle != null)
            ...AttachMenu.sendEntries(
              context,
              box.panel,
              only: const {AttachSendMenuItem.highQuality},
            ),
          ...?widget.slots.itemEntries?.call(context, item),
          if (box.editStyle == null)
            AttachMenuEntry(
              id: 'item-delete',
              label: strings.deleteItem,
              onSelected: (_) async => _delete(),
            ),
        ],
      ),
    );
  }

  List<_ItemButton> _buttons(BuildContext context, {required Color press}) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final item = _item;
    return [
      if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu)
        _ItemButton(
          key: ValueKey('confirm-box-menu-${item.id}'),
          icon: const ChromeIcon(ChromeIconId.more),
          label: strings.moreOptions,
          press: press,
          anchor: _$dots,
          onTap: (button) => _menu(button.globalRect),
        )
      else ...[
        if (box.canEdit(item))
          _ItemButton(
            key: ValueKey('confirm-box-edit-${item.id}'),
            icon: const ChromeIcon(ChromeIconId.edit),
            label: strings.editItem,
            press: press,
            onTap: (_) => _edit(),
          ),
        if (item.kind.isMedia)
          _ItemButton(
            key: ValueKey('confirm-box-spoiler-${item.id}'),
            icon: const Icon(Icons.blur_on),
            label: item.spoiler
                ? strings.disableSpoiler
                : strings.enableSpoiler,
            press: press,
            onTap: (_) => _toggleSpoiler(),
          ),
      ],
      if (box.editStyle == null)
        _ItemButton(
          key: ValueKey('confirm-box-delete-${item.id}'),
          icon: box.style.itemActions == ConfirmBoxItemActions.pillAndMenu
              ? const ChromeIcon(ChromeIconId.close)
              : const Icon(Icons.delete_outline),
          label: strings.deleteItem,
          press: press,
          onTap: (_) => _delete(),
        ),
    ];
  }

  Widget? _buildButtons(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    if (widget.rowButtons case final style?) {
      return PositionedDirectional(
        top: style.top,
        end: 0,
        child: IconTheme.merge(
          data: IconThemeData(size: style.iconSize, color: colors.icon),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final button in _buttons(context, press: colors.press))
                SizedBox.square(dimension: style.extent, child: button),
            ],
          ),
        ),
      );
    }
    final style = box.style.pill;
    final buttons = _buttons(context, press: colors.pillPress);
    final axis = style.axisFor(widget.size, buttons: buttons.length);
    if (axis == null) return null;
    final reaches =
        axis == Axis.horizontal && ChromeInputClass.of(context).isTouch;
    final inset = reaches ? 0.0 : style.insetFor(widget.size, axis: axis);
    return PositionedDirectional(
      top: inset,
      end: inset,
      child: IconTheme.merge(
        data: IconThemeData(size: style.iconSize, color: colors.onPill),
        child: _LiftFade(
          album: widget.album,
          child: _Pill(
            buttons: buttons,
            style: style,
            color: colors.pill,
            axis: axis,
            reaches: reaches,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final actions = box.style.itemActions;
    final showsButtons = switch (actions) {
      ConfirmBoxItemActions.pillAndMenu => true,
      ConfirmBoxItemActions.hoverPill => _hover,
    };
    final hasMenu = actions == ConfirmBoxItemActions.pillAndMenu;
    // macOS has no cursor of its own for moving.
    final held = defaultTargetPlatform == TargetPlatform.macOS
        ? SystemMouseCursors.grabbing
        : SystemMouseCursors.move;
    final edits = hasMenu && box.canEdit(_item);
    return SizedBox.fromSize(
      size: widget.size,
      child: MouseRegion(
        cursor: widget.isHeld
            ? held
            : edits
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: edits ? _edit : null,
          onSecondaryTapUp: hasMenu
              ? (d) => _menu(d.globalPosition & const Size(1, 1))
              : null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: widget.child),
              if (showsButtons) ?_buildButtons(context),
            ],
          ),
        ),
      ),
    );
  }
}

/// The buttons of an item, over its corner. Under a finger each takes the
/// touches around it too, as far as the item and the button beside it allow.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.buttons,
    required this.style,
    required this.color,
    required this.axis,
    required this.reaches,
  });

  final List<_ItemButton> buttons;
  final ConfirmBoxPillStyle style;
  final Color color;
  final Axis axis;
  final bool reaches;

  @override
  Widget build(BuildContext context) {
    final button = axis == Axis.horizontal
        ? Size(style.button, style.height)
        : Size(style.standingWidth, style.standingButton);
    EdgeInsetsDirectional reachOf(int index) => EdgeInsetsDirectional.only(
      top: style.inset,
      bottom: style.touch - style.height - style.inset,
      start: index == 0 ? style.touch - style.button : 0,
      end: index == buttons.length - 1 ? style.inset : 0,
    );
    final inset = reaches ? style.inset : 0.0;
    return Stack(
      children: [
        PositionedDirectional(
          top: inset,
          end: inset,
          width: button.width * (axis == Axis.horizontal ? buttons.length : 1),
          height: button.height * (axis == Axis.vertical ? buttons.length : 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(
                (axis == Axis.horizontal ? button.height : button.width) / 2,
              ),
            ),
          ),
        ),
        Flex(
          direction: axis,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, child) in buttons.indexed)
              if (reaches)
                Builder(
                  builder: (context) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: () => child.onTap(context),
                    child: Padding(
                      padding: reachOf(index),
                      child: SizedBox.fromSize(size: button, child: child),
                    ),
                  ),
                )
              else
                SizedBox.fromSize(size: button, child: child),
          ],
        ),
      ],
    );
  }
}

/// A glyph of an item's buttons; [onTap] gets the button's own context, for a
/// menu that opens from it.
class _ItemButton extends StatelessWidget {
  const _ItemButton({
    required this.icon,
    required this.label,
    required this.press,
    required this.onTap,
    this.anchor,
    super.key,
  });

  final Key? anchor;
  final Widget icon;
  final String label;
  final Color press;
  final void Function(BuildContext button) onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: LayoutBuilder(
      builder: (context, constraints) => ChromeInk(
        color: press,
        circleRadius: constraints.biggest.shortestSide / 2,
        onTap: () => onTap(context),
        child: SizedBox.expand(
          key: anchor,
          child: Center(child: icon),
        ),
      ),
    ),
  );
}

/// A file: its picture or its kind, its name and size, and the first line of
/// its own caption.
class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.item,
    required this.width,
    required this.slots,
  });

  final AttachItem item;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    return ListenableBuilder(
      listenable: ListenableBridge(box.selection.captionChanges),
      builder: (context, _) =>
          _build(context, box.selection.ownCaptionOf(item.id)?.plain),
    );
  }

  Widget _build(BuildContext context, String? caption) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.row;
    final face = ChromeTypography.of(context);
    final hasPicture = slots.thumbnail != null || box.pictures.of(item) != null;
    final layout = hasPicture ? style.picture : style.icon;
    final captionStyle = face
        .copyWith(color: colors.title)
        .merge(style.caption);
    final hasCaption = caption != null && caption.trim().isNotEmpty;
    final captionHeight = hasCaption
        ? MediaQuery.textScalerOf(context).scale(captionStyle.fontSize!) *
              style.captionLine
        : 0.0;
    final buttons = style.buttons;
    final taken = buttons == null
        ? 0.0
        : buttons.extent * _buttonCount + buttons.gap;
    final nameStyle = face.copyWith(color: colors.title).merge(style.name);
    Widget name = _MiddleText(item.facts.name ?? '', style: nameStyle);
    if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu &&
        box.isFile(item)) {
      name = Semantics(
        button: true,
        child: ChromeInk(
          key: ValueKey('confirm-box-name-${item.id}'),
          color: colors.press,
          borderRadius: BorderRadius.circular(style.picture.radius),
          onTap: () => unawaited(
            ConfirmBoxScope.over(
              context,
              () => ConfirmBoxDialogs.rename(context, box, item),
            ),
          ),
          child: name,
        ),
      );
    }
    return ConfirmBoxItemFrame(
      key: ValueKey('confirm-box-row-${item.id}'),
      item: item,
      size: Size(
        width,
        layout.height + (hasCaption ? style.captionGap + captionHeight : 0),
      ),
      slots: slots,
      rowButtons: buttons,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: (layout.height - layout.leading) / 2,
            width: layout.leading,
            height: layout.leading,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(layout.radius),
              child: hasPicture || !style.iconOnAccent
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        _Thumb(
                          item: item,
                          size: Size.square(layout.leading),
                          slots: slots,
                        ),
                        if (ConfirmBoxPictures.editedOf(item) != null)
                          PositionedDirectional(
                            start: box.style.mark.inset,
                            bottom: box.style.mark.inset,
                            child: const _EditMark(),
                          ),
                      ],
                    )
                  : ColoredBox(
                      color: colors.accent,
                      child: Icon(
                        ConfirmBoxKindIcon.iconOf(item.kind),
                        size: style.iconSize,
                        color: colors.onAccent,
                      ),
                    ),
            ),
          ),
          PositionedDirectional(
            start: layout.leading + layout.gap,
            end: taken,
            top: layout.nameTop ?? 0,
            height: layout.nameTop == null ? layout.height : null,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: layout.nameTop == null ? null : 1,
              child: name,
            ),
          ),
          if ((style.status, item.effectiveByteSize) case (
            final status?,
            final bytes?,
          ))
            PositionedDirectional(
              start: layout.leading + layout.gap,
              end: taken,
              top: layout.statusTop,
              child: Text(
                ChromeStringsScope.of(context).media.size(bytes),
                key: ValueKey('confirm-box-size-${item.id}'),
                maxLines: 1,
                style: face.copyWith(color: colors.muted).merge(status),
              ),
            ),
          if (hasCaption)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: layout.height + style.captionGap,
              child: Text(
                caption.trim().replaceAll(_lines, ' '),
                key: ValueKey('confirm-box-row-caption-${item.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: captionStyle.copyWith(height: style.captionLine),
              ),
            ),
        ],
      ),
    );
  }

  static const int _buttonCount = 2;
  static final RegExp _lines = RegExp(r'\s*\n\s*');
}

/// One line that loses its middle where it does not fit, so the ending of a
/// file name stays.
class _MiddleText extends StatelessWidget {
  const _MiddleText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Text(
        _fit(constraints.maxWidth, scaler, direction),
        semanticsLabel: text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: style,
      ),
    );
  }

  String _fit(double width, TextScaler scaler, TextDirection direction) {
    final painter = TextPainter(
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    );
    bool fits(String text) {
      painter
        ..text = TextSpan(text: text, style: style)
        ..layout();
      return painter.width <= width;
    }

    try {
      if (fits(text)) return text;
      final letters = text.characters.toList();
      String cut(int kept) {
        final start = (kept / 2).ceil();
        return '${letters.take(start).join()}…'
            '${letters.skip(letters.length - (kept - start)).join()}';
      }

      var low = 0;
      var high = letters.length - 1;
      while (low < high) {
        final kept = (low + high + 1) ~/ 2;
        if (fits(cut(kept))) {
          low = kept;
        } else {
          high = kept - 1;
        }
      }
      return cut(low);
    } finally {
      painter.dispose();
    }
  }
}
