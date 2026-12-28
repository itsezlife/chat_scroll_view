import 'dart:math' as math;

import 'package:chat_composer/chat_composer.dart' show ComposerMetrics;
import 'package:chat_scroll_view_example/src/common/platform/screen_light.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/sound_platform_target.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/composer_record_slot.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show SoundPlatform, RecordKind, RecordPhase$Preview;

/// The look of the recording in an open chat, around all of its page: the
/// keys, the press beside it, the question before one is lost, and what the
/// composer and the rows read of it ([ChatRecordScope]).
///
/// The composer's focus and the keyboard go by the record policy
/// ([ChatRecordFocus]).
class ChatRecordLayer extends StatefulWidget {
  /// The layer of [recording] around [child]. Null records nothing, and a
  /// chat in preview is not [enabled].
  const ChatRecordLayer({
    required this.recording,
    required this.enabled,
    required this.platform,
    required this.input,
    required this.child,
    super.key,
  });

  /// The chat's recording.
  final ChatRecording? recording;

  /// Whether the chat takes a press and a key.
  final bool enabled;

  /// The platform whose keys record.
  final SoundPlatform platform;

  /// The composer's text.
  final ChatRecordInput input;

  /// The chat's page.
  final Widget child;

  @override
  State<ChatRecordLayer> createState() => _ChatRecordLayerState();
}

class _ChatRecordLayerState extends State<ChatRecordLayer>
    with TickerProviderStateMixin {
  ComposerRecordSlot? _$slot;
  ChatRecordFocus? _$focus;

  @override
  void initState() {
    super.initState();
    _follow(widget.recording);
  }

  @override
  void didUpdateWidget(ChatRecordLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.recording, widget.recording) &&
        oldWidget.input == widget.input) {
      return;
    }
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
    final round = ChatRecordRoundSkin(
      skin: skin,
      vsync: this,
      onScreenLight: const ScreenLight().set,
    );
    _$slot = ComposerRecordSlot(skin: skin, round: round);
    _$focus = ChatRecordFocus(
      record: recording.control,
      input: widget.input,
      mayMove: () => mounted && (ModalRoute.isCurrentOf(context) ?? true),
      isAssisted: () => WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .accessibleNavigation,
    );
    recording
      ..ask = _ask
      ..startFlight = (kind) => switch (kind) {
        RecordKind.voice => skin.startFlight(),
        RecordKind.round => round.startFlight(),
      };
  }

  void _leave(ChatRecording? recording) {
    _$focus?.dispose();
    _$focus = null;
    recording
      ?..ask = null
      ..startFlight = null;
    _$slot
      ?..round.dispose()
      ..skin.dispose();
    _$slot = null;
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

  // The platform is the app's: it does not become another.
  late final ChatRecordKeyMap _keys = ChatRecordKeyMap.standard(
    platform: widget.platform.target,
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

/// The picture of a round video being recorded: over the chat and its header,
/// and under the composer, behind which the screen is dark too.
class ChatRecordPicture extends StatelessWidget {
  /// The picture over the composer: [covered] is its height, the keyboard
  /// under it included.
  const ChatRecordPicture({required this.covered, super.key});

  /// How much at the bottom is the composer's.
  final ValueListenable<double> covered;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: switch (ChatRecordScope.maybeOf(context)) {
      final slot? => ValueListenableBuilder(
        valueListenable: covered,
        // The composer's own room over its row is not covered.
        builder: (context, covered, _) => ChatRecordRound(
          skin: slot.round,
          covered: math.max(0, covered - ComposerMetrics.islandTopGap),
        ),
      ),
      null => const SizedBox.shrink(),
    },
  );
}
