import 'package:attach_sheet/src/drop/drop_content.dart';
import 'package:attach_sheet/src/drop/drop_targets_session.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:attach_sheet/src/policy/drop_targets_policy.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';

/// Files dragged over places that are no chat but lead to one: the rows of a
/// chat list. The place under the pointer is lit, opens when the drag rests
/// on it, and takes the files let go on it.
///
/// It draws nothing: [onLit] tells the host's places which one is lit. The
/// policy ([DropTargetsPolicy]) says whether there are targets at all and how
/// long a drag rests on one.
///
/// A place that takes no files ([takes]) is not lit and does not open; what
/// is let go on it is refused in words ([onRefused]), and nothing is read.
/// The space without a place takes nothing: the pointer shows it.
class AttachDropTargets<T extends Object> extends StatefulWidget {
  /// Places in [child], fed by [source].
  const AttachDropTargets({
    required this.source,
    required this.policy,
    required this.targetAt,
    required this.onLit,
    required this.onOpen,
    required this.onDrop,
    required this.child,
    this.targets,
    this.takes,
    this.onRelease,
    this.maxFileBytes,
    this.onRefused,
    super.key,
  });

  /// The platform's drop events, for this widget alone; null where there are
  /// none.
  final DropSource? source;

  /// The family's values.
  final AttachSheetPolicy policy;

  /// Whether the places take drops, and when one opens; null for
  /// [AttachSheetPolicy.dropTargets].
  final DropTargetsPolicy? targets;

  /// The place at a position in [child]; null where there is none.
  final T? Function(Offset position) targetAt;

  /// Whether a place takes files; null for all.
  final bool Function(T target)? takes;

  /// Called with the lit place as it changes; null for none.
  final ValueChanged<T?> onLit;

  /// Called with the place a drag rested on: the host opens it, and the drag
  /// goes on there.
  final ValueChanged<T> onOpen;

  /// Called as files are let go on a place, before they are read: the host
  /// may open it at once, as a picture still on its way to a file may take a
  /// while. [onDrop] follows with what was taken.
  final ValueChanged<T>? onRelease;

  /// Called with the files let go on a place, once they are read.
  final void Function(List<IntakeFile> files, T target) onDrop;

  /// The largest file a drop takes.
  final int? maxFileBytes;

  /// Called for each thing refused, with why; [target] is the place that
  /// takes none ([DropRefusal.notHere]), else null.
  final void Function(DropRefusal reason, T? target)? onRefused;

  /// The places.
  final Widget child;

  @override
  State<AttachDropTargets<T>> createState() => _AttachDropTargetsState<T>();
}

class _AttachDropTargetsState<T extends Object>
    extends State<AttachDropTargets<T>> {
  late DropTargetsSession<T> _session = _newSession();
  // Where each drop was let go: its files come once they are read, when the
  // places may have moved.
  final Expando<T> _released = Expando();
  // Why the drag is refused where it is now.
  (DropRefusal, T?)? _refusal;

  DropTargetsPolicy get _policy => widget.targets ?? widget.policy.dropTargets;

  DropTargetsSession<T> _newSession() {
    final session = DropTargetsSession<T>(
      targetAt: (position) => widget.targetAt(position),
      takes: _takes,
      onOpen: (target) => widget.onOpen(target),
      opensAfter: _policy.opensAfter,
    );
    return session..addListener(() => widget.onLit(session.value));
  }

  @override
  void didUpdateWidget(AttachDropTargets<T> old) {
    super.didUpdateWidget(old);
    if (_session.opensAfter == _policy.opensAfter) return;
    _session.dispose();
    _session = _newSession();
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  bool _takes(T target) => widget.takes?.call(target) ?? true;

  DropContent _contentOf(DropOffer offer) =>
      DropContent.of(offer, maxFileBytes: widget.maxFileBytes);

  DropAnswer _answer(DropHover hover) {
    _refusal = null;
    final target = switch (hover.position) {
      final position? => widget.targetAt(position),
      null => null,
    };
    if (target == null) return DropAnswer.ignore;
    final reason = _contentOf(hover.offer) == DropContent.none
        ? DropContent.refusalOf(hover.offer, maxFileBytes: widget.maxFileBytes)
        : _takes(target)
        ? null
        : DropRefusal.notHere;
    if (reason == null) {
      return _contentOf(hover.offer) == DropContent.none
          ? DropAnswer.ignore
          : DropAnswer.take;
    }
    if (widget.onRefused == null) return DropAnswer.ignore;
    _refusal = (reason, reason == DropRefusal.notHere ? target : null);
    return DropAnswer.refuse;
  }

  void _hovered(DropHover? hover) {
    if (hover case DropHover(
      :final position?,
      :final offer,
    ) when _contentOf(offer) != DropContent.none) {
      _session.moveTo(position);
    } else {
      _session.end();
    }
  }

  void _refused(DropRefusal reason, IntakeFile? _) {
    final refusal = reason == DropRefusal.notHere ? _refusal : null;
    final (told, target) = refusal ?? (reason, null);
    widget.onRefused?.call(told, target);
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    if (source == null || !_policy.takesDrops) return widget.child;
    return IntakeDropRegion(
      source: source,
      answers: _answer,
      onHover: _hovered,
      onRelease: (hover) {
        if (hover.position case final position?) {
          final target = widget.targetAt(position);
          _released[hover] = target;
          if (target != null) widget.onRelease?.call(target);
        }
      },
      onDrop: (drop) {
        if (drop.release case final release?) {
          if (_released[release] case final target?) {
            widget.onDrop(drop.files, target);
          }
        }
      },
      maxFileBytes: widget.maxFileBytes,
      onRefused: _refused,
      builder: (context, _) => widget.child,
    );
  }
}
