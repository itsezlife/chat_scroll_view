import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_editor/controller/sent_media_finish.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_editor/mpx_editor.dart';

/// The app's editor with a second way out beside Done: a new message, the
/// edited one left as it is.
final class SentMediaSkin extends EditorSkin {
  /// The [base] look with a button that says [label] and leaves by [finish].
  SentMediaSkin(
    EditorSkin base, {
    required SentMediaFinish finish,
    required String label,
  }) : super(
         base.look,
         EditorEndSlot(
           (context, surface) => finish.offersNew()
               ? _SendNewButton(
                   surface: surface,
                   finish: finish,
                   look: base.look,
                   label: label,
                 )
               : null,
         ),
       );
}

class _SendNewButton extends StatefulWidget {
  const _SendNewButton({
    required this.surface,
    required this.finish,
    required this.look,
    required this.label,
  });

  final EditSurfaceController surface;
  final SentMediaFinish finish;
  final EditorLook look;
  final String label;

  @override
  State<_SendNewButton> createState() => _SendNewButtonState();
}

class _SendNewButtonState extends State<_SendNewButton> {
  static const double _width = 52;
  static const double _height = 44;
  static const double _glyph = 24;

  Timer? _$guard;

  @override
  void initState() {
    super.initState();
    widget.surface.session.addListener(_onSession);
  }

  @override
  void didUpdateWidget(_SendNewButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.surface, widget.surface)) return;
    oldWidget.surface.session.removeListener(_onSession);
    widget.surface.session.addListener(_onSession);
  }

  @override
  void dispose() {
    _$guard?.cancel();
    widget.surface.session.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    if (widget.surface.session.value case EditSessionState$Editing()) {
      widget.finish.resumed();
    }
  }

  static Widget _icon(
    BuildContext context, {
    required Color color,
    required double size,
    required bool isOn,
    required bool isHovered,
  }) => ChromeIcon(ChromeIconId.send, size: size, color: color);

  void _press() {
    if (_$guard != null) return;
    _$guard = Timer(ChromeTapTiming.repeatGuard, () => _$guard = null);
    widget.finish.sendNew(widget.surface);
  }

  @override
  Widget build(BuildContext context) =>
      widget.look.formOf(widget.surface) == EditorForm.window
      ? EditorWindowGlyph(
          glyph: const EditorGlyph.animated(_icon),
          label: widget.label,
          look: widget.look,
          size: widget.look.tokens.window.menuGlyph,
          onPressed: _press,
        )
      : _buildPill(widget.look.tokens);

  Widget _buildPill(EditorTokens tokens) => Semantics(
    container: true,
    button: true,
    label: widget.label,
    excludeSemantics: true,
    onTap: _press,
    child: EditorPill(
      tokens: tokens,
      child: ChromeInk(
        color: tokens.foreground.withValues(alpha: 0.2),
        borderRadius: const BorderRadius.all(Radius.circular(_height / 2)),
        onTap: _press,
        child: SizedBox(
          width: _width,
          height: _height,
          child: Center(
            child: ChromeIcon(
              ChromeIconId.send,
              size: _glyph,
              color: tokens.foreground,
            ),
          ),
        ),
      ),
    ),
  );
}
