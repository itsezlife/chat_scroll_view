import 'package:chat_ui/src/record/skin/chat_record_button.dart';
import 'package:chat_ui/src/record/skin/chat_record_preview_row.dart';
import 'package:chat_ui/src/record/skin/chat_record_row.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_strip_wave.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/chat_record_trim_strip.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The composer's panel while a recorded voice message waits to be sent: a bin
/// and the trim line, on which it is heard and cut. The composer's own button
/// sends, and the pill over it, which `ChatRecordButton` has, goes on with
/// the recording.
///
/// The host shows it while `skin.panel.value` is the preview, which is a little
/// longer than the take waits: the row leaves first. A round video has a row
/// of its own, `ChatRecordRoundPreview`.
class ChatRecordPreview extends StatefulWidget {
  /// The row of [skin]'s take.
  const ChatRecordPreview({
    required this.skin,
    this.deleteBuilder,
    this.stripBuilder,
    this.resumeBuilder,
    this.recordingRow,
    super.key,
  });

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The button that throws the take away, which calls `skin.cancel`; null
  /// for the stock one.
  final ChatRecordPartBuilder? deleteBuilder;

  /// The trim line, over `skin.waiting`; null for a [ChatRecordTrimStrip].
  final ChatRecordPartBuilder? stripBuilder;

  /// The button at the end of the row that goes on with the recording, in a
  /// style without a pill over the record button. It calls `skin.pause`; null
  /// for the stock one.
  final ChatRecordPartBuilder? resumeBuilder;

  /// The row that recorded, which is still there as this one comes; null for
  /// a [ChatRecordRow]. A host with parts of its own in that row gives it here
  /// too.
  final Widget? recordingRow;

  @override
  State<ChatRecordPreview> createState() => _ChatRecordPreviewState();
}

class _ChatRecordPreviewState extends State<ChatRecordPreview> {
  late ChatRecordStyle _style;
  bool _recordsOn = false;

  ChatRecordSkin get _skin => widget.skin;

  @override
  void initState() {
    super.initState();
    _attach(_skin);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _skin
      ..speed = ChromeMotionScope.of(context).speed
      ..width = switch (ChromeWidthClass.of(context)) {
        ChromeWidthClass.compact => RecordWidthClass.narrow,
        _ => RecordWidthClass.wide,
      };
  }

  @override
  void didUpdateWidget(ChatRecordPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _detach(oldWidget.skin);
    _attach(_skin);
  }

  @override
  void dispose() {
    _detach(_skin);
    super.dispose();
  }

  void _attach(ChatRecordSkin skin) {
    _style = skin.style;
    _recordsOn = skin.preview.canRecordOn;
    skin
      ..addListener(_onSkin)
      ..addRow(_rect);
  }

  void _detach(ChatRecordSkin skin) => skin
    ..removeListener(_onSkin)
    ..removeRow(_rect)
    ..placeStrip(null);

  void _onSkin() {
    final recordsOn = _skin.preview.canRecordOn;
    if (_skin.style == _style && recordsOn == _recordsOn) return;
    setState(() {
      _style = _skin.style;
      _recordsOn = recordsOn;
    });
  }

  Rect? _rect() => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  /// How much of the row there is as the take leaves.
  double get _alpha {
    final preview = _skin.preview;
    if (preview.leaving == null || _skin.dust != null) return 1;
    return 1 - RecordMoment.progressOf(_style.preview.leave, preview.leftFor);
  }

  double get _bin {
    final preview = _skin.preview;
    // Of one that crumbles the bin is drawn with the grains.
    if (preview.leaving != null && _skin.dust != null) return 0;
    if (!preview.wasRecorded) return 1;
    return RecordMoment.progressOf(_style.preview.binEnter, preview.age);
  }

  /// How much of the line there is as it comes without a drop.
  double get _line {
    final preview = _skin.preview;
    if (!preview.wasRecorded || _skin.drop != null || _entered) return 1;
    final spec = _style.preview.trim;
    final passed = preview.age - spec.enterDelay;
    return RecordMoment.progressOf(
      spec.enter,
      passed.isNegative ? Duration.zero : passed,
    );
  }

  // One that came by the drop has nothing left to fade in.
  bool _entered = false;

  RecordStripEntry? _entry() {
    final drop = _skin.drop;
    final place = _skin.stripPlace;
    if (drop == null || place == null) return null;
    _entered = true;
    if (!drop.isApart) return (track: null, entry: 0);
    final pill = drop.pill.shift(-place.topLeft);
    return (
      track: _skin.record.isMirrored
          ? Rect.fromLTRB(
              place.width - pill.right,
              pill.top,
              place.width - pill.left,
              pill.bottom,
            )
          : pill,
      entry: drop.entry,
    );
  }

  double _crumbled() {
    final dust = _skin.dust;
    final preview = _skin.preview;
    if (dust == null || preview.leaving != RecordLeaving.cancelled) return 0;
    return dust.stripFrom(preview.leftFor);
  }

  @override
  Widget build(BuildContext context) {
    final spec = _style.preview;
    return LayoutBuilder(
      builder: (context, constraints) {
        // The button's place is known only once this frame is laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _skin.layOut();
        });
        return ListenableBuilder(
          listenable: _skin,
          builder: (context, child) {
            final isRecordingGone =
                !_skin.moment.isShown ||
                _skin.moment.leaving != RecordLeaving.kept ||
                _skin.moment.leftFor >= spec.binEnter.duration;
            return Stack(
              alignment: AlignmentDirectional.centerStart,
              clipBehavior: Clip.none,
              children: [
                Opacity(opacity: _alpha.clamp(0, 1), child: child),
                if (!isRecordingGone)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: IgnorePointer(
                        child:
                            widget.recordingRow ?? ChatRecordRow(skin: _skin),
                      ),
                    ),
                  ),
              ],
            );
          },
          child: ChatRecordPreviewRow(
            resume: _style.lock == null && _recordsOn
                ? widget.resumeBuilder?.call(context, _skin) ??
                      ChatRecordPreviewButton(
                        spec: spec.trim,
                        icon: _style.circle.iconOf(_skin.preview.kind),
                        label: ChromeStringsScope.recordOf(context).resume,
                        onTap: _skin.pause,
                      )
                : null,
            spec: spec.trim,
            delete: ListenableBuilder(
              listenable: _skin,
              builder: (context, child) {
                final shown = _bin.clamp(0.0, 1.0);
                return Opacity(
                  opacity: shown,
                  child: Transform.scale(scale: shown, child: child),
                );
              },
              child: Builder(
                builder: (context) =>
                    widget.deleteBuilder?.call(context, _skin) ??
                    ChatRecordPreviewButton.delete(
                      context,
                      spec: spec.trim,
                      onTap: _skin.cancel,
                    ),
              ),
            ),
            line: ListenableBuilder(
              listenable: _skin,
              builder: (context, child) =>
                  Opacity(opacity: _line.clamp(0, 1), child: child),
              child: widget.stripBuilder == null
                  ? _Strip(skin: _skin, entryOf: _entry, crumbledOf: _crumbled)
                  : Builder(
                      builder: (context) =>
                          widget.stripBuilder!(context, _skin),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// The stock line, which is built anew only as the take or its playback
/// changes.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.skin,
    required this.entryOf,
    required this.crumbledOf,
  });

  final ChatRecordSkin skin;
  final RecordStripEntry? Function() entryOf;
  final ValueGetter<double> crumbledOf;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: skin.record,
    builder: (context, _) {
      final waiting = skin.waiting;
      if (waiting == null) return const SizedBox.expand();
      final spec = skin.style.preview;
      final record = skin.record;
      return ChatRecordTrimStrip(
        take: waiting.take,
        rules: waiting.trimRules,
        onTrim: record.trim,
        onTrimming: (trimming) => skin.trimming = trimming,
        spec: spec.trim,
        wave: spec.wave,
        bubble: spec.bubble,
        playback: waiting.playback,
        onPlay: record.playPreview,
        onPause: record.pausePreview,
        onSeek: record.seekPreview,
        replay: spec.replay,
        repaint: skin,
        entryOf: entryOf,
        crumbledOf: crumbledOf,
        onLook: skin.placeStrip,
      );
    },
  );
}
