import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chat_ui/src/record/chat_record_focus_policy.dart';
import 'package:chat_ui/src/record/chat_record_state.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The composer's text field, as far as a recording touches it. The host has
/// one over its own composer.
///
/// Fake: `FakeChatRecordInput`, contract: `ChatRecordInputContract`, in
/// `testing.dart`.
abstract interface class ChatRecordInput {
  /// Whether the field has the focus.
  bool get hasFocus;

  /// Whether the on-screen keyboard is up for it.
  bool get isKeyboardUp;

  /// Whether what is typed or picked is dropped: the field is under the
  /// recording, out of sight.
  bool get dropsText;
  set dropsText(bool value);

  /// Gives the field the focus. Without [raisesKeyboard] a keyboard that is
  /// down stays down.
  void takeFocus({required bool raisesKeyboard});

  /// Takes the focus from the field, and the keyboard with it.
  void releaseFocus();

  /// Raises the keyboard for the field, which has the focus.
  void showKeyboard();
}

/// The text field's focus and the on-screen keyboard through a chat's
/// recordings, by `ChatRecordPolicy.focus`.
///
/// It needs the field to stay in the tree under the recording: a field that
/// is taken away loses both whatever the policy says.
final class ChatRecordFocus {
  /// Follows [record] for [input].
  ///
  /// [mayMove] is whether the chat is what the user has before them; behind
  /// another page nothing takes the focus. [isAssisted] is whether assistive
  /// technology moves through the screen.
  ChatRecordFocus({
    required ChatRecordController record,
    required ChatRecordInput input,
    ValueGetter<bool>? mayMove,
    ValueGetter<bool>? isAssisted,
  }) : _record = record,
       _input = input,
       _mayMove = mayMove,
       _isAssisted = isAssisted {
    record.addListener(_onState);
    _onState();
  }

  final ChatRecordController _record;
  final ChatRecordInput _input;
  final ValueGetter<bool>? _mayMove;
  final ValueGetter<bool>? _isAssisted;

  /// The recording under way, or the one whose end is still to be told: what
  /// the field had when it was asked for, and what it lost since.
  _Course? _$course;

  /// Waits for the app to be in front again.
  AppLifecycleListener? _$front;
  bool _$disposed = false;

  void _onState() {
    final state = _record.value;
    final rules = _record.focusRules;
    if (state.phase is RecordPhase$Idle) return _onIdle(state, rules);
    final before = _$course;
    final course = before == null || before.isOver
        ? _$course = _Course(
            hadFocus: _input.hasFocus,
            hadKeyboard: _input.isKeyboardUp,
          )
        : before;
    final covers = state.panel != ChatRecordPanel.none;
    course.wasShown |= covers || state.showsStart;
    if (!course.isReleased &&
        switch (rules.hold) {
          ChatRecordFocusHold.keeps => false,
          ChatRecordFocusHold.whileStarting => covers,
          ChatRecordFocusHold.never => true,
        }) {
      course.isReleased = true;
      if (_input.hasFocus) _input.releaseFocus();
    }
    _drop(covers && !rules.takesText);
    _onQuestion(
      course,
      rules,
      isAsking: switch (state.phase) {
        RecordPhase$Starting(:final step) => step == RecordStartStep.asking,
        RecordPhase() => false,
      },
    );
  }

  void _onIdle(ChatRecordState state, ChatRecordFocusRules rules) {
    _drop(false);
    final course = _$course;
    if (course == null) return;
    course.isOver = true;
    _onQuestion(course, rules, isAsking: false);
    // It is told how it ended a moment after it has.
    final ending = state.ending;
    if (ending == null) return;
    _$course = null;
    if (!course.wasShown && !course.isReleased) return;
    final takes = switch (rules.afterEnding(ending)) {
      ChatRecordFocusAfter.stays => false,
      ChatRecordFocusAfter.returns => course.hadFocus,
      ChatRecordFocusAfter.takes => true,
    };
    if (!takes || !(_mayMove?.call() ?? true)) return;
    if (!rules.movesWithAssistiveTechnology && (_isAssisted?.call() ?? false)) {
      return;
    }
    if (_input.hasFocus && !rules.raisesKeyboard) return;
    _input.takeFocus(raisesKeyboard: rules.raisesKeyboard);
  }

  /// The system's question takes the keyboard down with the app's window.
  void _onQuestion(
    _Course course,
    ChatRecordFocusRules rules, {
    required bool isAsking,
  }) {
    if (isAsking) {
      course.wasAsked = true;
      return;
    }
    if (!course.wasAsked) return;
    course.wasAsked = false;
    if (!rules.showsKeyboardAfterAccess || !course.hadKeyboard) return;
    switch (WidgetsBinding.instance.lifecycleState) {
      case null || AppLifecycleState.resumed:
        _showAgain();
      case AppLifecycleState.inactive ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _$front ??= AppLifecycleListener(
          onResume: () {
            _forgetFront();
            _showAgain();
          },
        );
    }
  }

  void _showAgain() {
    if (_$disposed || !_input.hasFocus || !(_mayMove?.call() ?? true)) return;
    _input.showKeyboard();
  }

  void _forgetFront() {
    _$front?.dispose();
    _$front = null;
  }

  void _drop(bool drops) {
    if (_input.dropsText != drops) _input.dropsText = drops;
  }

  /// Stops following. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _record.removeListener(_onState);
    _forgetFront();
    _drop(false);
  }
}

/// One recording, as the text field lives through it.
final class _Course {
  _Course({required this.hadFocus, required this.hadKeyboard});

  final bool hadFocus;
  final bool hadKeyboard;

  /// Whether anything of it was drawn: a start let go of before that touched
  /// nothing.
  bool wasShown = false;

  /// Whether the field had to let go.
  bool isReleased = false;

  /// Whether the system asks, and the keyboard has not been seen to since.
  bool wasAsked = false;

  /// Whether nothing is recorded any more.
  bool isOver = false;
}
