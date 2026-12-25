import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedMark;

/// The picture of one item: the edit's when it has one, else the host's, else
/// the picked file's, drawn as every picture of the app is.
class ConfirmBoxThumb extends StatelessWidget {
  /// The picture of [item].
  const ConfirmBoxThumb({
    required this.item,
    required this.size,
    required this.slots,
    super.key,
  });

  /// The item.
  final AttachItem item;

  /// How large it is once at rest: it is decoded for this, not for each size on
  /// its way there.
  final Size size;

  /// The host's parts.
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
        child: ChromeIcon(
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
                ChromeIconScope.of(
                  context,
                ).painterFor(ConfirmBoxKindIcon.iconOf(widget.kind)),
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
class ConfirmBoxEditMark extends StatelessWidget {
  /// The mark, in the colours of the box in scope.
  const ConfirmBoxEditMark({super.key});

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
    _attach(scope);
  }

  @override
  void didUpdateWidget(_SizeReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.preset != widget.preset) {
      if (_scope case final scope?) _attach(scope);
    }
  }

  void _attach(AssetCacheScope scope) {
    _detach();
    _binding = scope.attach(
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
  /// The icon [painter] draws, [size] large: that of [iconOf] in the registry
  /// in scope.
  const ConfirmBoxKindIcon(this.painter, {required this.size});

  /// Draws it.
  final ChromeIconPainter painter;

  /// The size of its glyph.
  final double size;

  /// The icon of [kind].
  static ChromeIconId iconOf(AttachKind kind) => switch (kind) {
    AttachKind.photo => ChromeIconId.image,
    AttachKind.video || AttachKind.animation => ChromeIconId.video,
    AttachKind.audio => ChromeIconId.music,
    AttachKind.file => ChromeIconId.file,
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
    final box = Rect.fromCenter(center: rect.center, width: size, height: size);
    canvas
      ..save()
      ..translate(box.left, box.top);
    painter.draw(
      canvas,
      box.size,
      tint.withValues(alpha: tint.a * context.opacity),
    );
    canvas.restore();
  }

  @override
  void dispose() {}

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxKindIcon &&
      other.painter == painter &&
      other.size == size;

  @override
  int get hashCode => Object.hash(painter, size);
}
