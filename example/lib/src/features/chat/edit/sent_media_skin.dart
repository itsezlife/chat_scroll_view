import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_editor/mpx_editor.dart';

/// How the editor of a sent message's media is left: Done puts the result in
/// the message's place, or [asNew] makes a new message of it.
final class SentMediaFinish {
  /// Asks [offersNew] whether a new message may be made at all, and [denyNew]
  /// at the press, which answers why not now.
  SentMediaFinish({required this.offersNew, required this.denyNew});

  /// Whether the way out stands beside Done.
  final bool Function() offersNew;

  /// Why a new message cannot be sent now, in words, or null when it can.
  final String? Function() denyNew;

  /// Whether the user left the editor for a new message.
  bool get asNew => _asNew;
  bool _asNew = false;

  /// Leaves [surface] for a new message, or tells why it cannot be.
  void sendNew(EditSurfaceController surface) {
    switch (surface.session.value) {
      case EditSessionState$Editing():
        break;
      case _:
        return;
    }
    if (denyNew() case final reason?) {
      surface.tell(EditNotice.text(reason));
      return;
    }
    _asNew = true;
    final isLeaving = surface.done();
    // Finishing may tell the session's last change first ([resumed]).
    _asNew = isLeaving;
  }

  /// The edit goes on after all: the result could not be made, or the user
  /// took finishing back.
  void resumed() => _asNew = false;
}

/// The app's editor with a second way out beside Done: a new message, the
/// edited one left as it is.
final class SentMediaSkin extends EditorSkin {
  /// The [base] look with a button that says [label] and leaves by [finish].
  SentMediaSkin(EditorSkin base, {required this.finish, required this.label})
    : super(base.look);

  /// How the editor is left.
  final SentMediaFinish finish;

  /// What the button says to a screen reader.
  final String label;

  @override
  Widget buildToolRow(BuildContext context, EditSurfaceController surface) {
    final row = super.buildToolRow(context, surface);
    if (EditorSkin.isWide(surface) || !finish.offersNew()) return row;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: row),
        EditorRowShade(tokens: look.tokens, child: _button(surface)),
      ],
    );
  }

  @override
  Widget? buildEnds(BuildContext context, EditSurfaceController surface) {
    final ends = super.buildEnds(context, surface);
    if (ends == null || !finish.offersNew()) return ends;
    return Row(
      children: [
        Expanded(child: ends),
        _button(surface),
      ],
    );
  }

  Widget _button(EditSurfaceController surface) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Center(
      widthFactor: 1,
      child: _SendNewButton(
        surface: surface,
        finish: finish,
        look: look,
        label: label,
      ),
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

  void _press() {
    if (_$guard != null) return;
    _$guard = Timer(ChromeTapTiming.repeatGuard, () => _$guard = null);
    widget.finish.sendNew(widget.surface);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.look.tokens;
    return Semantics(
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
}
