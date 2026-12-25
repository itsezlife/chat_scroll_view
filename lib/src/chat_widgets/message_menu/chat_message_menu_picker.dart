import 'dart:async';

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:content_model/content_model.dart' show PickSource, Reaction;
import 'package:flutter/widgets.dart';

/// Builds the full picker a menu's reaction strip expands into, over the whole
/// screen. The menu draws nothing of it: the picker is the host's, and says to
/// [picker] what it does.
typedef ChatMessageMenuPickerBuilder =
    Widget Function(BuildContext context, ChatMessageMenuPicker picker);

/// Where a strip and what is in it are on the screen as it expands.
///
/// A strip that is pulled open says where the pull has them, the next
/// reaction that came out among the [slots]; [atRest] says where they are
/// once it is let back.
@immutable
final class ChatMessageMenuStripSlots {
  /// A [strip], its [slots] and its [control].
  const ChatMessageMenuStripSlots({
    required this.strip,
    required this.slots,
    this.control,
    ChatMessageMenuStripSlots? atRest,
  }) : _atRest = atRest;

  /// The strip.
  final Rect strip;

  /// Each shown reaction's slot, in the strip's order.
  final Map<Reaction, Rect> slots;

  /// The control the strip ends in.
  final ChatMessageMenuStripControl? control;

  /// The strip as it is without a pull: where a picker goes back to.
  ChatMessageMenuStripSlots get atRest => _atRest ?? this;
  final ChatMessageMenuStripSlots? _atRest;
}

/// The control of a strip that expanded: its slot, how far the strip was
/// pulled, 0 at rest, and its picture at a pull, which takes no press.
typedef ChatMessageMenuStripControl = ({
  Rect slot,
  double pull,
  Widget Function(BuildContext context, double pull) picture,
});

/// The pictures a full picker gave back to the strip as it closed: those of
/// [reactions], each playing content decoded for a side of [decoded].
///
/// A slot's picture reads it from its context ([maybeOf]) in the frame the
/// picker goes. Attached to the same content decoded alike, it goes on from
/// the frame the picker's was on. Each return is a new one.
@immutable
final class ChatMessageMenuReturn {
  /// A return of [reactions].
  // Each is told from the one before by identity, so none is const.
  // ignore: prefer_const_constructors_in_immutables
  ChatMessageMenuReturn({required this.reactions, required this.decoded});

  /// The reactions whose pictures came back.
  final Set<Reaction> reactions;

  /// The side the pictures' content is decoded for.
  final double decoded;

  /// The last return to the strip around [context]; null when there was none.
  static ChatMessageMenuReturn? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ChatMessageMenuReturnScope>()
      ?.returned;
}

/// Tells the strip in [child] what the full picker [returned] last.
class ChatMessageMenuReturnScope extends InheritedWidget {
  /// A scope over a strip.
  const ChatMessageMenuReturnScope({
    required this.returned,
    required super.child,
    super.key,
  });

  /// The last return, null before the first.
  final ChatMessageMenuReturn? returned;

  @override
  bool updateShouldNotify(ChatMessageMenuReturnScope oldWidget) =>
      !identical(returned, oldWidget.returned);
}

/// Where a [ChatMessageMenuPicker] is in its life.
///
/// | From | To | By |
/// | --- | --- | --- |
/// | [entering] | [open] | [ChatMessageMenuPicker.entered] |
/// | [open] | [toStrip] | [ChatMessageMenuPicker.close] |
/// | any but [hidden] | [withMenu] | [ChatMessageMenuPicker.closeWithMenu] |
/// | any | [hidden] | [ChatMessageMenuPicker.hidden] |
enum ChatMessageMenuPickerPhase {
  /// Coming out of the strip. A phone's does not close yet.
  entering,

  /// At rest.
  open,

  /// Going back into the strip; the menu stays.
  toStrip,

  /// Going with the menu, which is closing.
  withMenu,

  /// Nothing of it shows.
  hidden;

  /// Whether the picker stays: it is [entering] or [open].
  bool get isStaying => switch (this) {
    entering || open => true,
    toStrip || withMenu || hidden => false,
  };
}

/// The session of a full picker over a message menu.
///
/// The menu makes one as its strip expands and gives it to the host's picker,
/// which follows its [phase]: it plays its enter and tells of it ([progress],
/// [entered]), and once it leaves plays that and calls [hidden]: the menu
/// waits for it. A call the phase does not allow is a silent no-op.
class ChatMessageMenuPicker extends ChangeNotifier {
  /// A session for a strip at [origin].
  ChatMessageMenuPicker({
    required this.origin,
    required this.presentation,
    required ValueChanged<ChatMessageMenuPickerChoice> onChoose,
    required VoidCallback onHidden,
  }) : _onChoose = onChoose,
       _onHidden = onHidden;

  /// Where the strip was.
  final ChatMessageMenuStripSlots origin;

  /// How the menu is presented.
  final ChatMessageMenuPresentation presentation;

  final ValueChanged<ChatMessageMenuPickerChoice> _onChoose;
  final VoidCallback _onHidden;
  final Completer<void> _whenHidden = Completer<void>();
  final ValueNotifier<double> _progress = ValueNotifier(0);
  bool Function()? _onBack;

  /// Where the picker is in its life; listeners are told of each new one.
  ChatMessageMenuPickerPhase get phase => _phase;
  ChatMessageMenuPickerPhase _phase = ChatMessageMenuPickerPhase.entering;

  /// How far the picker has come, 0 to 1: a phone's menu fades under it.
  ValueNotifier<double> get progress => _progress;

  /// Completes once the picker is hidden, or its session is let go.
  Future<void> get whenHidden => _whenHidden.future;

  /// Has [onBack] asked for Back and Escape before the menu: true when the
  /// picker took it (an open search closes, say). Answers what stops it.
  VoidCallback answerBack(bool Function() onBack) {
    _onBack = onBack;
    return () {
      if (_onBack == onBack) _onBack = null;
    };
  }

  /// Whether the picker took Back itself.
  bool takesBack() => _onBack?.call() ?? false;

  /// Says that the enter is over.
  void entered() {
    if (_phase == ChatMessageMenuPickerPhase.entering) {
      _to(ChatMessageMenuPickerPhase.open);
    }
  }

  /// Chooses [reaction], its picture at [picture] on the screen, found by
  /// [source]: the result of the menu, which closes. Only the first counts.
  void choose(
    Reaction reaction,
    Rect picture, {
    PickSource source = PickSource.collection,
  }) {
    if (!_phase.isStaying) return;
    _onChoose((reaction: reaction, picture: picture, source: source));
  }

  /// Goes back into the strip, once the enter is over.
  void close() {
    if (_phase == ChatMessageMenuPickerPhase.open) {
      _to(ChatMessageMenuPickerPhase.toStrip);
    }
  }

  /// Goes with the menu, which is closing; one on its way back into the strip
  /// too.
  void closeWithMenu() {
    if (_phase != ChatMessageMenuPickerPhase.hidden) {
      _to(ChatMessageMenuPickerPhase.withMenu);
    }
  }

  /// The pictures the picker gave back to the strip, null for none.
  ChatMessageMenuReturn? get returned => _$returned;
  ChatMessageMenuReturn? _$returned;

  /// Says that the leave is over and nothing of the picker shows. The
  /// pictures it drew over the strip's until now are [returned] to it.
  void hidden({ChatMessageMenuReturn? returned}) {
    if (_phase == ChatMessageMenuPickerPhase.hidden) return;
    _$returned = returned;
    _to(ChatMessageMenuPickerPhase.hidden);
    _whenHidden.complete();
    _onHidden();
  }

  void _to(ChatMessageMenuPickerPhase phase) {
    if (phase == _phase) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _phase = ChatMessageMenuPickerPhase.hidden;
    if (!_whenHidden.isCompleted) _whenHidden.complete();
    _progress.dispose();
    super.dispose();
  }
}

/// What was chosen in a [ChatMessageMenuPicker].
typedef ChatMessageMenuPickerChoice = ({
  Reaction reaction,
  Rect picture,
  PickSource source,
});
