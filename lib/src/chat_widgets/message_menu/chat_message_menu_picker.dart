import 'dart:async';

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:content_model/content_model.dart' show PickSource, Reaction;
import 'package:flutter/widgets.dart';

/// Builds the full picker a menu's reaction strip expands into, over the whole
/// screen. The menu draws nothing of it: the picker is the host's, and says to
/// [picker] what it does.
typedef ChatMessageMenuPickerBuilder =
    Widget Function(BuildContext context, ChatMessageMenuPicker picker);

/// Where a strip and its slots are on the screen as it expands.
@immutable
final class ChatMessageMenuStripSlots {
  /// A [strip] and its [slots].
  const ChatMessageMenuStripSlots({required this.strip, required this.slots});

  /// The strip.
  final Rect strip;

  /// Each shown reaction's slot, in the strip's order.
  final Map<Reaction, Rect> slots;
}

/// How a [ChatMessageMenuPicker] leaves.
enum ChatMessageMenuPickerLeave {
  /// Back into the strip; the menu stays.
  toStrip,

  /// With the menu, which is closing.
  withMenu,
}

/// The session of a full picker over a message menu.
///
/// The menu makes one as its strip expands and gives it to the host's picker.
/// The picker plays its enter and tells of it ([progressed], [entered]), and
/// once [leave] is set plays that and calls [hidden]: the menu waits for it.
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
  final Completer<void> _hidden = Completer<void>();
  final ValueNotifier<double> _progress = ValueNotifier(0);

  /// The picker's own answer to Back and Escape, before the menu's: true when
  /// it took it (an open search closes, say).
  bool Function()? onBack;

  /// How the picker leaves; null while it stays.
  ChatMessageMenuPickerLeave? get leave => _leave;
  ChatMessageMenuPickerLeave? _leave;

  /// Whether the enter is over. Until then a phone's picker does not close.
  bool get isEntered => _isEntered;
  bool _isEntered = false;

  /// How far the picker has come, 0 to 1: a phone's menu fades under it.
  ValueNotifier<double> get progress => _progress;

  /// Completes once the picker is [hidden].
  Future<void> get whenHidden => _hidden.future;

  /// Says that the enter is over.
  void entered() => _isEntered = true;

  /// Chooses [reaction], its picture at [picture] on the screen, found by
  /// [source]: the result of the menu, which closes. Only the first counts.
  void choose(
    Reaction reaction,
    Rect picture, {
    PickSource source = PickSource.collection,
  }) {
    if (_leave != null) return;
    _onChoose((reaction: reaction, picture: picture, source: source));
  }

  /// Goes back into the strip, once the enter is over.
  void close() {
    if (_isEntered) leaveBy(ChatMessageMenuPickerLeave.toStrip);
  }

  /// Starts to leave by [how]. A picker going back into the strip still goes
  /// with a menu that closes.
  void leaveBy(ChatMessageMenuPickerLeave how) {
    if (_leave == how || _leave == ChatMessageMenuPickerLeave.withMenu) return;
    _leave = how;
    notifyListeners();
  }

  /// Says that the leave is over and nothing of the picker shows.
  void hidden() {
    if (_hidden.isCompleted) return;
    _hidden.complete();
    _onHidden();
  }

  @override
  void dispose() {
    if (!_hidden.isCompleted) _hidden.complete();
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
