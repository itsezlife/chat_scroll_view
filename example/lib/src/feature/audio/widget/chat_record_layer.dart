import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/composer_record_slot.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKind, RecordPhase$Preview;

/// The look of the recording in an open chat, around all of its page: the
/// keys, the press beside it, the question before one is lost, and what the
/// composer and the rows read of it ([ChatRecordScope]).
///
/// Where the recording has keys it takes the focus for them. The composer that
/// had it gets it back once the recording is over.
class ChatRecordLayer extends StatefulWidget {
  /// The layer of [recording] around [child]. Null records nothing, and a
  /// chat in preview is not [enabled].
  const ChatRecordLayer({
    required this.recording,
    required this.enabled,
    required this.composerFocus,
    required this.child,
    super.key,
  });

  /// The chat's recording.
  final ChatRecording? recording;

  /// Whether the chat takes a press and a key.
  final bool enabled;

  /// The focus of the composer's text.
  final FocusNode composerFocus;

  /// The chat's page.
  final Widget child;

  @override
  State<ChatRecordLayer> createState() => _ChatRecordLayerState();
}

class _ChatRecordLayerState extends State<ChatRecordLayer>
    with TickerProviderStateMixin {
  ComposerRecordSlot? _$slot;
  bool _$records = false;
  bool _$typed = false;

  @override
  void initState() {
    super.initState();
    _follow(widget.recording);
  }

  @override
  void didUpdateWidget(ChatRecordLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.recording, widget.recording)) return;
    _leave(oldWidget.recording);
    _follow(widget.recording);
  }

  @override
  void dispose() {
    _leave(widget.recording);
    super.dispose();
  }

  void _follow(ChatRecording? recording) {
    if (recording == null) return;
    final skin = ChatRecordSkin(
      record: recording.control,
      vsync: this,
      forms: ChatRecordForms.of(recording.platform),
    );
    final round = ChatRecordRoundSkin(skin: skin, vsync: this);
    _$slot = ComposerRecordSlot(skin: skin, round: round);
    recording.control.addListener(_onControl);
    recording
      ..ask = _ask
      ..startFlight = (kind) => switch (kind) {
        RecordKind.voice => skin.startFlight(),
        RecordKind.round => round.startFlight(),
      };
  }

  void _leave(ChatRecording? recording) {
    recording?.control.removeListener(_onControl);
    _$records = false;
    recording
      ?..ask = null
      ..startFlight = null;
    _$slot
      ?..round.dispose()
      ..skin.dispose();
    _$slot = null;
  }

  void _onControl() {
    final records = widget.recording!.holds;
    if (records == _$records) return;
    _$records = records;
    if (records) {
      _$typed = widget.composerFocus.hasFocus;
      return;
    }
    if (!_$typed || widget.recording!.control.policy.gesture.keys.isEmpty) {
      return;
    }
    // The text is back in the tree with the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _$records || !(ModalRoute.isCurrentOf(context) ?? true)) {
        return;
      }
      widget.composerFocus.requestFocus();
    });
  }

  Future<bool> _ask(ChatRecordQuestion question) async {
    if (!mounted) return false;
    final state = widget.recording!.control.value;
    return ChatRecordAlert.ask(
      context,
      question,
      kind: state.kind,
      isWaiting: state.phase is RecordPhase$Preview,
    );
  }

  static final ChatRecordKeyMap _keys = ChatRecordKeyMap.standard(
    platform: defaultTargetPlatform,
  );

  @override
  Widget build(BuildContext context) {
    final control = widget.enabled ? widget.recording?.control : null;
    return ChatRecordScope(
      slot: _$slot,
      child: ChatRecordKeys(
        controller: control,
        keys: _keys,
        child: ChatRecordOutside(controller: control, child: widget.child),
      ),
    );
  }
}

/// What the composer and the rows of a chat read of its recording.
class ChatRecordScope extends InheritedWidget {
  /// Gives [slot] to everything in [child]; null records nothing.
  const ChatRecordScope({required this.slot, required super.child, super.key});

  /// The recording's place in the composer, with what draws it.
  final ComposerRecordSlot? slot;

  /// The one around [context]; null where nothing records.
  static ComposerRecordSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatRecordScope>()?.slot;

  @override
  bool updateShouldNotify(ChatRecordScope oldWidget) =>
      !identical(slot, oldWidget.slot);
}

/// The composer's place for the recording: a press on [child] is not beside
/// it.
class ChatRecordBox extends StatelessWidget {
  /// The box around [child], the composer.
  const ChatRecordBox({required this.child, super.key});

  /// The composer.
  final Widget child;

  @override
  Widget build(BuildContext context) => ChatRecordInside(
    controller: ChatRecordScope.maybeOf(context)?.skin.record,
    child: child,
  );
}

/// The picture of a round video being recorded, over the chat and its header.
class ChatRecordPicture extends StatelessWidget {
  /// The picture, which ends over the composer: [covered] is its height, the
  /// keyboard under it included.
  const ChatRecordPicture({required this.covered, super.key});

  /// How much at the bottom is the composer's.
  final ValueListenable<double> covered;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: covered,
    builder: (context, covered, child) =>
        Positioned(left: 0, top: 0, right: 0, bottom: covered, child: child!),
    child: switch (ChatRecordScope.maybeOf(context)) {
      final slot? => ChatRecordRound(skin: slot.round),
      null => const SizedBox.shrink(),
    },
  );
}
